# App Store

What App Store Connect asks for, ready to paste. Limits: name and subtitle 30 characters, keywords 100, promotional
text 170.

## Deutsch

**Name:** MailArchi

**Untertitel:** Client für Mail-Archiver

**Werbetext:** Finde alte Mails aus deinem eigenen Mail-Archiver, auch unterwegs. Schnell, übersichtlich und ohne Umweg über den Browser.

**Schlüsselwörter:** archiv,email,imap,selfhosted,homelab,suche,backup,postfach,offline,anhang,rechnung

**Beschreibung:**

MailArchi durchsucht dein eigenes Mail-Archiv auf iPhone und iPad. Du brauchst dafür einen Server mit der freien Software Mail-Archiver. Die App liest nur: Sie löscht und ändert nichts.

FINDEN
• Suche nach Wörtern, Absender, Zeitraum, Ordner und Konto. Jeder Filter lässt sich einzeln ändern oder entfernen.
• Suchen merken, die du oft brauchst.
• Suche in Alltagssprache: Aus „Rechnung von den Stadtwerken letzten Sommer“ werden Absender, Stichwort und Zeitraum. Das erledigt dein Gerät selbst. Nötig ist Apple Intelligence.
• Siri, Kurzbefehle und ein Widget führen direkt zur Suche.

LESEN
• Newsletter, einfache Mails und Anhänge in einer aufgeräumten Ansicht, hell und dunkel.
• E-Rechnungen (XRechnung) erscheinen als lesbares PDF.
• Von einer Mail zu allen Mails desselben Absenders oder mit demselben Betreff.
• Mails drucken oder als PDF teilen, Wörter im Text finden.
• Die zuletzt geöffneten Mails bleiben ohne Internet lesbar.
• Drei Spalten auf dem iPad.

ÜBERBLICK
• Dein Archiv in Zahlen: Mails pro Monat und Jahr, empfangen und gesendet, häufigste Absender und der Stand jedes Kontos.

PRIVAT
• Die App spricht nur mit deinem Server. Keine Werbung, keine Statistik, kein Benutzerkonto beim Entwickler.
• Face ID, Touch ID oder der Gerätecode schützen dein Archiv.
• Auch für Server hinter einer zusätzlichen Anmeldung wie Cloudflare Access.
• Verlinkte Bilder in Mails kommen wie in anderen Mail-Apps vom Server des Absenders.

Ohne Server kannst du die App mit erfundenen Beispielmails ausprobieren.

MailArchi ist kostenlos und quelloffen. Die App ist ein inoffizieller Client und gehört nicht zum Projekt Mail-Archiver.

## English

**Name:** MailArchi

**Subtitle:** Client for Mail-Archiver

**Promotional text:** Find old mails from your own Mail-Archiver, wherever you are. Fast, tidy and without a detour through the browser.

**Keywords:** archive,email,imap,selfhosted,homelab,search,backup,mailbox,offline,attachment,invoice

**Description:**

MailArchi searches your own mail archive on iPhone and iPad. It needs a server that runs the free software Mail-Archiver. The app only reads: it never deletes or changes anything.

FIND
• Search by words, sender, dates, folder and account. Every filter can be changed or removed on its own.
• Pin the searches you need often.
• Search in plain language: “invoice from the power company last summer” becomes sender, keyword and dates. Your device does this by itself. It needs Apple Intelligence.
• Siri, Shortcuts and a widget lead straight to the search.

READ
• Newsletters, plain mails and attachments in a tidy view, light and dark.
• E-invoices (XRechnung) appear as a readable PDF.
• From one mail to all mails from the same sender or with the same subject.
• Print mails or share them as a PDF, find words in the text.
• The mails you opened last stay readable without a connection.
• Three columns on the iPad.

OVERVIEW
• Your archive in numbers: mails per month and year, received and sent, top senders and the state of each account.

PRIVATE
• The app only talks to your server. No ads, no analytics, no account with the developer.
• Face ID, Touch ID or the passcode protect your archive.
• Also for servers behind an extra login such as Cloudflare Access.
• As in other mail apps, linked images in mails come from the sender's server.

Without a server, you can try the app with invented sample mails.

MailArchi is free and open source. It is an unofficial client and not part of the Mail-Archiver project.

## Both languages

- **Category:** Productivity
- **Support URL:** https://github.com/RainerZufall00/MailArchi/issues
- **Privacy policy:** https://github.com/RainerZufall00/MailArchi/blob/main/docs/PRIVACY.md
- **App privacy:** "Data Not Collected". The developer receives nothing. The app only contacts the user's own server and,
  for images in mails, the servers these are linked from.
- **Encryption:** only what iOS provides. `ITSAppUsesNonExemptEncryption` is already set to NO.

## Pictures

In `app-store/<language>/`, numbered in the order for the store, half of them light and half dark:

| Files | Device | Size |
| --- | --- | --- |
| `iphone-1` to `iphone-7` | iPhone 6.9", scaled by App Store Connect for the smaller ones | 1320 × 2868 |
| `ipad-1` to `ipad-4` | iPad 13" | 2752 × 2064 |
| `duo-outer-1` to `duo-outer-4` | iPhone Duo, closed | 1398 × 2034 |
| `duo-inner-1` to `duo-inner-4` | iPhone Duo, open | 2853 × 2007 |

The ones for the iPhone Duo put a badge on the product page. From April 2027 on, they are required.

To renew them after a change:

1. Actions → CI → Run workflow, with "all" in the field for the App Store. A Mac walks through the demo in both
   languages and looks, which takes more than an hour. With the name of a device, such as "iPhone Duo", it only does that one.
2. Download the artifact `screenshots` and unpack it.
3. `node tools/store/render.js <folder>` puts the headlines above them. The texts are at the top of that file.

## Notes for the review

> MailArchi is a read-only client for Mail-Archiver, an open source mail archive that people run on their own server.
> No account is needed for the review: on the first screen, tap "Try it with sample mails" ("Mit Beispielmails
> ausprobieren"). All features work there with invented mails, except "Open on the web", which needs a server.
> Search in plain language needs a device with Apple Intelligence: type "invoice from Hellstrom last year" and tap
> "Understand as a sentence".
