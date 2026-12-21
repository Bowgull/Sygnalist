#!/bin/sh
# Writes the Mac's address into your own copy of the app, before Sideloadly signs it.
# tools/add-address.sh Sygnalist.ipa   ->   Sygnalist-mine.ipa next to it. That copy never goes on GitHub.
set -eu
[ -f "${1:-}" ] || { echo "Which file? tools/add-address.sh Sygnalist.ipa"; exit 1; }
ipa=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
printf "The Mac's Tailscale address: "; read -r address
case "$address" in "" | *[!A-Za-z0-9.:/_-]*) echo "That isn't an address."; exit 1 ;; esac
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
unzip -q "$ipa" -d "$work"
# The app and the widget each keep their own copy.
for plist in "$work"/Payload/*.app/Info.plist "$work"/Payload/*.app/PlugIns/*.appex/Info.plist; do
  /usr/libexec/PlistBuddy -c "Set :MacAddress $address" "$plist"
done
out="${ipa%.ipa}-mine.ipa"; rm -f "$out"
(cd "$work" && zip -qr "$out" Payload)
echo "Done: $out"
