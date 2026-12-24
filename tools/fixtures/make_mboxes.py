#!/usr/bin/env python3
"""Writes one mbox per folder with invented mails, to be imported into a local Mail-Archiver.

    python3 make_mboxes.py <output directory>

Every name, address and amount is made up. Never put real mails in here: the repository is public.
"""

import base64
import mailbox
import struct
import sys
import zlib
from datetime import datetime, timezone
from email.message import EmailMessage
from pathlib import Path

ME = "Jo Beispiel <jo@example.org>"


def png(red: int, green: int, blue: int, width: int = 120, height: int = 40) -> bytes:
    """A single-coloured PNG, so inline images can be told apart in screenshots."""
    row = b"\0" + bytes((red, green, blue)) * width

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
            + chunk(b"IDAT", zlib.compress(row * height)) + chunk(b"IEND", b""))


PDF = base64.b64decode(
    "JVBERi0xLjQKMSAwIG9iajw8L1R5cGUvQ2F0YWxvZy9QYWdlcyAyIDAgUj4+ZW5kb2JqCjIgMCBvYmo8PC9UeXBlL1Bh"
    "Z2VzL0tpZHNbMyAwIFJdL0NvdW50IDE+PmVuZG9iagozIDAgb2JqPDwvVHlwZS9QYWdlL1BhcmVudCAyIDAgUi9NZWRp"
    "YUJveFswIDAgMjAwIDIwMF0+PmVuZG9iagp0cmFpbGVyPDwvUm9vdCAxIDAgUj4+CiUlRU9G")


def mail(number, sender, recipient, subject, date, text=None, html=None, inline=(), files=()):
    message = EmailMessage()
    message["Message-ID"] = f"<fixture-{number}@example.org>"
    message["From"] = sender
    message["To"] = recipient
    message["Subject"] = subject
    message["Date"] = date
    message.set_content(text or "")
    if html:
        message.add_alternative(html, subtype="html")
        for content_id, name, data in inline:
            message.get_payload()[1].add_related(
                data, maintype="image", subtype="png", cid=f"<{content_id}>", filename=name)
    for name, kind, data in files:
        maintype, subtype = kind.split("/")
        message.add_attachment(data, maintype=maintype, subtype=subtype, filename=name)
    return message


def at(year, month, day, hour=12, minute=0):
    return datetime(year, month, day, hour, minute, tzinfo=timezone.utc)


NEWSLETTER = """<html><head><style>td { font-family: Georgia, serif }</style></head>
<body bgcolor="#f4efe4"><table width="640" align="center" bgcolor="#ffffff"><tr><td>
<img src="http://bilder.gartenpost.example/kopf.png" width="640" height="160" alt="Gartenpost">
<h1>Der Garten im März</h1><p>Jetzt ist Zeit für den <a href="https://gartenpost.example/schnitt">Obstbaumschnitt</a>.</p>
</td></tr></table></body></html>"""

INVOICE = """<p>Guten Tag,</p><p>wir buchen <b>78,40&nbsp;€</b> am 14. September ab.</p>
<p><img src="cid:logo@hellstrom.example" alt="Hellstrom"></p>"""

E_INVOICE = b"""<?xml version="1.0" encoding="UTF-8"?>
<Invoice xmlns="urn:oasis:names:specification:ubl:schema:xsd:Invoice-2"
 xmlns:cac="urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2"
 xmlns:cbc="urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2">
<cbc:CustomizationID>urn:cen.eu:en16931:2017#compliant#urn:xeinkauf.de:kosit:xrechnung_3.0</cbc:CustomizationID>
<cbc:ID>2025-118</cbc:ID><cbc:IssueDate>2025-12-01</cbc:IssueDate><cbc:InvoiceTypeCode>380</cbc:InvoiceTypeCode>
<cbc:DocumentCurrencyCode>EUR</cbc:DocumentCurrencyCode>
<cac:AccountingSupplierParty><cac:Party><cac:PartyLegalEntity><cbc:RegistrationName>Radhaus</cbc:RegistrationName>
</cac:PartyLegalEntity></cac:Party></cac:AccountingSupplierParty>
<cac:AccountingCustomerParty><cac:Party><cac:PartyLegalEntity><cbc:RegistrationName>Jo Beispiel</cbc:RegistrationName>
</cac:PartyLegalEntity></cac:Party></cac:AccountingCustomerParty>
<cac:LegalMonetaryTotal><cbc:TaxExclusiveAmount currencyID="EUR">50.00</cbc:TaxExclusiveAmount>
<cbc:TaxInclusiveAmount currencyID="EUR">59.50</cbc:TaxInclusiveAmount>
<cbc:PayableAmount currencyID="EUR">59.50</cbc:PayableAmount></cac:LegalMonetaryTotal>
<cac:InvoiceLine><cbc:ID>1</cbc:ID><cbc:InvoicedQuantity unitCode="C62">1</cbc:InvoicedQuantity>
<cbc:LineExtensionAmount currencyID="EUR">50.00</cbc:LineExtensionAmount><cac:Item><cbc:Name>Inspektion</cbc:Name></cac:Item>
<cac:Price><cbc:PriceAmount currencyID="EUR">50.00</cbc:PriceAmount></cac:Price></cac:InvoiceLine>
</Invoice>
"""

