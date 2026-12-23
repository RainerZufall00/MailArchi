#!/bin/bash
# Builds the app, walks through its demo on an iPhone and an iPad simulator, and saves the pictures to
# build/screenshots. Also checks that every text of the app has a translation.
#
#   ci_scripts/ui_tests.sh 27      with the newest iOS 27 simulators
set -euo pipefail

cd "$(dirname "$0")/.."
IOS="$1"
rm -rf build
mkdir -p build/screenshots

# $1: "iPhone" or "iPad". Prints the ID of the first matching simulator with the wanted iOS version.
simulator() {
  xcrun simctl list devices available --json | python3 -c '
import json, sys
kind, version = sys.argv[1:]
devices = json.load(sys.stdin)["devices"]
runtimes = [r for r in devices if r.split(".")[-1].startswith(f"iOS-{version}-")]
newest = max(runtimes, key=lambda r: [int(n) for n in r.split("iOS-")[1].split("-")])
print(next(d["udid"] for d in devices[newest] if d["name"].startswith(kind)))' "$1" "$IOS"
}

XCODEBUILD=(xcodebuild -project MailArchi.xcodeproj -scheme MailArchi -derivedDataPath build/derived
            CODE_SIGNING_ALLOWED=NO ARCHS=arm64 -quiet
            # Shows all errors at once. Without a Mac at hand, every round trip to CI counts.
            -IDEBuildingContinueBuildingAfterErrors=YES)

echo "==> Build"
"${XCODEBUILD[@]}" build-for-testing -destination 'generic/platform=iOS Simulator' 2>&1 | tee build/build.log

echo "==> Translations"
python3 ci_scripts/check_translations.py build/derived

echo "==> Test"
DESTINATIONS=()
for KIND in iPhone iPad; do
  DESTINATIONS+=(-destination "platform=iOS Simulator,id=$(simulator "$KIND")")
done
STATUS=0
"${XCODEBUILD[@]}" test-without-building -resultBundlePath build/result.xcresult "${DESTINATIONS[@]}" || STATUS=$?

if [[ -d build/result.xcresult ]]; then
  xcrun xcresulttool export attachments --path build/result.xcresult --output-path build/attachments
  # The files have random names. The manifest knows the real ones, each followed by "_<number>_<ID>.png".
  python3 - <<'PYTHON'
import json, re, shutil
for test in json.load(open("build/attachments/manifest.json")):
    for file in test["attachments"]:
        name = re.sub(r"_\d+_[0-9A-F-]{36}(?=\.)", "", file["suggestedHumanReadableName"])
        shutil.copy(f"build/attachments/{file['exportedFileName']}", f"build/screenshots/{name}")
PYTHON
fi
exit $STATUS
