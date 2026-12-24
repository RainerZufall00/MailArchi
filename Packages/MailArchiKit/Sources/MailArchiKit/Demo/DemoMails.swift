import Foundation

/// The contents of the demo archive. Every name, address and amount is made up.
enum DemoMails {
    static func all(in language: DemoArchive.Language, now: MailDate) -> [MailDetail] {
        var builder = Builder(language: language, now: now)
        builder.addRecentMails()
        builder.addRecurringMails()
        return builder.mails
    }

    private struct Builder {
        let language: DemoArchive.Language
        let now: MailDate
        var mails: [MailDetail] = []

        private var calendar: Calendar { MailDate.calendar }
        private var family: String { language.pick("Familie", "Family") }
        private var invoices: String { language.pick("Rechnungen", "Invoices") }
        private var electricity: String { invoices + "/" + language.pick("Strom", "Electricity") }
        private var school: String { language.pick("Schule", "School") }
        private var sent: String { language.pick("Gesendet", "Sent") }

        init(language: DemoArchive.Language, now: MailDate) {
            self.language = language
            self.now = now
        }

        mutating func add(_ subject: String, from: String, to: String = "jo@example.org", daysAgo: Int, at hour: Int,
                          _ minute: Int, folder: String = "INBOX", account: Int = 1, text: String, html: String? = nil,
                          attachments: [(name: String, type: String)] = []) {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: now.startOfDay) ?? now.date
            let date = calendar.date(byAdding: DateComponents(hour: hour, minute: minute), to: day) ?? day
            // Nothing from later today.
            let sentDate = min(date, now.date.addingTimeInterval(-Double(mails.count + 1) * 60))
            let id = mails.count + 1
            let summary = MailSummary(id: id, accountId: account, subject: subject, from: from, to: to, sentDate: MailDate(sentDate),
                                      isOutgoing: folder == sent, hasAttachments: !attachments.isEmpty, folderName: folder)
            mails.append(MailDetail(summary: summary, textBody: text, htmlBody: html, attachments: attachments.enumerated().map {
                MailAttachment(id: id * 10 + $0.offset, fileName: $0.element.name, contentType: $0.element.type,
                               size: size(ofType: $0.element.type))
            }))
        }

        private func size(ofType type: String) -> Int {
            switch type {
            case "image/png": logo.count
            case "text/xml": invoiceXML.count
            default: pdf(in: language).count
            }
        }

        mutating func addInvoice(daysAgo: Int, text: String) {
            add(language.pick("Ihre Rechnung", "Your invoice"), from: "rechnung@hellstrom.example", daysAgo: daysAgo, at: 17, 30,
                folder: electricity, text: text, html: invoice(in: language),
                attachments: [("logo.png", "image/png"), (language.pick("Rechnung.pdf", "Invoice.pdf"), "application/pdf")])
        }

