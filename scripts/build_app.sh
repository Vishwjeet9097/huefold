#!/bin/bash
# Builds dist/Huefold.app. Set UNIVERSAL=1 (needs full Xcode) for Apple silicon + Intel.
set -euo pipefail
cd "$(dirname "$0")/.."

flags=(-c release)
if [ "${UNIVERSAL:-0}" = "1" ]; then flags+=(--arch arm64 --arch x86_64); fi

swift build "${flags[@]}"
bin="$(swift build "${flags[@]}" --show-bin-path)"

app=dist/Huefold.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/Huefold" "$app/Contents/MacOS/Huefold"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/lucide.json Resources/LUCIDE-LICENSE.txt "$app/Contents/Resources/"

iconset="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
    sips -z $size $size Resources/AppIcon.png --out "$iconset/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z $double $double Resources/AppIcon.png --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/AppIcon.icns"

# Ad-hoc signature: fine for your own Mac, not for public distribution.
codesign --force --sign - "$app"
echo "Built $app"
