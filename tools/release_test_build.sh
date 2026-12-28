#!/usr/bin/env bash
# After CI pushed an unsigned APK to `ci-out`: sign it with the TEST key and send it to
# Wesley's phone via Firebase App Distribution (App Tester, group "owner") with docs/test-notes/<ver>.md.
# Keys live only in /mnt/project-files/orc-lane-build/ (never commit them).
# Test Lab smoke test (tools/testlab_robo.py) needs the service account to have Editor + Cloud Testing API: not set up yet.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
B=/mnt/project-files/orc-lane-build
export KEYSTORE=${KEYSTORE:-$B/test.keystore} KEYSTORE_PASS=${KEYSTORE_PASS:-orctest}
export APKSIG_JAR=${APKSIG_JAR:?set APKSIG_JAR (apksig 2.3.0 from Maven Central)}
export FIREBASE_SA_JSON=${FIREBASE_SA_JSON:-$B/firebase/service-account.json}
export FIREBASE_APP_ID=${FIREBASE_APP_ID:-1:901556800402:android:803d3ec7125df20c6bcf4b}
rm -f "$ROOT"/build/*.apk
"$ROOT/tools/sign_ci_apk.sh"
APK=$(ls -t "$ROOT"/build/*.apk | head -1)
VER=$(basename "$APK" .apk | sed 's/^orc-lane-defense-//')
# Wesley (group "owner") gets every build; outside testers (group "testers") get only x.x.0 versions.
GROUPS_TO=owner
[[ "$VER" =~ ^[0-9]+\.[0-9]+\.0$ ]] && GROUPS_TO=owner,testers
# OWNER_ONLY=1: an x.x.0 that Wesley checks first; the testers get it later (Wesley, 2026-12-27)
[[ "${OWNER_ONLY:-}" == 1 ]] && GROUPS_TO=owner
python3 "$ROOT/tools/firebase_distribute.py" "$APK" "$ROOT/docs/test-notes/$VER.md" --groups "$GROUPS_TO"
mkdir -p "$B/apk" && cp "$APK" "$B/apk/"
