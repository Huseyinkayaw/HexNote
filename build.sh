#!/bin/zsh
# HexNote.app derler. Kullanım: ./build.sh  (sonra HexNote.app'i /Applications'a sürükleyebilirsin)
set -e
cd "$(dirname "$0")"
APP=HexNote.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
swiftc -O -o "$APP/Contents/MacOS/HexNote" Core.swift main.swift -framework AppKit
cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>HexNote</string>
  <key>CFBundleDisplayName</key><string>HexNote</string>
  <key>CFBundleIdentifier</key><string>local.hexnote</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleExecutable</key><string>HexNote</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.1</string>
  <key>CFBundleVersion</key><string>2</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSUIElement</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
EOF
# Kalıcı yerel imza: bu Mac'te "Hex Dev" anahtar zinciri varsa onunla imzala (izinler her derlemede sıfırlanmaz).
# Yoksa (ör. GitHub'dan indiren biri) ad-hoc imzayla devam eder.
HEXKC="$HOME/Library/Application Support/HexSigning/hex-signing.keychain-db"
if [[ -f "$HEXKC" ]]; then
  security unlock-keychain -p "$(cat "$(dirname "$HEXKC")/keychain-password")" "$HEXKC"
  SIGN=(--keychain "$HEXKC" --sign "Hex Dev")
else
  SIGN=(--sign -)
fi
codesign --force "${SIGN[@]}" "$APP" >/dev/null 2>&1 || true
echo "Hazır: $(pwd)/$APP"

# Uygulamalar klasörüne kur ve başlat (--no-install verilirse yalnızca derler).
if [[ "${1:-}" != "--no-install" ]]; then
  pkill -x HexNote 2>/dev/null || true
  sleep 0.5
  rm -rf "/Applications/HexNote.app"
  cp -R "$APP" "/Applications/HexNote.app"
  open "/Applications/HexNote.app"
  echo "Kuruldu: /Applications/HexNote.app"
fi
