# MailArchi

An unofficial iPhone and iPad client for [Mail-Archiver](https://github.com/s1t5/mail-archiver), the
self-hosted mail archive. Find an old mail while you're out, read it, and leave the archive untouched: the
app only reads.

**Status:** in development, not in the App Store yet. The plan (in German) is in [PLAN.md](PLAN.md).

## What it does

- **Search** by words, sender, dates, folder, account and direction. Every filter is a chip you can change or remove.
- **Search in plain language:** "invoice from the power company last summer" becomes sender, keyword and dates.
  Apple's language model does this on the device and never sees a mail. Needs Apple Intelligence.
- **Read** newsletters, plain mails and attachments in native views. No JavaScript runs in mails.
- **Offline:** the last 200 mails you opened stay readable, encrypted on the device.
- **Overview:** the archive in numbers, by month and year, with top senders and the state of each account.
- **Face ID** protects the app, and the app switcher shows no content.

German and English, iOS and iPadOS 27 or newer.

## What you need

A Mail-Archiver with its API switched on and an API key. The key should belong to a user without admin rights:

1. Set `Api__Enabled=true` on the server and restart it.
2. Create a user without admin rights and assign the mailboxes to it. Without mailboxes the app has nothing to show.
3. Sign in as that user and create an API key.

The app has no server of its own and sends nothing to its developer. See [docs/PRIVACY.md](docs/PRIVACY.md).

No server at hand? "Try it with sample mails" on the first screen opens a demo archive.

## Building

Open `MailArchi.xcodeproj` in Xcode 27.2 or newer and run it in a simulator. For a real device, copy
`Config/Secrets.example.xcconfig` to `Config/Secrets.xcconfig` and enter your team ID.

How the code is organised and tested is explained in [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). Mail-Archiver is a separate project under the GPL-3.0; no code from it is used here.
