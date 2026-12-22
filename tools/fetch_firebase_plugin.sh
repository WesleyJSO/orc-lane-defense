#!/usr/bin/env bash
# Downloads the Godotx Firebase plugin (Core, Analytics, Crashlytics; Android only) into game/.
# Used by the APK build (.github/workflows/android.yml). Both target folders are gitignored.
# Plugin: https://github.com/godot-x/firebase (MIT). Bump VERSION + SHA256 together.
set -euo pipefail
VERSION=3.1.0
SHA256=da7273def2ff744efacaab70e2ad863d65a4225ec401f5335de40a19df8170c1
cd "$(dirname "$0")/../game"
tmp=$(mktemp -d)
curl -fsSL -o "$tmp/fb.zip" "https://github.com/godot-x/firebase/releases/download/$VERSION/godotx_firebase.zip"
echo "$SHA256  $tmp/fb.zip" | sha256sum -c -
unzip -q "$tmp/fb.zip" -d "$tmp"
rm -rf addons/godotx_firebase android/firebase_core android/firebase_analytics android/firebase_crashlytics
mkdir -p addons android
cp -r "$tmp/godotx_firebase/addons/godotx_firebase" addons/
cp -r "$tmp/godotx_firebase/android/firebase_core" "$tmp/godotx_firebase/android/firebase_analytics" "$tmp/godotx_firebase/android/firebase_crashlytics" android/
rm -rf "$tmp"
echo "Godotx Firebase $VERSION installed (core, analytics, crashlytics)"
