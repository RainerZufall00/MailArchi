import Foundation

/// Finds a time expression like "letzten Sommer" or "in March 2020" in a sentence and works out its days.
///
/// Language models are bad at calendars, so the dates are never left to one.
struct PeriodPhrase {
    let period: Period
    /// Where the expression is in the sentence, including words like "im" or "seit".
    let range: Range<String.Index>

    init?(in sentence: String, now: MailDate) {
        let calculator = Calculator(today: now.startOfDay)
        for rule in Self.rules {
            for match in sentence.matches(of: rule.pattern) {
                if rule.needsWordBefore, sentence[..<match.range.lowerBound].firstMatch(of: Self.wordBefore) == nil { continue }
                guard let period = rule.period(match.output, calculator) else { continue }
                self.init(sentence: sentence, range: match.range, period: period)
                return
            }
        }
        return nil
    }

    /// Applies the word in front: "seit 2020" has no end, "vor 2015" no start.
    private init(sentence: String, range: Range<String.Index>, period: Period) {
        var start = range.lowerBound
        var bound: Substring?
        while let match = sentence[..<start].firstMatch(of: Self.wordBefore) {
            if match.2 != nil { bound = bound ?? match.2 }
            start = match.range.lowerBound
        }
        self.range = start..<range.upperBound

        let calendar = MailDate.calendar
        self.period = switch bound?.lowercased() {
        case "seit", "ab", "since": Period(start: period.start)
        case "nach", "after": Period(start: period.end.flatMap { calendar.date(byAdding: .day, value: 1, to: $0) })
        case "vor", "before": Period(end: period.start.flatMap { calendar.date(byAdding: .day, value: -1, to: $0) })
        case "bis", "until": Period(end: period.end)
        default: period
        }
    }

    /// Words that belong to a time expression and would only disturb the search. Group 2 sets a bound.
    private nonisolated(unsafe) static let wordBefore =
        #/(?:^|\s)((seit|ab|since|nach|after|vor|before|bis|until)|im|in|aus|vom|von|am|dem|den|der|des|jahr|jahre|anfang|mitte|ende|the|of|from|on|during|year|early|late)\s*$/#
        .ignoresCase()
}

// MARK: - Rules

extension PeriodPhrase {
    private struct Rule {
        let pattern: Regex<AnyRegexOutput>
        /// Only counts after a word like "in" or "seit".
        let needsWordBefore: Bool
        let period: (AnyRegexOutput, Calculator) -> Period?

        init(_ pattern: String, needsWordBefore: Bool = false, period: @escaping (AnyRegexOutput, Calculator) -> Period?) {
            // The patterns are constants, covered by PeriodPhraseTests.
            self.pattern = try! Regex("\\b(?:\(pattern))\\b").ignoresCase().wordBoundaryKind(.simple)
            self.needsWordBefore = needsWordBefore
            self.period = period
        }
    }

    private static let months = [
        ["januar", "january", "jänner"], ["februar", "february"], ["märz", "march"], ["april"], ["mai", "may"],
        ["juni", "june"], ["juli", "july"], ["august"], ["september"], ["oktober", "october"], ["november"],
        ["dezember", "december"]
    ]
    /// Seasons in the order of the year, each with the month it starts in.
    private static let seasons = [
        (["frühling", "frühjahr", "spring"], 3), (["sommer", "summer"], 6), (["herbst", "autumn", "fall"], 9), (["winter"], 12)
    ]
    private static let units: [(words: [String], unit: Calendar.Component)] = [
        (["tag", "tage", "tagen", "day", "days"], .day),
        (["woche", "wochen", "week", "weeks"], .weekOfYear),
        (["monat", "monate", "monaten", "monats", "month", "months"], .month),
        (["jahr", "jahre", "jahren", "jahres", "year", "years"], .year)
    ]
    private static let numbers = [
        ["ein", "einem", "einer", "eine", "one", "a", "an"], ["zwei", "two"], ["drei", "three"], ["vier", "four"],
        ["fünf", "five"], ["sechs", "six"], ["sieben", "seven"], ["acht", "eight"], ["neun", "nine"], ["zehn", "ten"]
    ]

    private static let anyMonth = months.joined().joined(separator: "|")
    private static let anySeason = seasons.flatMap(\.0).joined(separator: "|")
    private static let anyUnit = units.flatMap(\.words).joined(separator: "|")
    private static let anyNumber = "\\d{1,2}|" + numbers.joined().joined(separator: "|")
    private static let year = "(?:19|20)\\d\\d"
    private static let which = "(vorletzte|letzte|vergangene|vorige|diese|last|past|previous|this)[nrsm]?"

