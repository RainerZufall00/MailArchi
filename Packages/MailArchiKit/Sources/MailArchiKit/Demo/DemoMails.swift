import Foundation

/// The contents of the demo archive. Every name, address and amount is made up.
enum DemoMails {
    static func all(now: MailDate) -> [MailDetail] {
        var builder = Builder(now: now)
        builder.addRecentMails()
        builder.addRecurringMails()
        return builder.mails
    }

    private struct Builder {
        let now: MailDate
        var mails: [MailDetail] = []

        private var calendar: Calendar { MailDate.calendar }

        init(now: MailDate) {
            self.now = now
        }

        mutating func add(_ subject: String, from: String, to: String = "jo@example.org", daysAgo: Int, at hour: Int,
                          _ minute: Int, folder: String = "INBOX", account: Int = 1, text: String, html: String? = nil,
                          attachments: [(name: String, type: String)] = []) {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: now.startOfDay) ?? now.date
            let date = calendar.date(byAdding: DateComponents(hour: hour, minute: minute), to: day) ?? day
            // Nothing from later today.
            let sent = min(date, now.date.addingTimeInterval(-Double(mails.count + 1) * 60))
            let id = mails.count + 1
            let summary = MailSummary(id: id, accountId: account, subject: subject, from: from, to: to, sentDate: MailDate(sent),
                                      isOutgoing: folder == "Gesendet", hasAttachments: !attachments.isEmpty, folderName: folder)
            mails.append(MailDetail(summary: summary, textBody: text, htmlBody: html, attachments: attachments.enumerated().map {
                MailAttachment(id: id * 10 + $0.offset, fileName: $0.element.name, contentType: $0.element.type,
                               size: $0.element.type == "image/png" ? logo.count : pdf.count)
            }))
        }

        mutating func addRecentMails() {
            add("Ihre Fahrkarte nach Lindau", from: "buchung@bahnreise.example", daysAgo: 0, at: 9, 41, folder: "Reisen",
                text: "Gute Reise! Ihre Fahrkarte liegt als PDF bei.\n\nWagen 7, Platz 42, Fenster. Verbindung ansehen: https://bahnreise.example/verbindung",
                attachments: [("Fahrkarte.pdf", "application/pdf")])
            add("Re: Feiertage bei uns?", from: "petra77@mailbox.example", daysAgo: 0, at: 8, 12, folder: "Familie",
                text: "Hallo Jo,\n\nsehr gern! Wir bringen den Nachtisch mit und kommen gegen drei. Braucht ihr noch Stühle?\n\nViele Grüße\nPetra")
            add("Ihre Rechnung", from: "rechnung@hellstrom.example", daysAgo: 1, at: 17, 30, folder: "Rechnungen/Strom",
                text: "Wir buchen 78,40 € ab. Sie haben weniger Strom verbraucht als im Vormonat.", html: invoice,
                attachments: [("logo.png", "image/png"), ("Rechnung.pdf", "application/pdf")])
            add("Fotos vom Herbstausflug", from: "jo@example.org", to: "petra77@mailbox.example", daysAgo: 1, at: 14, 5, folder: "Gesendet",
                text: "Hallo Petra,\n\nhier sind die Bilder vom See. Das mit dem Steg ist mein Lieblingsbild.\n\nJo")
            add("Lieferung kommt morgen", from: "info@paketbote.example", daysAgo: 1, at: 11, 48,
                text: "Ihr Paket ist unterwegs. Zustellung morgen zwischen 10 und 12 Uhr.",
                html: "<p>Ihr Paket ist unterwegs.</p><p>Zustellung <b>morgen zwischen 10 und 12 Uhr</b>.</p><p><a href=\"https://paketbote.example/verfolgen\">Sendung verfolgen</a></p>")
            add("Elternabend am Dienstag", from: "sekretariat@lindenschule.example", daysAgo: 4, at: 10, 0, folder: "Schule",
                text: "Liebe Eltern,\n\nwir laden herzlich zum Elternabend ein. Beginn ist um 19 Uhr in der Aula.\n\nIhr Sekretariat der Lindenschule")
            add("Garantie für Ihre Waschmaschine", from: "service@waschwerk.example", daysAgo: 6, at: 15, 20,
                text: "Ihre Garantie gilt noch zwei Jahre. Die Urkunde liegt bei.", attachments: [("Garantie.pdf", "application/pdf")])
            add("Kassenbericht fürs Bootshaus", from: "vorstand@ruderclub.example", to: "kasse@ruderclub.example", daysAgo: 8, at: 19, 45,
                account: 2, text: "Hallo,\n\nkannst du den Kassenbericht bis Freitag schicken? Dann passt er noch in die Einladung.\n\nDanke!")
        }

