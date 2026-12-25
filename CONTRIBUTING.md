# Contributing

Bug reports and ideas are welcome as [issues](https://github.com/RainerZufall00/MailArchi/issues). Please never
post an API key, a server address or a real mail.

## Structure

| Folder | Content |
| --- | --- |
| `Packages/MailArchiKit` | Everything that doesn't need a screen: API client, search rules, mail parsing, offline store, demo archive |
| `MailArchi` | The app, in SwiftUI. As little logic as possible |
| `MailArchiWidget` | The widget. It shares colours and texts with the app and gets its numbers through a shared part of the keychain |
| `MailArchiUITests` | Walks through the demo and takes a picture of every screen |
| `Config` | Build settings, entitlements and the `Info.plist` of app and widget |
| `tools/fixtures` | Invented mails and a script that records a real server's answers to them |
| `tools/icon` | Draws the app icon |
| `tools/store` | Puts headlines above the pictures for the App Store and the README, see [docs/APP_STORE.md](docs/APP_STORE.md) |

## Tests

The package has no dependency on Apple's frameworks beyond Foundation, so its tests also run on Linux:

    swift test --package-path Packages/MailArchiKit

CI builds the app and walks through it on every push. The pictures are attached to the run as `screenshots`. On a Mac:

    ci_scripts/ui_tests.sh

To check the rules against a real Mail-Archiver, see [tools/fixtures/README.md](tools/fixtures/README.md).

## Rules

- Code, comments and commits are in English. The app's texts are written in German in the code. Both languages have
  an entry in `MailArchi/Localizable.xcstrings`, also German: devices with any other language get English, and so would
  every text without a German entry. CI fails if one is missing.
- The app never writes to the archive.
- Nothing from a mail leaves the app's lock: widget, Siri and shortcuts only lead into the app. Two numbers in the widget are
  the only exception.
- Searches only run when the user asks for them: every request is an entry in the server's access log.
- Times of mails are wall clock times without a time zone. Use `MailDate`, never `Date` with the device's time zone.
- Whatever the user types goes through `SearchText`. The server ignores what it can't parse and would return every mail.
- The repository is public. Test data is invented, always.

## Releasing

Actions → TestFlight → Run workflow. The secrets it needs are listed at the top of
[`.github/workflows/testflight.yml`](.github/workflows/testflight.yml).
