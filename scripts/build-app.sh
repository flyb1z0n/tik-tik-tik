#!/usr/bin/env bash
# Builds build/tik-tik-tik.app. Works with just the Xcode Command Line Tools.
#   scripts/build-app.sh            build the app
#   scripts/build-app.sh --assets   also regenerate the icon and the alarm sound first (needs Chrome + node)
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "${1:-}" == "--assets" || ! -f Resources/AppIcon.icns ]]; then
  tmp=$(mktemp -d)
  swift scripts/make-icon.swift "$tmp/icon.png"
  mkdir -p "$tmp/AppIcon.iconset"
  for s in 16 32 128 256 512; do
    sips -z $s $s "$tmp/icon.png" --out "$tmp/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
    sips -z $((s * 2)) $((s * 2)) "$tmp/icon.png" --out "$tmp/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$tmp/AppIcon.iconset" -o Resources/AppIcon.icns
  rm -rf "$tmp"
fi
if [[ "${1:-}" == "--assets" || ! -f Resources/soft-landing.wav ]]; then
  node scripts/render-sound.mjs fm-bells Resources/soft-landing.wav
fi

swift build -c release

APP=build/tik-tik-tik.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/TikTikTik" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns Resources/soft-landing.wav "$APP/Contents/Resources/"
codesign --force --sign - "$APP"
echo "built $APP"
