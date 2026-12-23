# Contributing

Bug reports and ideas are welcome as [issues](https://github.com/RainerZufall00/MailArchi/issues). Please never
post an API key, a server address or a real mail.

## Structure

| Folder | Content |
| --- | --- |
| `Packages/MailArchiKit` | Everything that doesn't need a screen: API client, search rules, mail parsing, offline store, demo archive |
| `MailArchi` | The app, in SwiftUI. As little logic as possible |
| `MailArchiUITests` | Walks through the demo and takes a picture of every screen |
| `Config` | Build settings and `Info.plist` |
| `tools/fixtures` | Invented mails and a script that records a real server's answers to them |
| `tools/icon` | Draws the app icon |

## Tests

The package has no dependency on Apple's frameworks beyond Foundation, so its tests also run on Linux:

    swift test --package-path Packages/MailArchiKit

The app is built and walked through on iOS 26 and 27 by CI on every push. The pictures are attached to the run as
`screenshots-ios-…`. On a Mac:

    ci_scripts/ui_tests.sh 27

To check the rules against a real Mail-Archiver, see [tools/fixtures/README.md](tools/fixtures/README.md).

## Rules

- Code, comments and commits are in English. The app's texts are written in German and translated to English in
  `MailArchi/Localizable.xcstrings`. CI fails if a translation is missing.
- The app never writes to the archive.
- Searches only run when the user asks for them: every request is an entry in the server's access log.
- Times of mails are wall clock times without a time zone. Use `MailDate`, never `Date` with the device's time zone.
- Whatever the user types goes through `SearchText`. The server ignores what it can't parse and would return every mail.
- The repository is public. Test data is invented, always.

## Releasing

Actions → TestFlight → Run workflow. The secrets it needs are listed at the top of
[`.github/workflows/testflight.yml`](.github/workflows/testflight.yml).
