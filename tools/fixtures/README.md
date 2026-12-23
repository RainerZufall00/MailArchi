# Fixtures

The tests use answers of a real Mail-Archiver to invented mails. The guide of its API isn't exact enough for that, for
example about time zones. Record them again when a new server version changes an answer:

1. Start an empty Mail-Archiver with `Api__Enabled=true` and `TimeZone__DisplayTimeZoneId=Europe/Berlin`.
2. Write the mails: `python3 make_mboxes.py /tmp/mails`. The names of the files are the folders, with `__` for `/`.
3. Import each file with `--import-mbox` into one account.
4. Create an API key for a user who may see the account.
5. Record the answers: `MAILARCHI_KEY=ma_… python3 record.py http://127.0.0.1:5000`
6. Let the tests search on the same server:

       MAILARCHI_TEST_SERVER=http://127.0.0.1:5000 MAILARCHI_TEST_KEY=ma_… \
         swift test --package-path Packages/MailArchiKit
