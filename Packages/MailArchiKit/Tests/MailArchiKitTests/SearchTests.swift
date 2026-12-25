import Foundation
import Testing
@testable import MailArchiKit

struct SearchTextTests {
    @Test(arguments: [
        ("Rechnung", "Rechnung"),
        ("AW:Rechnung", "AW Rechnung"),
        ("R&D", "R D"),
        ("Foo(Bar)", "Foo Bar"),
        ("O'Brien <ob@example.org>", "O Brien ob@example.org"),
        (#""am See""#, #""am See""#),
        (#""Termin 10:30""#, "Termin 10 30"),
        ("https://example.org/bericht", "example.org/bericht"),
        ("subject:AW:Rechnung", #"subject:"AW:Rechnung""#),
        (#"Subject:"AW:Rechnung" 2019"#, #"subject:"AW:Rechnung" 2019"#),
        ("from:hellstrom Rechnung", #"from:"hellstrom" Rechnung"#),
        ("from:", ""),
        (#""offen"#, "offen"),
        ("Bericht - , &", "Bericht"),
        ("???", ""),
        ("  viel   Platz ", "viel Platz"),
        ("C++", "C++")
    ])
    func query(input: String, expected: String) {
        #expect(SearchText.serverQuery(for: input) == expected)
    }
}

struct SearchRequestTests {
    @Test func emptyRequestListsEverything() {
        let request = SearchRequest()
        #expect(request.isSearchable)
        #expect(request.queryItems(page: 1, pageSize: 50).map(\.name) == ["page", "pageSize"])
        #expect(SearchRequest(order: .sender).queryItems(page: 1, pageSize: 50).prefix(2).map(\.value) == ["from", "asc"])
    }

    @Test func searchesInTheSubject() {
        #expect(SearchRequest(subject: "Wochenende: am See").serverQuery == #"subject:"Wochenende: am See""#)
    }

    @Test func unreadableTextIsNoRequestForEverything() {
        #expect(!SearchRequest(text: "???").isSearchable)
        #expect(!SearchRequest(sender: " ").isSearchable)
        #expect(!SearchRequest(subject: " ").isSearchable)
        #expect(SearchRequest(text: "  ").isSearchable)
    }

    @Test func putsFiltersIntoParameters() {
        let request = SearchRequest(text: "Rechnung", sender: "Müller", period: period("2025-06-01", "2025-08-31"),
                                    accountId: 3, folder: "Rechnungen/Strom", direction: .incoming)
        let items = request.queryItems(page: 2, pageSize: 50)
        #expect(items.map { "\($0.name)=\($0.value ?? "")" } == [
            #"q=Rechnung from:"mueller""#, "from=2025-06-01", "to=2025-08-31", "accountId=3",
            "folder=Rechnungen/Strom", "direction=incoming", "page=2", "pageSize=50"
        ])
    }

    @Test func keepsPlusSignsInURLs() throws {
        let client = ArchiveClient(address: try ServerAddress("archiv.example.org"), key: "")
        let url = client.url("emails", query: SearchRequest(text: "C++ & mehr").queryItems(page: 1, pageSize: 1))
        #expect(url.absoluteString == "https://archiv.example.org/api/v1/emails?q=C%2B%2B%20mehr&page=1&pageSize=1")
    }

    @Test func periodSortsItsEnds() {
        #expect(period("2025-08-31", "2025-06-01") == period("2025-06-01", "2025-08-31"))
    }

    @Test func periodIncludesBothDays() {
        let july = Period(.month, around: wallClock("2025-07-15").date)
        #expect(july == period("2025-07-01", "2025-07-31"))
        #expect(july.contains(wallClock("2025-07-01T00:00:00")))
        #expect(july.contains(wallClock("2025-07-31T23:59:59")))
        #expect(!july.contains(wallClock("2025-08-01")))
    }
}

struct RelatedMailsTests {
    private func mail(_ subject: String, isOutgoing: Bool = false) -> MailSummary {
        var mail = summary(1, from: "petra@example.org")
        mail.subject = subject
        mail.isOutgoing = isOutgoing
        return mail
    }

    @Test(arguments: [
        ("Feiertage bei uns?", "Feiertage bei uns?"),
        ("Re: Feiertage bei uns?", "Feiertage bei uns?"),
        ("AW: Re[2]:WG : Angebot", "Angebot"),
        ("Regen am Freitag", "Regen am Freitag"),
        ("Rede: Entwurf", "Rede: Entwurf"),
        (#"Re: Angebot "Dach und Gaube" 2025"#, "Dach und Gaube"),
        ("Re: ", nil),
        ("", nil)
    ])
    func findsTheSameSubject(subject: String, part: String?) {
        #expect(mail(subject).withSameSubject == part.map { SearchRequest(subject: $0) })
    }

    @Test func findsMailsFromTheOtherSide() {
        #expect(mail("x").fromCorrespondent == SearchRequest(sender: "petra@example.org"))
        #expect(mail("x", isOutgoing: true).fromCorrespondent == SearchRequest(sender: "jo@example.org"))
    }
}

struct PeriodPhraseTests {
    /// A Wednesday.
    private let now = wallClock("2026-12-23T18:00:00")

    @Test(arguments: [
        ("Rechnung letzten Sommer", "Rechnung", "2026-06-01", "2026-08-31"),
        ("Rechnung vom vorletzten Sommer", "Rechnung", "2025-06-01", "2025-08-31"),
        ("Mails aus dem letzten Winter", "Mails", "2025-12-01", "2026-02-28"),
        ("Fotos diesen Winter", "Fotos", "2026-12-01", "2027-02-28"),
        ("Urlaub im Sommer 2021", "Urlaub", "2021-06-01", "2021-08-31"),
        ("Vertrag aus dem Jahr 2019", "Vertrag", "2019-01-01", "2019-12-31"),
        ("Kündigung März 2020 Handy", "Kündigung Handy", "2020-03-01", "2020-03-31"),
        ("Rechnung im Mai", "Rechnung", "2026-05-01", "2026-05-31"),
        ("Rechnung letzten Dezember", "Rechnung", "2025-12-01", "2025-12-31"),
        ("letztes Jahr Steuer", "Steuer", "2025-01-01", "2025-12-31"),
        ("Einladung letzte Woche", "Einladung", "2026-12-14", "2026-12-20"),
        ("Angebot vor drei Jahren", "Angebot", "2023-01-01", "2023-12-31"),
        ("Angebot vor 2 Monaten", "Angebot", "2026-10-01", "2026-10-31"),
        ("Post von gestern", "Post", "2026-12-22", "2026-12-22"),
        ("Post vom 24.12.2020", "Post", "2020-12-24", "2020-12-24"),
        // No such day, but the year is still worth something.
        ("Post vom 31.02.2020", "Post vom 31.02.", "2020-01-01", "2020-12-31"),
        ("Rechnungen in den letzten 3 Monaten", "Rechnungen", "2026-09-23", "2026-12-23"),
        ("Rechnungen 2018 bis 2020", "Rechnungen", "2018-01-01", "2020-12-31"),
        ("invoice from last summer", "invoice", "2026-06-01", "2026-08-31"),
        ("tickets in March 2020", "tickets", "2020-03-01", "2020-03-31"),
        ("offer two weeks ago", "offer", "2026-12-07", "2026-12-13"),
        ("contract last year", "contract", "2025-01-01", "2025-12-31")
    ])
    func findsPeriods(sentence: String, rest: String, start: String, end: String) {
        let query = SentenceQuery(sentence, now: now)
        #expect(query.period == period(start, end))
        #expect(query.remainder == rest)
    }

    @Test(arguments: [
        ("Steuer seit 2020", "Steuer", "2020-01-01", nil),
        ("Steuer vor 2015", "Steuer", nil, "2014-12-31"),
        ("Steuer bis März 2015", "Steuer", nil, "2015-03-31"),
        ("Steuer nach 2018", "Steuer", "2019-01-01", nil),
        ("invoices since May", "invoices", "2026-05-01", nil)
    ] as [(String, String, String?, String?)])
    func findsOpenPeriods(sentence: String, rest: String, start: String?, end: String?) {
        let query = SentenceQuery(sentence, now: now)
        #expect(query.period == period(start, end))
        #expect(query.remainder == rest)
    }

    @Test(arguments: ["Einladung zum Sommerfest", "Rechnung 20198", "it may rain", "Jahresabschluss", "Herr Winter"])
    func findsNoPeriod(sentence: String) {
        #expect(SentenceQuery(sentence, now: now).period == nil)
        #expect(SentenceQuery(sentence, now: now).remainder == sentence)
    }
}

struct SentenceQueryTests {
    private let query = SentenceQuery("Rechnungen von der Deutschen Telekom letzten Sommer", now: wallClock("2026-12-23"))

    @Test func buildsRequest() {
        #expect(query.remainder == "Rechnungen von der Deutschen Telekom")
        #expect(query.request(sender: "Deutsche Telekom", keywords: ["Rechnung"])
            == SearchRequest(text: "Rechnung", sender: "telekom", period: period("2026-06-01", "2026-08-31")))
    }

    @Test func dropsWhatTheModelMadeUp() {
        #expect(query.request(sender: "Vodafone", keywords: ["Rechnung", "Mahnung"]).text == "Rechnung")
        #expect(query.request(sender: "Vodafone", keywords: []).sender == nil)
    }

    @Test func senderIsNoKeywordAsWell() {
        #expect(query.request(sender: "Telekom", keywords: ["Rechnung", "Telekom", "Rechnung"]).text == "Rechnung")
    }

    @Test(arguments: [
        ("Kicker im Jahr 2026", "Kicker", [], "Kicker", nil),
        ("Kicker Newsletter", "Kicker", ["Newsletter"], "Kicker Newsletter", nil),
        ("Newsletter vom Kicker", "Kicker", ["Newsletter"], "Newsletter", "kicker"),
        ("Was hat Petra letzte Woche geschrieben?", "Petra", [], "", "petra"),
        ("what did Petra write last week", "Petra", [], "", "petra"),
        ("Bestellungen bei Amazon seit 2022", "Amazon", ["Bestellung"], "Bestellung", "amazon"),
        ("Fahrkarten der Bahn vor zwei Monaten", "Bahn", ["Fahrkarte"], "Fahrkarte", "bahn"),
        ("contract with Vodafone from 2021", "Vodafone", ["contract"], "contract", "vodafone")
    ] as [(String, String, [String], String, String?)])
    func onlyNamesTheSentenceCallsSendersAreSenders(sentence: String, name: String, keywords: [String], text: String, sender: String?) {
        let request = SentenceQuery(sentence, now: wallClock("2026-12-23")).request(sender: name, keywords: keywords)
        #expect(request.text == text)
        #expect(request.sender == sender)
    }

    @Test func unknownSendersBecomeWords() async {
        let api = FakeAPI { request, _ in MailPage(items: [], totalItems: request.sender == "petra" ? 3 : 0) }
        let known = SearchRequest(sender: "petra")
        #expect(await api.search(for: known) == known)
        #expect(await api.search(for: SearchRequest(text: "Rechnung", sender: "oma")) == SearchRequest(text: "Rechnung oma", direction: .incoming))
        // Without a sender, there is nothing to ask for.
        let searches = await api.searches.count
        #expect(await api.search(for: SearchRequest(text: "Rechnung")) == SearchRequest(text: "Rechnung"))
        #expect(await api.searches.count == searches)
        // Without a connection, the results will say so.
        await api.setAnswer { _, _ throws(ArchiveError) in throw .unreachable }
        #expect(await api.search(for: known) == known)
    }

    @Test func senderCanBecomeAWord() {
        let request = SearchRequest(text: "Rechnung", sender: "Müller")
        #expect(request.withSenderAsWord == SearchRequest(text: "Rechnung Müller", direction: .incoming))
        #expect(SearchRequest(text: "Rechnung").withSenderAsWord == nil)
    }

    @Test func wordCanBecomeASender() {
        #expect(SearchRequest(text: "Kicker", accountId: 1).withWordAsSender == SearchRequest(sender: "Kicker", accountId: 1))
        #expect(SearchRequest(text: "Rechnung Kicker").withWordAsSender == nil)
        #expect(SearchRequest(text: "from:kicker").withWordAsSender == nil)
        #expect(SearchRequest().withWordAsSender == nil)
    }
}

@MainActor
struct MailListTests {
    @Test func loadsPagesWithoutDuplicates() async {
        let api = FakeAPI { _, page in
            // A new mail arrived between the two requests and pushed mail 2 onto the second page.
            MailPage(items: page == 1 ? [summary(3), summary(2)] : [summary(2), summary(1)], totalItems: 4)
        }
        let list = MailList(SearchRequest(), api: api, pageSize: 2)
        await list.loadIfNeeded()
        #expect(list.mails.map(\.id) == [3, 2])
        #expect(list.hasMore)
        await list.loadMore(after: list.mails[1])
        #expect(list.mails.map(\.id) == [3, 2, 1])
    }

    @Test func stopsAtAnEmptyPage() async {
        let api = FakeAPI { _, page in MailPage(items: page == 1 ? [summary(1)] : [], totalItems: 5) }
        let list = MailList(SearchRequest(), api: api)
        await list.reload()
        await list.loadMore(after: list.mails[0])
        #expect(!list.hasMore)
    }

    @Test func continuesAfterAFailureAtTheEnd() async {
        let api = FakeAPI { _, page throws(ArchiveError) in
            guard page == 1 else { throw .unreachable }
            return MailPage(items: [summary(2)], totalItems: 2)
        }
        let list = MailList(SearchRequest(), api: api)
        await list.reload()
        #expect(!list.isAtEnd)
        await list.loadMore(after: list.mails[0])
        #expect(list.phase == .failed(.unreachable))
        #expect(list.isAtEnd)
        #expect(list.mails.map(\.id) == [2])

        await api.setAnswer { _, page in MailPage(items: [summary(3 - page)], totalItems: 2) }
        await list.loadNextPage()
        #expect(list.phase == .ready)
        #expect(list.mails.map(\.id) == [2, 1])
    }

    @Test func loadsOnlyOnce() async {
        let api = FakeAPI()
        let list = MailList(SearchRequest(), api: api)
        await list.loadIfNeeded()
        await list.loadIfNeeded()
        #expect(await api.searches.count == 1)
    }

    @Test func keepsKnownMailsWhenTheServerIsAway() async {
        let list = MailList(SearchRequest(), api: FakeAPI { _, _ throws(ArchiveError) in throw .unreachable })
        list.prefill([summary(1)])
        await list.reload()
        #expect(list.phase == .failed(.unreachable))
        #expect(list.mails.map(\.id) == [1])
    }

    @Test func knowsNeighbors() async {
        let list = MailList(SearchRequest(), api: FakeAPI { _, _ in MailPage(items: [summary(3), summary(2), summary(1)], totalItems: 3) })
        await list.reload()
        #expect(list.neighbors(of: summary(2)).previous?.id == 3)
        #expect(list.neighbors(of: summary(2)).next?.id == 1)
        #expect(list.neighbors(of: summary(3)).previous == nil)
        #expect(list.neighbors(of: summary(9)).next == nil)
    }

    @Test func groupsByDayAndMonth() {
        let mails = [summary(5, sent: "2026-12-23T00:10:00"), summary(4, sent: "2026-12-22T23:50:00"),
                     summary(3, sent: "2026-12-01"), summary(2, sent: "2026-11-30"), summary(1, sent: "2026-11-02")]
        let sections = mails.sections(now: wallClock("2026-12-23T18:00:00"))
        #expect(sections.map(\.title) == [.today, .yesterday, .month(wallClock("2026-12-01").date), .month(wallClock("2026-11-01").date)])
        #expect(sections.map { $0.mails.map(\.id) } == [[5], [4], [3], [2, 1]])
    }
}
