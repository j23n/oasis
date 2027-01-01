#!/bin/bash
# Builds the app as "Oasis Test", with its own bundle ID, and takes a picture of each screen with
# made-up data, in a simulator of its own that it makes and deletes again.
# Usage: Scripts/screenshots.sh <folder> [screen …]     DEVICE="iPhone 17e" picks another iPhone.
set -euo pipefail
cd "$(dirname "$0")/.."
out=$1
shift
id=dev.oasis.screenshots
device=${DEVICE:-iPhone 17}

screens=("$@")
[ $# -gt 0 ] || screens=(
  welcome welcome-2 welcome-3 welcome-4 first-day morning midday evening night after-midnight edit check-in breathe scripture
  silence gratitude journaling journaling-day prayer prayer-end prayer-change prayer-thanks learn guided finished finished-night finished-offer journal journal-day journal-walk
  journal-ask journal-thanks recording recorded entries entries-thanks entry entry-voice people person prayer-add mood mood-words mood-causes bible bible-long books verse search bookmarks memorize settings health
  chapters plan plan-read plan-return plan-last plan-psalm plan-done plan-page plan-mixed plan-choose plan-finished plan-books source
)

make project
# Signed for this Mac only: without a signature the simulator has no entitlements.
xcodebuild build -quiet -project Oasis.xcodeproj -scheme Oasis -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath .build/Screenshots ONLY_ACTIVE_ARCH=YES \
  ARCHS="$(uname -m)" CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= OASIS_BUNDLE_ID=$id
app=.build/Screenshots/Build/Products/Debug-iphonesimulator/Oasis.app

phone=$(xcrun simctl create "Oasis screenshots" "$device")
trap 'xcrun simctl shutdown "$phone" > /dev/null 2>&1; xcrun simctl delete "$phone"' EXIT
xcrun simctl bootstatus "$phone" -b > /dev/null
xcrun simctl status_bar "$phone" override --time 12:40 --batteryLevel 100 --batteryState charged
xcrun simctl install "$phone" "$app"
[ -z "${TEXT_SIZE:-}" ] || xcrun simctl ui "$phone" content_size "$TEXT_SIZE"

mkdir -p "$out"
for screen in "${screens[@]}"; do
  xcrun simctl launch --terminate-running-process "$phone" $id -demo YES -show "$screen" > /dev/null
  case $screen in search) sleep 6 ;; *) sleep 3 ;; esac
  xcrun simctl io "$phone" screenshot "$out/$screen.png" 2> /dev/null
done
echo "The pictures are in $out."
