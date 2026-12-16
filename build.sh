#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/NokiaSuite.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/"
cp Resources/NokiaSuite.icns "$app/Contents/Resources/"
xcrun swiftc Sources/*.swift -o "$app/Contents/MacOS/NokiaSuite"
codesign --force --sign - "$app"
codesign --verify "$app"
if [[ "${1:-}" == "--test" ]]; then
  for test in --test --transfer-test --pages --hit-test; do
    "$app/Contents/MacOS/NokiaSuite" "$test"
  done
fi