        mutating func addRecentMails() {
            add(language.pick("Ihre Fahrkarte nach Lindau", "Your ticket to Lindau"), from: "buchung@bahnreise.example",
                daysAgo: 0, at: 9, 41, folder: language.pick("Reisen", "Travel"),
                text: language.pick("""
                    Gute Reise! Ihre Fahrkarte liegt als PDF bei.

                    Wagen 7, Platz 42, Fenster. Verbindung ansehen: https://bahnreise.example/verbindung
                    """, """
                    Have a good trip! Your ticket is attached as a PDF.

                    Coach 7, seat 42, window. See your connection: https://bahnreise.example/verbindung
                    """),
                attachments: [(language.pick("Fahrkarte.pdf", "Ticket.pdf"), "application/pdf")])
            add(language.pick("Re: Feiertage bei uns?", "Re: Holidays at our place?"), from: "petra77@mailbox.example",
                daysAgo: 0, at: 8, 12, folder: family,
                text: language.pick("""
                    Hallo Jo,

                    sehr gern! Wir bringen den Nachtisch mit und kommen gegen drei. Braucht ihr noch Stühle?

                    Viele Grüße
                    Petra
                    """, """
                    Hi Jo,

                    we'd love to! We'll bring dessert and be there around three. Do you need any more chairs?

                    Best wishes
                    Petra
                    """))
            addInvoice(daysAgo: 1, text: language.pick("Wir buchen 78,40 € ab. Sie haben weniger Strom verbraucht als im Vormonat.",
                                                       "We will debit €78.40. You used less electricity than last month."))
            add(language.pick("Fotos vom Herbstausflug", "Photos from our autumn trip"), from: "jo@example.org",
                to: "petra77@mailbox.example", daysAgo: 1, at: 14, 5, folder: sent,
                text: language.pick("Hallo Petra,\n\nhier sind die Bilder vom See. Das mit dem Steg ist mein Lieblingsbild.\n\nJo",
                                    "Hi Petra,\n\nhere are the pictures of the lake. The one with the jetty is my favourite.\n\nJo"))
            add(language.pick("Lieferung kommt morgen", "Your parcel arrives tomorrow"), from: "info@paketbote.example",
                daysAgo: 1, at: 11, 48,
                text: language.pick("Ihr Paket ist unterwegs. Zustellung morgen zwischen 10 und 12 Uhr.",
                                    "Your parcel is on its way. Delivery tomorrow between 10 am and noon."),
                html: language.pick("""
                    <p>Ihr Paket ist unterwegs.</p><p>Zustellung <b>morgen zwischen 10 und 12 Uhr</b>.</p>
                    <p><a href="https://paketbote.example/verfolgen">Sendung verfolgen</a></p>
                    """, """
                    <p>Your parcel is on its way.</p><p>Delivery <b>tomorrow between 10 am and noon</b>.</p>
                    <p><a href="https://paketbote.example/verfolgen">Track your parcel</a></p>
                    """))
            add(language.pick("E-Rechnung für Ihr Fahrrad", "E-invoice for your bicycle"), from: "werkstatt@radhaus.example",
                daysAgo: 2, at: 16, 40, folder: invoices,
                text: language.pick("Ihr Fahrrad ist fertig. Die Rechnung liegt als XRechnung bei.",
                                    "Your bicycle is ready. The invoice is attached as an e-invoice."),
                attachments: [("xrechnung.xml", "text/xml")])
            add(language.pick("Elternabend am Dienstag", "Parents' evening on Tuesday"), from: "sekretariat@lindenschule.example",
                daysAgo: 4, at: 10, 0, folder: school,
                text: language.pick("""
                    Liebe Eltern,

                    wir laden herzlich zum Elternabend ein. Beginn ist um 19 Uhr in der Aula.

                    Ihr Sekretariat der Lindenschule
                    """, """
                    Dear parents,

                    you are warmly invited to our parents' evening. It starts at 7 pm in the assembly hall.

                    The school office
                    """))
            add(language.pick("Garantie für Ihre Waschmaschine", "Warranty for your washing machine"), from: "service@waschwerk.example",
                daysAgo: 6, at: 15, 20,
                text: language.pick("Ihre Garantie gilt noch zwei Jahre. Die Urkunde liegt bei.",
                                    "Your warranty is valid for two more years. The certificate is attached."),
                attachments: [(language.pick("Garantie.pdf", "Warranty.pdf"), "application/pdf")])
            add(language.pick("Kassenbericht fürs Bootshaus", "Treasurer's report for the boathouse"), from: "vorstand@ruderclub.example",
                to: "kasse@ruderclub.example", daysAgo: 8, at: 19, 45, account: 2,
                text: language.pick("""
                    Hallo,

                    kannst du den Kassenbericht bis Freitag schicken? Dann passt er noch in die Einladung.

                    Danke!
                    """, """
                    Hi,

                    can you send the treasurer's report by Friday? Then it still fits into the invitation.

                    Thanks!
                    """))
        }

