#!/bin/zsh
set -eu
cd "$(dirname "$0")"

# Sign a clean bundle before copying it into a potentially synced checkout.
# iCloud Drive can add Finder metadata that prevents signing in place.
tmp=${TMPDIR:-/tmp}
stage=$(mktemp -d "$tmp/streamgrid.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
bundle="$stage/StreamGrid.app"
app="$bundle/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
cp -X Info.plist "$app/"
cp -X streams.json StreamGrid.icns "$app/Resources/"
swiftc -module-cache-path "$tmp/streamgrid-modules" -O \
  -target arm64-apple-macos14.0 main.swift Pace.swift -o "$app/MacOS/StreamGrid"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
ditto --norsrc "$bundle" StreamGrid.app
codesign --verify StreamGrid.app
