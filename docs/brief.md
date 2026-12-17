# Orc Lane Defense: build brief

## Goal and hypothesis
We believe a portrait lane battle where hundreds of tiny troops push against orc waves, with an infinite gold-upgrade loop, will hold players (target D1 >= 35%, D7 >= 12%). This build exists to test that the crowd battle and upgrade loop feel good on a phone.

## Non-goals (this build)
Diamond store and payments, real ad and analytics SDKs, tier 2 and 3 heroes and towers, extra maps, 3-day events, prestige, daily quests, season pass, multiplayer, global chat, cloud save, localization, equipment, speed-up button.

## Core loop
Troops of every unlocked type spawn at the bottom at their own units/s and march up. Orcs spawn at the top in waves (10 waves per map) and march down. Units fight on contact (circle collision, see unit spec). Each kill pays gold. Gold buys troop levels (+8% damage and HP, +3% units/s per level), heroes and towers. Clearing a map starts the next; every 10 maps the level goes up (orcs x1.6 strength, x1.5 gold). Orcs reaching the base cost 1 base HP; 0 HP fails the map (retry or revive with a rewarded ad).

## Systems in build order
1. BattleSim (terrain, spawning, targeting, collision, waves).
2. BattleView drawing (grey figures, terrain, towers).
3. Game state, upgrades, save/load.
4. Army / Heroes / Towers tabs, tower placement by tap.
5. Offline earnings (4 h cap, 50%), rewarded-ad stubs (offline x2, revive, boost), 3-tip tutorial.

## Monetization hooks
`Ads.show_rewarded(placement, on_done)`: placements `offline_x2`, `revive`, `boost_gold`. Stub only.

## Analytics events
`session_start`, `session_end`, `level_start`, `level_complete`, `level_fail`, `ad_rewarded_shown`. Stub only.

## Tech constraints
Godot 4.8, Android arm64, portrait 720x1280, mobile renderer. 300+ units at 60 fps on a mid-range Android phone. No new dependencies.

## Milestones and checks
- M1 graybox: tests pass in CI; map 1 clears in the sim with no upgrades.
- M2 balance: sim of 30 maps shows each map takes 1 to 5 minutes, with no map stuck for more than 3 retries.
- M3 phone build: APK installs from Firebase App Distribution, holds 60 fps with a full lane, save and offline earnings survive closing the app.

## Open questions (defaults in use)
- Troop choice: all unlocked troops spawn (default) vs player picks.
- Gold spending: any time, live (default).
- Base reached: lose 1 base HP of 20 (default).
- Heroes on lane: every recruited hero (default).
- Tower limit: 3 (default).
