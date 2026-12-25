#!/bin/bash
# Builds the app, walks through its demo on an iPhone and an iPad simulator, and saves the pictures to
# build/screenshots. Also checks that every text of the app has a translation.
#
#     ci_scripts/ui_tests.sh              runs all tests, except those of the widget and the shortcut (SystemTests)
#     ci_scripts/ui_tests.sh store all    only takes the pictures for tools/store, in German and English. Needs
#                                         Xcode 27.3. With the name of a device instead of "all": only on that one.
#     ci_scripts/ui_tests.sh only WalkthroughTests/testTour
#                                         runs a single test
set -euo pipefail

cd "$(dirname "$0")/.."
rm -rf build
mkdir -p build/screenshots

if [ "${1:-}" = store ]; then
  DEVICES=("iPhone 18 Pro Max" "iPad Pro 13-inch (M5)" "iPhone Duo") LANGUAGES=(de_DE en_GB)
  TESTS=(-only-testing:MailArchiUITests/StoreTests)
  [ "${2:-all}" = all ] || DEVICES=("$2")
else
  # The large iPhone, because it has columns when it lies on its side.
  DEVICES=("iPhone 18 Pro Max" "iPad Pro 11-inch (M5)") LANGUAGES=("")
  TESTS=(-skip-testing:MailArchiUITests/StoreTests -skip-testing:MailArchiUITests/SystemTests)
  [ "${1:-}" != only ] || TESTS=(-only-testing:"MailArchiUITests/$2")
  [[ "${2:-}" != *Stress* ]] || DEVICES=("iPhone 18 Pro Max")
fi

# $1: name of a device. Prints the ID of its simulator with the newest iOS. Not every runtime has every device.
simulator() {
  xcrun simctl list devices available --json | python3 -c '
import json, re, sys
devices = json.load(sys.stdin)["devices"]
runtimes = sorted((r for r in devices if "iOS-" in r), key=lambda r: [int(n) for n in re.findall(r"\d+", r)], reverse=True)
print(next(d["udid"] for r in runtimes for d in devices[r] if d["name"] == sys.argv[1]))' "$1"
}

# $1: result of the tests. Saves its pictures and lists its failures.
# The files have random names. The manifest knows the real ones, each followed by "_<number>_<ID>.png".
collect() {
  python3 - "$1" <<'PYTHON'
import json, re, shutil, subprocess, sys

def xcresulttool(*arguments):
    return subprocess.run(["xcrun", "xcresulttool", *arguments], stdout=subprocess.PIPE, text=True, check=True).stdout

result = sys.argv[1]
for failure in json.loads(xcresulttool("get", "test-results", "summary", "--path", result)).get("testFailures", []):
    print("::error::" + " ".join(f"{failure.get('testName')}: {failure.get('failureText')}".split()))
folder = result.replace("results", "attachments")
xcresulttool("export", "attachments", "--path", result, "--output-path", folder)
for test in json.load(open(f"{folder}/manifest.json")):
    for file in test["attachments"]:
        # Failed tests also attach descriptions. Their names contain characters that can't be uploaded.
        if not file["exportedFileName"].endswith(".png"):
            continue
        name = re.sub(r"_\d+_[0-9A-F-]{36}(?=\.)", "", file["suggestedHumanReadableName"])
        shutil.copy(f"{folder}/{file['exportedFileName']}", f"build/screenshots/{name}")
        # Pictures always come in portrait. The iPad lies on its side, except where the name says otherwise.
        if name.startswith("duo-inner"):
            turn = "90"
        elif (name.startswith("ipad") and "hochkant" not in name) or "quer" in name:
            turn = "270"
        else:
            continue
        subprocess.run(["sips", "--rotate", turn, f"build/screenshots/{name}"], stdout=subprocess.DEVNULL, check=True)
PYTHON
}

XCODEBUILD=(xcodebuild -project MailArchi.xcodeproj -scheme MailArchi -derivedDataPath build/derived
            # Signed without an account. Unsigned, the widget would have no access to the numbers from the app.
            CODE_SIGN_IDENTITY=- ARCHS=arm64
            # Shows all errors at once. Without a Mac at hand, every round trip to CI counts.
            -IDEBuildingContinueBuildingAfterErrors=YES)

# The Mac would spend its time on indexing everything the build and the simulators write.
[ -z "${CI:-}" ] || sudo mdutil -a -i off || true

echo "==> Build"
"${XCODEBUILD[@]}" -quiet build-for-testing -destination 'generic/platform=iOS Simulator' 2>&1 | tee build/build.log

echo "==> Translations"
python3 ci_scripts/check_translations.py build/derived

