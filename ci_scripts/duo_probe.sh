#!/bin/bash
# Temporary: finds out how to unfold the iPhone Duo without a hand.
set -x
xcrun simctl runtime list
xcrun simctl runtime match list
xcrun simctl list devicetypes | grep -i duo
xcodebuild -help 2>&1 | grep -i -A8 "downloadPlatform\|architectureVariant\|importPlatform"
xcrun simctl help 2>&1 | head -80
xcrun simctl help io 2>&1 | head -40
xcrun simctl help ui 2>&1 | head -40
strings -a "$(xcrun -f simctl)" | grep -iE "hinge|fold|posture" | head -40
grep -rl -iE "hinge" "$DEVELOPER_DIR/Platforms/iPhoneSimulator.platform/Developer/Library/Frameworks" 2>/dev/null | head -20
find "$DEVELOPER_DIR" -iname "*hinge*" 2>/dev/null | head -20
find "$DEVELOPER_DIR/Platforms/iPhoneSimulator.platform" -iname "*hinge*.h" -exec cat {} + 2>/dev/null
df -h /
time (xcodebuild -downloadPlatform iOS 2>&1 | tr "\r" "\n" | awk "NR % 200 == 1 || /rror|nstall|Download complete/" | tail -40)
xcrun simctl runtime list
xcrun simctl list devices available | grep -B12 -i duo
df -h /
ID=$(xcrun simctl list devices available | grep -i "iPhone Duo" | tail -1 | grep -oE "[0-9A-F-]{36}")
xcrun simctl bootstatus "$ID" -b | tail -2
xcrun simctl io "$ID" enumerate | head -80
mkdir -p probe
for DISPLAY_NAME in internal external; do xcrun simctl io "$ID" screenshot --display=$DISPLAY_NAME "probe/probe-$DISPLAY_NAME.png"; done
xcrun simctl shutdown "$ID"
