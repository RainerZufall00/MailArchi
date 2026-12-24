import MailArchiKit
import SwiftUI

/// Runs example sentences through the language model and compares the results. The simulators in CI have no
/// model, so testers do this on a real device, after every change to the instructions or a new iOS version.
struct SentenceTestView: View {
    @State private var results: [SentenceExample: String] = [:]
    @State private var isRunning = false

    var body: some View {
        List {
            Section {
                Button(isRunning ? "Läuft …" : "Alle Sätze auswerten", action: run).disabled(isRunning)
                if results.count == SentenceExample.all.count {
                    ShareLink("Ergebnis teilen", item: report)
                }
            } footer: {
                Text("\(correctCount) von \(results.count) richtig")
            }
            ForEach(SentenceExample.all, id: \.self) { example in
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: example.sentence)
                    if let result = results[example] {
                        Label { Text(verbatim: result) } icon: {
                            Image(systemName: result == example.expected ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(result == example.expected ? .green : .red)
                        }
                        .font(.footnote.monospaced())
                        if result != example.expected {
                            Text("Erwartet: \(example.expected)").font(.footnote.monospaced()).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Satzsuche testen")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var correctCount: Int {
        results.count { $0.key.expected == $0.value }
    }

    private var report: String {
        let lines = SentenceExample.all.map { example in
            let result = results[example] ?? ""
            return "\(result == example.expected ? "✓" : "✗") \(example.sentence)\n   \(result)" + (result == example.expected ? "" : "\n   erwartet: \(example.expected)")
        }
        return (["\(correctCount)/\(results.count), \(ProcessInfo.processInfo.operatingSystemVersionString)"] + lines).joined(separator: "\n")
    }

    private func run() {
        results = [:]
        isRunning = true
        Task {
            defer { isRunning = false }
            for example in SentenceExample.all {
                do {
                    let request = try await SentenceSearch.request(for: example.sentence, now: SentenceExample.today)
                    results[example] = SentenceExample.describe(request)
                } catch {
                    results[example] = "\(error)"
                }
            }
        }
    }
}

struct SentenceExample: Hashable {
    let sentence: String
    /// "sender | keywords | first day – last day"
    let expected: String

    /// 23 December 2026, so that "last summer" always means the same.
    static let today = MailDate(Date(timeIntervalSince1970: 1_798_027_200))

    static func describe(_ request: SearchRequest) -> String {
        let day = { (date: Date?) in date?.formatted(.iso8601.year().month().day()) ?? "…" }
        let period = request.period.map { "\(day($0.start)) – \(day($0.end))" } ?? ""
        return [request.sender ?? "", request.text.lowercased(), period].joined(separator: " | ")
    }

    static let all: [SentenceExample] = [
        ("Rechnung von der Telekom letzten Sommer", "telekom | rechnung | 2026-06-01 – 2026-08-31"),
        ("Rechnungen von Hellstrom aus dem Jahr 2024", "hellstrom | rechnung | 2024-01-01 – 2024-12-31"),
        ("die Mail mit den Impfterminen", " | impftermin | "),
        ("Kündigung vom Handyvertrag im März 2020", " | kündigung handyvertrag | 2020-03-01 – 2020-03-31"),
        ("Was hat Petra letzte Woche geschrieben?", "petra |  | 2026-12-14 – 2026-12-20"),
        ("Einladung zum Elternabend von der Lindenschule", "lindenschule | einladung elternabend | "),
        ("Fahrkarten der Bahn vor zwei Monaten", "bahn | fahrkarte | 2026-10-01 – 2026-10-31"),
        ("Garantie für die Waschmaschine", " | garantie waschmaschine | "),
        ("Bestellungen bei Amazon seit 2022", "amazon | bestellung | 2022-01-01 – …"),
        ("Steuerbescheid 2019", " | steuerbescheid | 2019-01-01 – 2019-12-31"),
        ("Fotos vom Ausflug letzten Herbst", " | foto ausflug | 2026-09-01 – 2026-11-30"),
        ("Angebot von Müller für das Dach", "müller | angebot dach | "),
        ("Protokoll der Sitzung im November", " | protokoll sitzung | 2026-11-01 – 2026-11-30"),
        ("alle Mails vom Finanzamt vor 2018", "finanzamt |  | … – 2017-12-31"),
        ("Zugangsdaten für den Router", " | zugangsdaten router | "),
        ("Mietvertrag Wohnung Lindau", " | mietvertrag wohnung lindau | "),
        ("Reisebestätigung von Booking letztes Jahr", "booking | reisebestätigung | 2025-01-01 – 2025-12-31"),
        ("Versicherungsbeiträge von der Allianz", "allianz | versicherungsbeitrag | "),
        ("Newsletter der Gartenpost vom Frühling", "gartenpost | newsletter | 2026-03-01 – 2026-05-31"),
        ("Kicker im Jahr 2026", " | kicker | 2026-01-01 – 2026-12-31"),
        ("Rezept für Apfelkuchen von Oma", "oma | rezept apfelkuchen | "),
        ("invoice from Hellstrom last summer", "hellstrom | invoice | 2026-06-01 – 2026-08-31"),
        ("train tickets in March 2020", " | train ticket | 2020-03-01 – 2020-03-31"),
        ("offer from Miller about the roof", "miller | offer roof | "),
        ("what did Petra write last week", "petra |  | 2026-12-14 – 2026-12-20"),
        ("warranty for the washing machine", " | warranty washing machine | "),
        ("contract with Vodafone from 2021", "vodafone | contract | 2021-01-01 – 2021-12-31"),
        ("photos of the trip two months ago", " | photo trip | 2026-10-01 – 2026-10-31"),
        ("password reset from GitHub yesterday", "github | password reset | 2026-12-22 – 2026-12-22"),
        ("receipts from Apple since 2023", "apple | receipt | 2023-01-01 – …"),
        ("meeting notes last November", " | meeting note | 2026-11-01 – 2026-11-30")
    ].map { SentenceExample(sentence: $0.0, expected: $0.1) }
}