        /// Fills three years, so that searching, scrolling and the overview have something to show.
        mutating func addRecurringMails() {
            for month in 1..<36 {
                let days = month * 30
                add("Ihre Rechnung", from: "rechnung@hellstrom.example", daysAgo: days, at: 17, 30, folder: "Rechnungen/Strom",
                    text: "Wir buchen Ihren Abschlag für Strom ab.", html: invoice,
                    attachments: [("logo.png", "image/png"), ("Rechnung.pdf", "application/pdf")])
                for week in 0..<(2 + month * 7 % 3) {
                    add("Neues aus dem Garten", from: "news@gartenpost.example", daysAgo: days + week * 7, at: 7, 0,
                        text: "Was jetzt zu tun ist, steht in dieser Ausgabe.", html: newsletter)
                }
                if month % 2 == 0 {
                    add("Treffen am Wochenende", from: "petra77@mailbox.example", daysAgo: days + 3, at: 20, 15, folder: "Familie",
                        text: "Hallo Jo,\n\npasst euch Samstag? Wir könnten an den See.\n\nPetra")
                    add("Re: Treffen am Wochenende", from: "jo@example.org", to: "petra77@mailbox.example", daysAgo: days + 2, at: 7, 50,
                        folder: "Gesendet", text: "Samstag passt gut. Wir bringen Kuchen mit.\n\nJo")
                    add("Mitgliedsbeiträge", from: "bank@sparhaus.example", to: "kasse@ruderclub.example", daysAgo: days + 5, at: 6, 30,
                        account: 2, text: "Ihr Kontoauszug steht bereit.", attachments: [("Kontoauszug.pdf", "application/pdf")])
                }
                if month % 5 == 0 {
                    add("Rechnung für die Inspektion", from: "werkstatt@radhaus.example", daysAgo: days + 9, at: 13, 5, folder: "Rechnungen",
                        text: "Vielen Dank für Ihren Auftrag. Bremsen und Kette sind neu.", attachments: [("Rechnung.pdf", "application/pdf")])
                    add("Klassenfahrt: Packliste", from: "sekretariat@lindenschule.example", daysAgo: days + 11, at: 10, 0, folder: "Schule",
                        text: "Bitte denken Sie an Regenjacke und Hausschuhe.")
                }
            }
        }
    }

    private static let logoID = "logo@hellstrom.example"

    private static let invoice = """
        <table width="100%" cellpadding="24" cellspacing="0" style="font-family: Georgia, serif; color: #1d1a10">
        <tr><td bgcolor="#ffcf40"><img src="cid:\(logoID)" width="94" height="28" alt="hellstrom">
        <p style="font-size: 17px; margin: 16px 0 0">Ihre Rechnung</p>
        <p style="font-size: 48px; font-weight: bold; margin: 0">78,40&nbsp;€</p></td></tr>
        <tr><td bgcolor="#fffaf0" style="font-size: 17px; line-height: 1.45">Guten Tag,<br><br>wir buchen den Betrag in zwei Wochen ab.
        Sie haben weniger Strom verbraucht als im Vormonat. Alle Einzelheiten stehen in der PDF-Datei im Anhang.</td></tr></table>
        """

    /// Wider than an iPhone, like many real newsletters.
    private static let newsletter = """
        <body bgcolor="#eef3e6"><table width="640" align="center" cellpadding="28" cellspacing="0" bgcolor="#ffffff" style="font-family: Georgia, serif">
        <tr><td bgcolor="#2f6446" style="color: #ffffff; font-size: 40px">Gartenpost</td></tr>
        <tr><td style="font-size: 20px; line-height: 1.5"><h2>Jetzt ist Zeit für den Schnitt</h2>Obstbäume vertragen den Schnitt am besten an
        frostfreien Tagen. <a href="https://gartenpost.example/schnitt">So geht es Schritt für Schritt</a>.</td></tr></table></body>
        """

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

    /// One page with a heading and a line of text.
    static let pdf: Data = {
        let text = "BT /F1 26 Tf 60 740 Td (Beispieldokument) Tj /F1 13 Tf 0 -36 Td (Dieses PDF gehoert zum Demo-Archiv. Alle Angaben sind erfunden.) Tj ET"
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
    }()
}
