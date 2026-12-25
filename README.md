<p align="center">
  <img src="MailArchi/Assets.xcassets/Logo.imageset/Logo.png" width="112" alt="MailArchi icon: a stamp under a magnifying glass">
</p>

<h1 align="center">MailArchi</h1>

<p align="center">
  <b>Your own <a href="https://github.com/s1t5/mail-archiver">Mail-Archiver</a> on iPhone and iPad.</b><br>
  Find an old mail while you're out, read it, and leave the archive untouched.<br>
  iOS &amp; iPadOS 27 · English &amp; German · read-only · no tracking
</p>

<p align="center">
  <img src="docs/app-store/header.jpg" alt="MailArchi on an iPhone: Find that old mail">
</p>

> **Unofficial app.** MailArchi is an independent project, not part of Mail-Archiver.
>
> **Status:** being tested in TestFlight, not in the App Store yet.

## What it does

- **Search** by words, sender, dates, folder, account and direction. Every filter is a chip you can change or remove.
- **Search with a whole sentence:** "invoice from Hellstrom last year" becomes sender, keyword and dates. Apple's language
  model does this on the device and never sees a mail. Needs Apple Intelligence.
- **Pin** the searches you need often. They stand above your mailboxes.
- **Read** newsletters, plain mails and attachments in native views. E-invoices (XRechnung) open as a readable PDF. No
  JavaScript runs in mails.
- **From a mail,** go to everything from the same sender or with the same subject, find a word in it, print it or share it
  as a PDF.
- **Overview:** the archive in numbers, by month and year, with top senders and the state of each account.
- **Siri, Shortcuts and a widget** lead straight to the search. The widget only shows numbers, and Siri never gets a mail.
- **Offline:** the last 200 mails you opened stay readable, encrypted on the device.
- **Private:** Face ID protects the app, and the app switcher shows no content. There are no ads and no analytics.

<p align="center">
  <img src="docs/app-store/en/iphone-2-sentence.jpg" width="24%" alt="A sentence in the search field: Invoice from Hellstrom last year">
  <img src="docs/app-store/en/iphone-3-results.jpg" width="24%" alt="Results with a filter for word, sender and year">
  <img src="docs/app-store/en/iphone-4-mail.jpg" width="24%" alt="An invoice with its attachment">
  <img src="docs/app-store/en/iphone-5-overview.jpg" width="24%" alt="Mails per month and other numbers">
</p>

On the iPad, folders, list and mail stand side by side:

<p align="center">
  <img src="docs/app-store/en/ipad-1-columns.jpg" width="49%" alt="Folders, list and mail on an iPad">
  <img src="docs/app-store/en/ipad-2-overview.jpg" width="49%" alt="The overview on an iPad">
</p>

All mails in the pictures are invented.

## Get started

You need a Mail-Archiver with its API switched on and an API key. The key should belong to a user without admin rights:

1. Set `Api__Enabled=true` on the server and restart it.
2. Create a user without admin rights and assign the mailboxes to it. Without mailboxes the app has nothing to show.
3. Sign in as that user and create an API key.
4. Enter the address of the server and the key in the app.

If something like Cloudflare Access stands in front of your server, open "Extra login in front of the server" and enter the
headers it wants, for example those of a service token. That works for everything that accepts a login in a header other
than `Authorization`, which the API key needs. If yours doesn't, exclude the path `/api` from it.

The app only talks to your server. How you reach it from outside, for example with a VPN, is up to you.

No server at hand? "Try it with sample mails" on the first screen opens a demo archive.

## Privacy

The app has no server of its own and sends nothing to its developer. As in other mail apps, linked images in mails come
from the sender's server. The details are in the [privacy policy](docs/PRIVACY.md).

## Feedback and contributing

Something doesn't work, or you miss something? [Open an issue](https://github.com/RainerZufall00/MailArchi/issues), but please
without real mails, addresses or API keys.

To build the app, open `MailArchi.xcodeproj` in Xcode 27.2 or newer and run it in a simulator. For a real device, copy
`Config/Secrets.example.xcconfig` to `Config/Secrets.xcconfig` and enter your team ID. How the code is organised and tested
is explained in [CONTRIBUTING.md](CONTRIBUTING.md). The plan (in German) is in [PLAN.md](PLAN.md).

## License

[MIT](LICENSE). Mail-Archiver is a separate project under the GPL-3.0; no code from it is used here.
