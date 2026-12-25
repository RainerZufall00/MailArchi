# Requests to Mail-Archiver

What the API of Mail-Archiver would need for things the app can't solve on its own. Mail-Archiver collects feature
requests in [Discussions, category Ideas](https://github.com/s1t5/mail-archiver/discussions/categories/ideas). Five of
ours fit to requests that already exist, as of 25 December 2026. The first three are posted.

## 1. Comment on [#614: display names in the API](https://github.com/s1t5/mail-archiver/discussions/614)

> +1 from me. I'm building a free, open-source, read-only iOS client on top of the API
> ([MailArchi](https://github.com/RainerZufall00/MailArchi)), and this would help it the most. Right now, the list shows
> `pm77@mailbox.example` instead of "Petra Mustermann".
>
> One addition: it would be great if `from:` and `to:` also searched the display name. Today, `from:Mustermann` finds
> nothing if the name isn't part of the address, but a name is what people remember about an old mail.
>
> I'm happy to test.

## 2. Comment on [#615: Content-IDs of attachments](https://github.com/s1t5/mail-archiver/discussions/615)

> +1, my iOS client ([MailArchi](https://github.com/RainerZufall00/MailArchi)) has the same problem. To show a logo
> inside an HTML mail, it has to download the whole `.eml`, including every attachment, and each of these downloads is
> an entry in the access log. With a `contentId`, it could load just that image.
>
> I'm happy to test.

## 3. Comment on [#331: search "Has Attachment"](https://github.com/s1t5/mail-archiver/discussions/331)

> This would also be useful in the API, for example as `hasAttachments=true` in `GET /emails`. The results already say
> which mails have attachments, but a client can't search for them.

## 4. [New discussion](https://github.com/s1t5/mail-archiver/discussions/new?category=ideas): dashboard statistics

**Title:** `[Feature]: Dashboard statistics in the API`

**Is your feature request related to a problem?**

> I'm building a free, open-source, read-only iOS client ([MailArchi](https://github.com/RainerZufall00/MailArchi)) and
> would like to show the numbers of the dashboard there. `GET /stats` only has the totals. A client can count the mails
> per month with one search each, but that takes dozens of requests, and every one of them is an entry in the access log.
> The top senders can only be counted in a sample of the newest mails.

**Describe the solution you'd like**

> An endpoint such as `GET /api/v1/stats/history` that returns what the dashboard shows, limited to the accounts the key
> has access to: mails per month, incoming and outgoing, the top senders, and the storage used per account.

**Additional context**

> Thank you for the API, it already works well! I'm happy to test.
>
> One note on the documentation while I'm here: `API.md` says that all timestamps are UTC, but `sentDate` comes in the
> server's local time (`TimeZone__DisplayTimeZoneId`) without an offset. Adding the offset, or a sentence in `API.md`,
> would spare others the surprise.

## 5. Comment on [#343: thread display](https://github.com/s1t5/mail-archiver/discussions/343)

> This would help API clients, too. `GET /emails/{id}` already returns the `messageId`. With `inReplyTo` and
> `references` next to it, and a way to search for them, a client could show the whole conversation around a mail.
> Today, it can only search for the same subject.

## 6. New discussion, less important: a preview of the text

**Title:** `[Feature]: Text preview in the API's mail list`

**Is your feature request related to a problem?**

> `GET /emails` returns subject and addresses, but nothing of the text. To show a line of preview below the subject, as
> mail apps do, a client would have to load every single mail with `GET /emails/{id}`.

**Describe the solution you'd like**

> A field `preview` with roughly the first 200 characters of the plain text in the results of `GET /emails`. It could be
> optional (`includePreview=true`), so that nothing changes for existing clients.

## For later versions

Not needed for version 1.0, and not posted yet.

**Comment on [#392: simple attachment search](https://github.com/s1t5/mail-archiver/discussions/392)**

> This would be useful in the API as well, for example as `attachmentName=invoice*.pdf` in `GET /emails`. An app could
> then offer a list of all PDFs.

**New discussion: QR code for a new API key**

**Title:** `[Feature]: QR code for a new API key`

**Is your feature request related to a problem?**

> The key is shown once and is far too long to type on a phone. People have to send it to themselves somehow, and that
> is exactly what they shouldn't do with a key.

**Describe the solution you'd like**

> A QR code next to the new key, containing the server's address and the key, for example as JSON:
> `{"url": "https://archive.example.org", "key": "ma_…"}`. Mail-Archiver already draws QR codes for two-factor
> authentication. Any client could scan it.