if [[ "${DEVICES[*]}" == *Duo* ]]; then
  # The runner comes with iOS 27.2, whose simulator can't be unfolded by a test.
  echo "==> Download the simulator of this Xcode"
  xcodebuild -downloadPlatform iOS | tail -1
  # Its devices only appear a while after the download. Until then, the search below would find an older iPhone Duo.
  NEWEST=$(xcrun --sdk iphonesimulator --show-sdk-version)
  duo() { xcrun simctl list devices available | awk -v ios="-- iOS $NEWEST" '/^--/ { new = index($0, ios) } new && /iPhone Duo/'; }
  for _ in {1..60}; do [ -z "$(duo)" ] || break; sleep 5; done
  [ -n "$(duo)" ] || { echo "::error::There is no iPhone Duo with iOS $NEWEST"; exit 1; }
fi

# Only shows how each test ended and how long it took. The rest would be thousands of lines.
run_tests() {
  "${TEST[@]}" 2>&1 | tee build/test.log | { grep --line-buffered -iE "^test case .*(passed|failed|skipped)|error:|STRESS [0-9]" || true; }
}

# DEBUG: records what the app does while it doesn't answer.
# Without an output of its own, or the step would never end if it outlives this script.
rm -f /tmp/mailarchi.log /tmp/mailarchi-hang
( SAMPLES=0
  for ((TICK = 0; TICK < 9000; TICK++)); do
    sleep 0.5
    [ $((TICK % 60)) != 0 ] || {
      date; uptime; echo "crash reports: $(ls ~/Library/Logs/DiagnosticReports | sed 's/-20[0-9-]*.*//' | sort | uniq -c | sort -rn | head -6 | tr '\n' ' ')"
      echo "-- time per program"; ps -Ao pcpu=,comm= | awk '{ c = $1; $1 = ""; sub(/.*\//, ""); s[$0] += c; n[$0]++ } END { for (x in s) if (s[x] > 2) printf "%6.1f %4d %s\n", s[x], n[x], x }' | sort -rn | head -14
      echo "-- newest"; ps -Ao pid=,comm= | sort -rn | awk '{ $1 = ""; sub(/.*\//, ""); print }' | head -60 | sort | uniq -c | sort -rn | head -10
    } >> build/screenshots/load.log 2>&1 || true
    [ -s /tmp/mailarchi-hang ] && [ $SAMPLES -lt 25 ] || continue
    P=$(cat /tmp/mailarchi-hang); rm -f /tmp/mailarchi-hang
    SAMPLES=$((SAMPLES + 1))
    sample "$P" 1 -file "build/screenshots/hang-$(date +%H%M%S).txt" || true
    cp /tmp/mailarchi.log build/screenshots/ || true
  done ) >/dev/null 2>&1 </dev/null &
WATCH=$!
trap 'kill $WATCH || true; cp /tmp/mailarchi.log build/test.log build/screenshots/ || true' EXIT

echo "==> Test"
STATUS=0
# One device after the other: two running simulators are too much for the runner, and tests time out.
for DEVICE in "${DEVICES[@]}"; do
  ID=$(simulator "$DEVICE")
  for LANGUAGE in "${LANGUAGES[@]}"; do
    # The first start takes minutes. If the tests had to wait for it, the first one would fail.
    xcrun simctl bootstatus "$ID" -b >/dev/null
    if [ -n "$LANGUAGE" ]; then
      # The keyboard and the date in the status bar of the iPad speak the language of the system. It needs a restart.
      xcrun simctl spawn "$ID" defaults write -g AppleLanguages -array "${LANGUAGE%_*}"
      xcrun simctl spawn "$ID" defaults write -g AppleLocale -string "$LANGUAGE"
      xcrun simctl shutdown "$ID"
      xcrun simctl bootstatus "$ID" -b >/dev/null
      xcrun simctl status_bar "$ID" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
        --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100
    fi
    RESULT=$ID$LANGUAGE.xcresult
    TEST=("${XCODEBUILD[@]}" test-without-building "${TESTS[@]}" -resultBundlePath "build/results/$RESULT"
          -destination "platform=iOS Simulator,id=$ID")
    if ! run_tests; then
      # On a slow Mac, the runner of the tests sometimes gives up while it still loads. No test has started then.
      if grep -q "while preparing to run tests" build/test.log; then
        echo "==> The tests didn't start, try again"
        mkdir -p build/not-started
        mv "build/results/$RESULT" build/not-started/
        run_tests || STATUS=1
      else
        STATUS=1
      fi
    fi
    xcrun simctl shutdown "$ID" || true
    # Not at the end of the script, so that a run that is cut off keeps the pictures of the first device.
    collect "build/results/$RESULT"
    # The steps of every test, with their times.
    mv build/test.log "build/test $DEVICE$LANGUAGE.log"
    cp build/test*.log build/screenshots/
  done
done

# A crash looks like any other failed test. Its report tells them apart.
for REPORT in ~/Library/Logs/DiagnosticReports/MailArchi*.ips; do
  [ -e "$REPORT" ] || continue
  echo "::error::The app crashed, see $(basename "$REPORT")"
  cp "$REPORT" build/screenshots/
done

exit $STATUS
