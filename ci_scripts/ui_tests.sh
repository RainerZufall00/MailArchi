#!/bin/bash
# Builds the app, walks through its demo on an iPhone and an iPad simulator, and saves the pictures to
# build/screenshots. Also checks that every text of the app has a translation.
set -euo pipefail

cd "$(dirname "$0")/.."
rm -rf build
mkdir -p build/screenshots

# $1: name of a device. Prints the ID of its simulator with the newest iOS. Not every runtime has every device.
simulator() {
  xcrun simctl list devices available --json | python3 -c '
import json, re, sys
devices = json.load(sys.stdin)["devices"]
runtimes = sorted((r for r in devices if "iOS-" in r), key=lambda r: [int(n) for n in re.findall(r"\d+", r)], reverse=True)
print(next(d["udid"] for r in runtimes for d in devices[r] if d["name"] == sys.argv[1]))' "$1"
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
for DEVICE in "iPhone 18 Pro" "iPad Pro 11-inch (M5)"; do
  DESTINATIONS+=(-destination "platform=iOS Simulator,id=$(simulator "$DEVICE")")
done
STATUS=0
# One device after the other: two simulators at once are too much for the runner, and tests time out.
"${XCODEBUILD[@]}" test-without-building -resultBundlePath build/result.xcresult \
  -disable-concurrent-destination-testing "${DESTINATIONS[@]}" || STATUS=$?

if [[ -d build/result.xcresult ]]; then
  xcrun xcresulttool export attachments --path build/result.xcresult --output-path build/attachments
  # The files have random names. The manifest knows the real ones, each followed by "_<number>_<ID>.png".
  python3 - <<'PYTHON'
import json, re, shutil, subprocess
summary = subprocess.run(["xcrun", "xcresulttool", "get", "test-results", "summary", "--path", "build/result.xcresult"],
                         capture_output=True, text=True, check=True).stdout
for failure in json.loads(summary).get("testFailures", []):
    print("::error::" + " ".join(f"{failure.get('testName')}: {failure.get('failureText')}".split()))
for test in json.load(open("build/attachments/manifest.json")):
    for file in test["attachments"]:
        name = re.sub(r"_\d+_[0-9A-F-]{36}(?=\.)", "", file["suggestedHumanReadableName"])
        shutil.copy(f"build/attachments/{file['exportedFileName']}", f"build/screenshots/{name}")
        # Pictures always come in portrait, but the iPad lies on its side.
        if name.startswith("ipad"):
            subprocess.run(["sips", "--rotate", "270", f"build/screenshots/{name}"], stdout=subprocess.DEVNULL, check=True)
PYTHON
fi
exit $STATUS
