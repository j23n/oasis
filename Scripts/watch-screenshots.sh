#!/bin/bash
# Builds the watch app with its own bundle ID and takes a picture of each screen with made-up data, in
# a simulator of its own that it makes and deletes again.
# Usage: Scripts/watch-screenshots.sh <folder> [screen …]     DEVICE="Apple Watch SE 3 (40mm)" picks another watch.
set -euo pipefail
cd "$(dirname "$0")/.."
out=$1
shift
id=dev.oasis.screenshots
device=${DEVICE:-Apple Watch Series 11 (46mm)}

screens=("$@")
[ $# -gt 0 ] || screens=(
  first-day morning midday evening night after-midnight done verse verse-night verse-long day breathe silence silence-on guided gratitude journal journal-on
  prayer prayer-change prayer-thanks prayer-end prayer-add
  finished finished-night mood offer
)

make project
# Signed for this Mac only: without a signature the simulator has no entitlements.
xcodebuild build -quiet -project Oasis.xcodeproj -scheme OasisWatch -configuration Debug \
  -destination 'generic/platform=watchOS Simulator' -derivedDataPath .build/Screenshots ONLY_ACTIVE_ARCH=YES \
  ARCHS="$(uname -m)" CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= OASIS_BUNDLE_ID=$id
app=.build/Screenshots/Build/Products/Debug-watchsimulator/OasisWatch.app

watch=$(xcrun simctl create "Oasis watch screenshots" "$device")
trap 'xcrun simctl shutdown "$watch" > /dev/null 2>&1; xcrun simctl delete "$watch"' EXIT
xcrun simctl bootstatus "$watch" -b > /dev/null
xcrun simctl install "$watch" "$app"

mkdir -p "$out"
for screen in "${screens[@]}"; do
  xcrun simctl launch --terminate-running-process "$watch" $id.watchkitapp -demo YES -show "$screen" > /dev/null
  sleep 4
  xcrun simctl io "$watch" screenshot "$out/$screen.png" 2> /dev/null
done
echo "The pictures are in $out."