        /// Fills three years, so that searching, scrolling and the overview have something to show.
        mutating func addRecurringMails() {
            for month in 1..<36 {
                let days = month * 30
                addInvoice(daysAgo: days, text: language.pick("Wir buchen Ihren Abschlag für Strom ab.",
                                                              "We will debit your monthly payment for electricity."))
                for week in 0..<(2 + month * 7 % 3) {
                    add(language.pick("Neues aus dem Garten", "News from the garden"), from: "news@gartenpost.example",
                        daysAgo: days + week * 7, at: 7, 0,
                        text: language.pick("Was jetzt zu tun ist, steht in dieser Ausgabe.", "This issue tells you what needs doing now."),
                        html: newsletter(in: language))
                }
                if month % 2 == 0 {
                    add(language.pick("Treffen am Wochenende", "Meeting at the weekend"), from: "petra77@mailbox.example",
                        daysAgo: days + 3, at: 20, 15, folder: family,
                        text: language.pick("Hallo Jo,\n\npasst euch Samstag? Wir könnten an den See.\n\nPetra",
                                            "Hi Jo,\n\ndoes Saturday suit you? We could go to the lake.\n\nPetra"))
                    add(language.pick("Re: Treffen am Wochenende", "Re: Meeting at the weekend"), from: "jo@example.org",
                        to: "petra77@mailbox.example", daysAgo: days + 2, at: 7, 50, folder: sent,
                        text: language.pick("Samstag passt gut. Wir bringen Kuchen mit.\n\nJo", "Saturday is fine. We'll bring cake.\n\nJo"))
                    add(language.pick("Mitgliedsbeiträge", "Membership fees"), from: "bank@sparhaus.example", to: "kasse@ruderclub.example",
                        daysAgo: days + 5, at: 6, 30, account: 2,
                        text: language.pick("Ihr Kontoauszug steht bereit.", "Your statement is ready."),
                        attachments: [(language.pick("Kontoauszug.pdf", "Statement.pdf"), "application/pdf")])
                }
                if month % 5 == 0 {
                    add(language.pick("Rechnung für die Inspektion", "Invoice for the inspection"), from: "werkstatt@radhaus.example",
                        daysAgo: days + 9, at: 13, 5, folder: invoices,
                        text: language.pick("Vielen Dank für Ihren Auftrag. Bremsen und Kette sind neu.",
                                            "Thank you for your order. The brakes and the chain are new."),
                        attachments: [(language.pick("Rechnung.pdf", "Invoice.pdf"), "application/pdf")])
                    add(language.pick("Klassenfahrt: Packliste", "School trip: what to pack"), from: "sekretariat@lindenschule.example",
                        daysAgo: days + 11, at: 10, 0, folder: school,
                        text: language.pick("Bitte denken Sie an Regenjacke und Hausschuhe.", "Please remember a raincoat and slippers."))
                }
            }
        }
    }

    private static let logoID = "logo@hellstrom.example"

    private static func invoice(in language: DemoArchive.Language) -> String {
        let title = language.pick("Ihre Rechnung", "Your invoice")
        let amount = language.pick("78,40&nbsp;€", "€78.40")
        let text = language.pick("""
            Guten Tag,<br><br>wir buchen den Betrag in zwei Wochen ab. Sie haben weniger Strom verbraucht als im Vormonat.
            Alle Einzelheiten stehen in der PDF-Datei im Anhang.
            """, """
            Hello,<br><br>we will debit the amount in two weeks. You used less electricity than last month.
            All the details are in the attached PDF file.
            """)
        return """
            <table width="100%" cellpadding="24" cellspacing="0" style="font-family: Georgia, serif; color: #1d1a10">
            <tr><td bgcolor="#ffcf40"><img src="cid:\(logoID)" width="94" height="28" alt="hellstrom">
            <p style="font-size: 17px; margin: 16px 0 0">\(title)</p>
            <p style="font-size: 48px; font-weight: bold; margin: 0">\(amount)</p></td></tr>
            <tr><td bgcolor="#fffaf0" style="font-size: 17px; line-height: 1.45">\(text)</td></tr></table>
            """
    }

    /// Wider than an iPhone, like many real newsletters.
    private static func newsletter(in language: DemoArchive.Language) -> String {
        let name = language.pick("Gartenpost", "Garden Post")
        let text = language.pick("""
            <h2>Jetzt ist Zeit für den Schnitt</h2>Obstbäume vertragen den Schnitt am besten an frostfreien Tagen.
            <a href="https://gartenpost.example/schnitt">So geht es Schritt für Schritt</a>.
            """, """
            <h2>Now is the time for pruning</h2>Fruit trees are best pruned on days without frost.
            <a href="https://gartenpost.example/schnitt">How to do it, step by step</a>.
            """)
        return """
            <body bgcolor="#eef3e6"><table width="640" align="center" cellpadding="28" cellspacing="0" bgcolor="#ffffff" style="font-family: Georgia, serif">
            <tr><td bgcolor="#2f6446" style="color: #ffffff; font-size: 40px">\(name)</td></tr>
            <tr><td style="font-size: 20px; line-height: 1.5">\(text)</td></tr></table></body>
            """
    }

    /// The mail file as the server builds it, as far as the app reads it.
    static func message(for mail: MailDetail) -> Data {
        Data("""
            Subject: \(mail.subject)
            Content-Type: multipart/related; boundary="demo"

            --demo
            Content-Type: image/png
            Content-Transfer-Encoding: base64
            Content-Id: <\(logoID)>

            \(logo.base64EncodedString())
            --demo--
            """.utf8)
    }

    /// The word "hellstrom" as a small picture.
    static let logo = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAPQAAABICAQAAABrLhB7AAADiElEQVR42u2d25qrIAyFod88Rd8rPCR5SOeitS0awkEO1q7l3R6GQP4EIupsezfQL+gGFwA0BNAQQEMADQE0BNBQK9DeLOLVW7JdX9QCKgDNcMOvgLbGTbDtknbdpJFdeI/mSXnNDVpAKMYggAZoCKAhgP5C+WEnBgA9VYSM/gUtvzXdG7IZoK+9PwP0UxzEv/94pEBZGeODxxA0IEf97uFHzC41C5eHJcoYzxEfpP0fthBk7+9B0wa0M8aQIbFjW7H7sXhuvSRbpVuQmqE2aEkJh1ulPxtAfvfjNge1caiSD2Rrjz7T/pd/e2fnLxFHcZg2EuOk9LeoAVKfV7m5shxeNTjpGT3oyCy7sIhXESn/x22R8SHqW+WA5UGELmdjd0+flq6Y7etyhx6GsNpDCWYn+GC/dtrsPA+3DZ9fburFmHu5LWef2y4y7jkN7lrvkriwsnHCqGOzsR+XvtGkAPhNvyz25YXQ4sgCrPtfI+RzQduXcRaXXFIn6cSyrnW96yNW5H9pU/LVbA1cUfW/VxXZ/y5BiOpur1wCNEWnxh3vYalwzEfDygc56AqsH13X0nPhNvfRnJ1bcw4rqGLMtTv4480Xt0Hti/zni60eavF3qdMuLroNrIUcP23QHM9Dwr1BRpflEw/P6HBhNd1yecyq0XxlvM0w2nHqsXOqflpLIjq3z64F+vMOk86cX98LWs6t/g/2nXIbtPzeM6rxoEeJJ+/aAD1wj0ytLFBH0BwcK26v3pXwsTtWgD7t8m2/plAE6IPSn1cBdTPQfIK8jn+SB9Adb6/mLeN2ynEjnzs5rpPRYSVuJ4QYQHdU/DgG31UPKsZm74s8PAz1DYPmpkY70G7a3asvRtBrwygJfPetoLkCwKi1gw/3UOMDr9gYvtXdOka0fPxIg3I6/jZZv5B0Z83nN2gS3+rUAZH4yv++WPLPS/rSIN1rusUjpGiDjhSnsjDOdYT+1acXLPuit9TWUVH0xUnTzP9SDx+jtXf9zcb1vGlJtoi7p7zPNWhqWvBmwjZSrWv9pmdhldz1mfPP+Y31ew2fGIkWgLZH1c3CcUXJz49XBttPCGKT506Fmz7D1vPP3gptp7/Av/1miE3PP3H1sBXay7H2mQetR7j3AM88VrL4rxZwYAIBNATQEEBDAA0BNATQEEBDAA3QEEBDAA0BNATQEEBDAA0BNATQEEADNHQt/QMLQkuXkucQnwAAAABJRU5ErkJggg==") ?? Data()

    /// The beginning of an e-invoice, enough to show what people get to see without the PDF.
    static let invoiceXML = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <Invoice xmlns="urn:oasis:names:specification:ubl:schema:xsd:Invoice-2"><ID>2026-118</ID></Invoice>
        """.utf8)

    /// One page with a heading and a line of text.
    static func pdf(in language: DemoArchive.Language) -> Data {
        let title = language.pick("Beispieldokument", "Sample document")
        // Without umlauts, which the font would need an encoding for.
        let line = language.pick("Dieses PDF ist Teil der Demo. Alle Angaben sind erfunden.",
                                 "This PDF is part of the demo. Everything in it is made up.")
        let text = "BT /F1 26 Tf 60 740 Td (\(title)) Tj /F1 13 Tf 0 -36 Td (\(line)) Tj ET"
        let objects = [
            "<</Type/Catalog/Pages 2 0 R>>", "<</Type/Pages/Kids[3 0 R]/Count 1>>",
            "<</Type/Page/Parent 2 0 R/MediaBox[0 0 595 842]/Resources<</Font<</F1 5 0 R>>>>/Contents 4 0 R>>",
            "<</Length \(text.utf8.count)>>stream\n\(text)\nendstream", "<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>"
        ]
        var file = "%PDF-1.4\n"
        var offsets: [Int] = []
        for (index, object) in objects.enumerated() {
            offsets.append(file.utf8.count)
            file += "\(index + 1) 0 obj\n\(object)\nendobj\n"
        }
        let table = file.utf8.count
        file += "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n"
        for offset in offsets {
            let digits = String(offset)
            file += String(repeating: "0", count: 10 - digits.count) + digits + " 00000 n \n"
        }
        file += "trailer<</Size \(objects.count + 1)/Root 1 0 R>>\nstartxref\n\(table)\n%%EOF"
        return Data(file.utf8)
    }
}
