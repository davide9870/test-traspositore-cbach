#!/bin/sh
# Compila "Traspositore cbach.app" in dist/. Serve swiftc (strumenti da riga di comando di Apple).
set -e
cd "$(dirname "$0")/.."
APP="dist/Traspositore cbach.app"
rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
for a in arm64 x86_64; do
  swiftc -O -target "$a-apple-macos13.0" mac/main.swift -o "dist/bin-$a"
done
lipo -create dist/bin-arm64 dist/bin-x86_64 -output "$APP/Contents/MacOS/Traspositore"
rm dist/bin-arm64 dist/bin-x86_64
cp mac/Info.plist "$APP/Contents/Info.plist"
cp -R web "$APP/Contents/Resources/web"
cp LICENZE.md "$APP/Contents/Resources/"
[ -f licenza-bach.txt ] && cp licenza-bach.txt "$APP/Contents/Resources/"
codesign --force --sign - "$APP"
(cd dist && ditto -c -k --keepParent "Traspositore cbach.app" Traspositore-cbach-mac.zip)
