# Request to Mail-Archiver

Text for an issue or for [discussion 369](https://github.com/s1t5/mail-archiver/discussions/369). Measured against
commit `852a78f`.

---

**API: five small additions that would help clients**

Hi, and thank you for the API! I'm building a free, open-source iOS client
([MailArchi](https://github.com/RainerZufall00/MailArchi), read-only), and it already works well. Five things can't be
solved in a client. In the order in which they would help:

1. **`contentId` in the attachment list of `GET /emails/{id}`.** HTML mails refer to inline images as `cid:…`, but the
   list doesn't say which attachment that is. A client has to download the whole `.eml`, including every attachment, to
   show a logo. With the `contentId`, it could load just that image.
2. **The sender's display name** in `GET /emails` and `GET /emails/{id}`. Both only return the bare address, so a list
   shows `pm77@mailbox.example` instead of "Petra Mustermann".
3. **`from:` and `to:` also searching the display name.** `from:Mustermann` finds nothing if the name isn't part of the
   address.
4. **The numbers of the dashboard**, for example as `GET /stats/history`: mails per month and top senders. A client can
   count the months with one search each, but every count is an entry in the access log, and top senders can only be
   counted in a sample.
5. **A filter for mails with attachments**, for example `hasAttachments=true` in `GET /emails`. The list says which
   mails have some, but a client can't search for them.

One note on the documentation: `sentDate` is described as UTC, but the API returns the server's local time
(`TimeZone__DisplayTimeZoneId`) without an offset. Adding the offset, or a sentence in `API.md`, would spare others the
surprise.

I'm happy to test. Is any of this something you'd consider?