FOLDERS = {
    "INBOX": [
        mail(1, "Petra Mustermann <pm77@mailbox.example>", ME, "Wochenende am See", at(2025, 7, 11, 16, 20),
             "Hallo Jo,\n\nsollen wir am Samstag an den See?\nTreffpunkt: https://karte.example/steg\n\nViele Grüße\nPetra"),
        mail(2, "Gartenpost <news@gartenpost.example>", ME, "Der Garten im März", at(2025, 3, 3, 7, 0),
             "Der Garten im März", NEWSLETTER),
        mail(3, "Service <service@waschwerk.example>", ME, "AW:Rechnung 2019-118", at(2025, 5, 6, 9, 15),
             "Ihre Rechnung liegt bei."),
        mail(4, "Labor <labor@example.com>", ME, "Bericht R&D", at(2025, 5, 20, 10, 0),
             "Der Bericht der Abteilung R&D zu Foo(Bar) steht unter https://example.org/bericht. Termin 10:30 Uhr."),
        mail(5, "Nachtdienst <nacht@example.com>", ME, "", at(2025, 6, 30, 22, 30), "Kurz nach Mitternacht verschickt."),
    ],
    "Rechnungen": [
        mail(6, "Radhaus <werkstatt@radhaus.example>", ME, "Rechnung Fahrradinspektion", at(2025, 8, 14, 13, 5),
             "Vielen Dank für Ihren Auftrag.", files=[("Prüfprotokoll März.pdf", "application/pdf", PDF)]),
    ],
    "Rechnungen/Strom": [
        mail(7, "Hellstrom <rechnung@hellstrom.example>", ME, "Ihre Rechnung für August", at(2025, 8, 31, 15, 30),
             "Wir buchen 78,40 € am 14. September ab.", INVOICE,
             inline=[("logo@hellstrom.example", "logo.png", png(10, 102, 112))],
             files=[("Rechnung_2025-08.pdf", "application/pdf", PDF)]),
        mail(8, "Hellstrom <rechnung@hellstrom.example>", ME, "Ihre Rechnungen für Juli", at(2025, 7, 31, 15, 30),
             "Wir buchen 81,10 € am 14. August ab."),
    ],
    "Werkstatt": [
        mail(10, "Radhaus <werkstatt@radhaus.example>", ME, "Ihr Fahrrad ist fertig", at(2025, 12, 1, 10, 0),
             "Die Unterlagen liegen bei.", files=[("xrechnung.xml", "application/xml", E_INVOICE),
                                                    ("notizen.xml", "application/xml", b"<notizen/>")]),
    ],
    "Gesendet": [
        mail(9, ME, "Petra Mustermann <pm77@mailbox.example>", "Re: Wochenende am See", at(2025, 7, 11, 18, 0),
             "Gern! Ich bringe Kuchen mit.\n\nJo"),
    ],
}

if __name__ == "__main__":
    target = Path(sys.argv[1])
    target.mkdir(parents=True, exist_ok=True)
    for folder, mails in FOLDERS.items():
        path = target / f"{folder.replace('/', '__')}.mbox"
        path.unlink(missing_ok=True)
        box = mailbox.mbox(path)
        for message in mails:
            box.add(message)
        box.close()
        print(f"{path}: {len(mails)}")
