#!/bin/sh
# The bits both GitHub workflows share. sh tools/ci.sh xcodegen | phone | ready
set -eu
case "$1" in
xcodegen)
  # The pinned release straight from GitHub, checked against its sha256: seconds, where brew took ten minutes on Intel.
  v=2.49.1 sum=85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b
  dir="${RUNNER_TEMP:-/tmp}/xcodegen-$v"
  if [ ! -d "$dir" ]; then
    curl -fsSL --retry 3 -o "$dir.zip" "https://github.com/yonaskolb/XcodeGen/releases/download/$v/xcodegen.zip"
    echo "$sum  $dir.zip" | shasum -a 256 -c -
    mkdir -p "$dir" && unzip -q "$dir.zip" -d "$dir"
  fi
  xcodebuild -version
  "$(find "$dir" -type f -name xcodegen -perm -u+x | head -1)"
  ;;
phone)
  # The same pretend phone every time: an iPhone 17 on the newest iOS this Mac has.
  # Booting starts now and carries on in the background while the app builds.
  id=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
phones = [(r, d["udid"]) for r, l in json.load(sys.stdin)["devices"].items() if "iOS" in r for d in l if d["name"] == "iPhone 17"]
print(max(phones, key=lambda p: [int(n) for n in p[0].rsplit("iOS-", 1)[1].split("-")])[1])')
  echo "PHONE=$id" >> "$GITHUB_ENV"
  xcrun simctl boot "$id" || true
  ;;
ready)
  # Waits for the boot started earlier, then the clean status bar and no keyboard tour.
  xcrun simctl bootstatus "$PHONE" -b
  xcrun simctl status_bar "$PHONE" override --time 9:41 --batteryLevel 100 --cellularBars 4 --wifiBars 3
  xcrun simctl spawn "$PHONE" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
  ;;
*) echo "ci.sh: xcodegen, phone or ready" >&2; exit 2 ;;
esac
