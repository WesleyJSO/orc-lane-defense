#!/usr/bin/env bash
# Fetches the unsigned APK that CI pushed to branch `ci-out` and signs it with the TEST key.
# Env: APKSIG_JAR, KEYSTORE, KEYSTORE_PASS (alias "orctest"; test key in /mnt/project-files/orc-lane-build/, never commit it). Output: build/<name>.apk
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP=$(mktemp -d)
git clone -q --depth 1 -b ci-out "$(git -C "$ROOT" remote get-url origin)" "$TMP/out"
for f in "$TMP"/out/*.apk.part00; do [ -e "$f" ] && cat "${f%00}"?? > "${f%.part00}"; done   # CI splits APKs over 100 MB
IN=$(ls "$TMP"/out/*-unsigned.apk | head -1)
OUT="$ROOT/build/$(basename "$IN" -unsigned.apk).apk"; mkdir -p "$ROOT/build"
javac -d "$TMP" -cp "$APKSIG_JAR" "$ROOT/tools/SignApk.java"
java --add-exports java.base/sun.security.x509=ALL-UNNAMED --add-exports java.base/sun.security.pkcs=ALL-UNNAMED \
  --add-exports java.base/sun.security.util=ALL-UNNAMED -cp "$APKSIG_JAR:$TMP" SignApk "$KEYSTORE" "$KEYSTORE_PASS" orctest "$IN" "$OUT"
echo "Signed $OUT"
