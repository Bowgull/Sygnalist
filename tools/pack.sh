#!/bin/sh
# Checks the real build, then packs it as an unsigned .ipa. Runs on the build machine.
set -eu
app=build/Build/Products/Release-iphoneos/Sygnalist.app
widget=$app/PlugIns/SygnalistWidget.appex
find "$app" -type f | sort
# None of the made-up data.
for f in Fixtures/*.json Fixtures/*.png Fixtures/logos/*.png; do
  if find "$app" -name "$(basename "$f")" | grep .; then echo "made-up data in the real app"; exit 1; fi
done
# No address, in the app or the widget, and the two belong together.
for b in "$app/Sygnalist" "$widget/SygnalistWidget"; do
  test -z "$(/usr/libexec/PlistBuddy -c 'Print :MacAddress' "$(dirname "$b")/Info.plist")"
  lipo -archs "$b" | grep -qx arm64
  if strings -a "$b" | grep -iE 'ts\.net|mac\.example|Users/[a-z]+/projects'; then echo "an address in the app"; exit 1; fi
done
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$widget/Info.plist")" = "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist").widget"
test "$(/usr/libexec/PlistBuddy -c 'Print :NSExtension:NSExtensionPointIdentifier' "$widget/Info.plist")" = com.apple.widgetkit-extension
# The Home Screen icon made it in.
/usr/libexec/PlistBuddy -c 'Print :CFBundleIcons' "$app/Info.plist"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName' "$app/Info.plist")" = AppIcon
test -f "$app/Assets.car"; ls "$app"/AppIcon*.png || true
mkdir -p Payload && cp -R "$app" Payload/ && zip -qr Sygnalist.ipa Payload && ls -la Sygnalist.ipa
