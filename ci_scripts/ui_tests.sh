#!/bin/bash
# Builds the app, walks through its demo mode on an iPhone and an iPad simulator, and saves the
# screenshots to build/screenshots.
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

DESTINATIONS=()
for KIND in iPhone iPad; do
  DESTINATIONS+=(-destination "platform=iOS Simulator,id=$(simulator "$KIND")")
done

STATUS=0
xcodebuild test -project MailArchi.xcodeproj -scheme MailArchi -derivedDataPath build/derived \
  -resultBundlePath build/result.xcresult "${DESTINATIONS[@]}" CODE_SIGNING_ALLOWED=NO -quiet || STATUS=$?

if [[ -d build/result.xcresult ]]; then
  xcrun xcresulttool export attachments --path build/result.xcresult --output-path build/screenshots
fi
exit $STATUS
