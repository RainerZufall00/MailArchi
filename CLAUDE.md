# MailArchi

iOS client for Mail-Archiver, read-only. The plan and all decisions are in PLAN.md (German). Structure, tests and
rules are in CONTRIBUTING.md; follow them.

- There is no Mac: the app is only compiled by CI. Put logic into `Packages/MailArchiKit`, where `swift test` runs on
  Linux, and keep views thin.
- Look at the screenshots of the CI run after changing a view, on iPhone and iPad.
- Never copy code from Mail-Archiver: it is GPL-3.0, this app is MIT.
- API keys and real mails never go into the repository, a commit message or an issue.
