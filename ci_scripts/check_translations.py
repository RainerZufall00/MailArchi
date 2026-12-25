#!/usr/bin/env python3
"""Fails if a text of the app or its widget is missing in one of its languages, or if a translation is no longer used.

    python3 ci_scripts/check_translations.py <derived data of a finished build>

The compiler writes down every text it finds in the code. `xcstringstool` merges them into a copy of the
string catalog, the way Xcode does it for the real one.
"""

import json
import shutil
import subprocess
import sys
from pathlib import Path

CATALOG = Path("MailArchi/Localizable.xcstrings")
LANGUAGES = {"de", "en"}
derived = Path(sys.argv[1])
merged = derived / CATALOG.name
shutil.copy(CATALOG, merged)

found = [str(path) for path in derived.rglob("*.stringsdata") if "MailArchi.build" in path.parts]
if not found:
    sys.exit("error: the build left no .stringsdata files")
arguments = [argument for path in found for argument in ("--stringsdata", path)]
subprocess.run(["xcrun", "xcstringstool", "sync", str(merged), *arguments], check=True)

problems = []
for text, entry in json.loads(merged.read_text())["strings"].items():
    if entry.get("extractionState") == "stale":
        problems.append(f"no longer used: {text}")
        continue
    # German needs an entry as well, although it is the key: without one, German devices get the English text.
    for language in LANGUAGES - entry.get("localizations", {}).keys():
        problems.append(f"no text for {language}: {text}")
for problem in problems:
    print(f"::error file={CATALOG}::{problem}")
print(f"{len(problems)} problems")
sys.exit(bool(problems))
