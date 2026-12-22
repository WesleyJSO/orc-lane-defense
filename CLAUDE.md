# Orc Lane Defense
Read `docs/STATUS.md` first (phase, next step, decisions). Keep it short and update it before ending.
- Godot 4.8 project in `/game` (open `game/project.godot`). Portrait 720x1280.
- Battle logic: `scripts/battle_sim.gd` (pure, headless-testable). Drawing: `scripts/battle_view.gd`. Player state/economy/save: `scripts/game.gd` (autoload `Game`). UI built in code: `scripts/main.gd`.
- Balance numbers only in `game/data/balance.json`. Sizes in S (1 S = basic troop width).
- Tests: `cd game && godot --headless --script res://tests/run_tests.gd` (must pass).
- Balance sim: `cd game && godot --headless --script res://tools/sim.gd -- 30`. Rerun after balance changes.
- CI: every push runs tests + sim + smoke run (`.github/workflows/test.yml`, log on branch `ci-test-logs`). Push to `ci-build` builds the unsigned APK to `ci-out` (log on `ci-logs`). Then `APKSIG_JAR=/tmp/apksig/apksig.jar tools/release_test_build.sh` signs it with the test key and sends it to Wesley via Firebase App Tester (project orc-lane-defense; group owner gets every build, group testers only x.x.0 versions). Bump version/name + version/code in export_presets.cfg and write docs/test-notes/<ver>.md for every build.
- Ads are a stub (`scripts/ads.gd`); real SDK only at launch. Analytics (`scripts/analytics.gd`) sends to Firebase Analytics on Android via the Godotx Firebase plugin, which the APK build fetches (`tools/fetch_firebase_plugin.sh`) along with the Gradle build template; elsewhere it only prints. Ask Wesley before anything paid.
- Design doc: https://claude.ai/artifact/3Ui1JWSYAHXmJTfvqPD1p7 . Unit/terrain spec: https://claude.ai/artifact/S7NVhRcfNhjxveV2Ca7KRs
- Same build/test pipeline as WesleyJSO/dwarf-forge-idle (Firebase App Distribution to Wesley's phone).
