#!/usr/bin/env python3
"""Saves the answers of a local Mail-Archiver holding the invented mails as test fixtures.

    MAILARCHI_KEY=ma_... python3 record.py http://127.0.0.1:5000
"""

import json
import os
import sys
import urllib.request
from pathlib import Path

FIXTURES = Path(__file__).resolve().parents[2] / "Packages/MailArchiKit/Tests/MailArchiKitTests/Fixtures"
SERVER, KEY = sys.argv[1].rstrip("/"), os.environ["MAILARCHI_KEY"]


def get(path):
    request = urllib.request.Request(f"{SERVER}/api/v1{path}", headers={"Authorization": f"Bearer {KEY}"})
    with urllib.request.urlopen(request) as answer:
        return answer.read()


def save(name, data):
    if name.endswith(".json"):
        data = (json.dumps(json.loads(data), ensure_ascii=False, indent=2) + "\n").encode()
    (FIXTURES / name).write_bytes(data)
    print(name, len(data))


FIXTURES.mkdir(parents=True, exist_ok=True)
save("accounts.json", get("/accounts"))
save("folders.json", get("/accounts/1/folders"))
save("stats.json", get("/stats"))
save("search.json", get("/emails?pageSize=50"))
mails = {mail["subject"]: mail["id"] for mail in json.loads(get("/emails?pageSize=50"))["items"]}
save("mail-html.json", get(f"/emails/{mails['Ihre Rechnung für August']}"))
save("mail-html.eml", get(f"/emails/{mails['Ihre Rechnung für August']}/eml"))
save("mail-text.json", get(f"/emails/{mails['Bericht R&D']}"))