    /// Tried in this order, so the more specific expression wins.
    private nonisolated(unsafe) static let rules: [Rule] = [
        // 24.12.2020
        Rule("(\\d{1,2})\\.(\\d{1,2})\\.(\(year))") { match, dates in
            dates.day(year: match.int(3), month: match.int(2), day: match.int(1))
        },
        // 2018 bis 2020
        Rule("(\(year))\\s*(?:-|–|bis|und|to|and|until)\\s*(\(year))") { match, dates in
            Period(start: dates.year(match.int(1))?.start, end: dates.year(match.int(2))?.end)
        },
        // vor drei Jahren, two weeks ago
        Rule("vor\\s+(\(anyNumber))\\s+(\(anyUnit))") { match, dates in
            dates.ago(number(match.text(1)), unit(match.text(2)))
        },
        Rule("(\(anyNumber))\\s+(\(anyUnit))\\s+ago") { match, dates in
            dates.ago(number(match.text(1)), unit(match.text(2)))
        },
        // in den letzten drei Monaten, last 3 months
        Rule("(?:letzten|vergangenen|last|past)\\s+(\(anyNumber))\\s+(\(anyUnit))") { match, dates in
            dates.last(number(match.text(1)), unit(match.text(2)))
        },
        // März 2020, Sommer 2021
        Rule("(\(anyMonth))\\s+(?:of\\s+)?(\(year))") { match, dates in
            dates.month(index(of: match.text(1), in: months).map { $0 + 1 }, year: match.int(2))
        },
        Rule("(\(anySeason))\\s+(?:of\\s+)?(\(year))") { match, dates in
            dates.season(seasonStart(match.text(1)), year: match.int(2))
        },
        // letztes Jahr, diese Woche
        Rule("\(which)\\s+(\(anyUnit))") { match, dates in
            unit(match.text(2)).flatMap { dates.ago(stepsBack(match.text(1)), $0) }
        },
        // letzten Sommer, last March
        Rule("\(which)\\s+(\(anySeason))") { match, dates in
            dates.latestSeason(seasonStart(match.text(2)), stepsBack: stepsBack(match.text(1)))
        },
        Rule("\(which)\\s+(\(anyMonth))") { match, dates in
            dates.latestMonth(index(of: match.text(2), in: months).map { $0 + 1 }, stepsBack: stepsBack(match.text(1)))
        },
        // im Sommer, seit März: the most recent one, which may still be running. Alone, "may" and "fall" are
        // ordinary words.
        Rule("(\(anySeason))", needsWordBefore: true) { match, dates in
            dates.latestSeason(seasonStart(match.text(1)), stepsBack: 0)
        },
        Rule("(\(anyMonth))", needsWordBefore: true) { match, dates in
            dates.latestMonth(index(of: match.text(1), in: months).map { $0 + 1 }, stepsBack: 0)
        },
        Rule("(heute|today|gestern|yesterday|vorgestern)") { match, dates in
            dates.ago(["heute", "today"].contains(match.text(1)) ? 0 : match.text(1) == "vorgestern" ? 2 : 1, .day)
        },
        Rule("(\(year))") { match, dates in dates.year(match.int(1)) }
    ]

    private static func index(of word: String, in names: [[String]]) -> Int? {
        names.firstIndex { $0.contains(word) }
    }

    private static func number(_ word: String) -> Int? {
        Int(word) ?? index(of: word, in: numbers).map { $0 + 1 }
    }

    private static func unit(_ word: String) -> Calendar.Component? {
        units.first { $0.words.contains(word) }?.unit
    }

    private static func seasonStart(_ word: String) -> Int? {
        seasons.first { $0.0.contains(word) }?.1
    }

    private static func stepsBack(_ word: String) -> Int {
        switch word {
        case "diese", "this": 0
        case "vorletzte": 2
        default: 1
        }
    }
}

private extension AnyRegexOutput {
    func text(_ group: Int) -> String { (self[group].substring ?? "").lowercased() }
    func int(_ group: Int) -> Int? { Int(text(group)) }
}

// MARK: - Dates

private struct Calculator {
    let today: Date
    private let calendar = MailDate.calendar

    init(today: Date) {
        self.today = today
    }

    func day(year: Int?, month: Int?, day: Int?) -> Period? {
        let parts = DateComponents(year: year, month: month, day: day)
        // `date(from:)` turns 31 February into 3 March.
        guard let date = calendar.date(from: parts), calendar.component(.day, from: date) == day else { return nil }
        return Period(.day, around: date)
    }

    func month(_ month: Int?, year: Int?) -> Period? {
        guard let month, let date = calendar.date(from: DateComponents(year: year, month: month)) else { return nil }
        return Period(.month, around: date)
    }

    func year(_ year: Int?) -> Period? {
        calendar.date(from: DateComponents(year: year)).map { Period(.year, around: $0) }
    }

    /// Three months from the given one. "Winter 2020" starts in December 2020.
    func season(_ firstMonth: Int?, year: Int?) -> Period? {
        guard let start = month(firstMonth, year: year)?.start,
              let end = calendar.date(byAdding: DateComponents(month: 3, day: -1), to: start) else { return nil }
        return Period(start: start, end: end)
    }

    /// The whole day, week, month or year that lies this far back.
    func ago(_ count: Int?, _ unit: Calendar.Component?) -> Period? {
        guard let count, let unit, let date = calendar.date(byAdding: unit, value: -count, to: today) else { return nil }
        return Period(unit, around: date)
    }

    /// From this far back until today.
    func last(_ count: Int?, _ unit: Calendar.Component?) -> Period? {
        guard let count, let unit, let start = calendar.date(byAdding: unit, value: -count, to: today) else { return nil }
        return Period(start: start, end: today)
    }

    func latestSeason(_ firstMonth: Int?, stepsBack: Int) -> Period? {
        latest(stepsBack) { season(firstMonth, year: $0) }
    }

    func latestMonth(_ number: Int?, stepsBack: Int) -> Period? {
        latest(stepsBack) { month(number, year: $0) }
    }

    /// 0 is the most recent one that has begun, 1 the last one that is over, 2 the one before.
    private func latest(_ stepsBack: Int, inYear period: (Int) -> Period?) -> Period? {
        let thisYear = calendar.component(.year, from: today)
        let candidates = (0...4).compactMap { period(thisYear - $0) }
        if stepsBack == 0 {
            return candidates.first { $0.start ?? .distantFuture <= today }
        }
        return candidates.filter { $0.end ?? .distantFuture < today }.dropFirst(stepsBack - 1).first
    }
}
