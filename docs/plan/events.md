# 3-day competitive castle events (0.11.0)

Design doc (approved by Wesley 2026-12-21 with changes): https://claude.ai/artifact/KHi2UozHKjvNiBEX447zqy . First UI mocks: https://claude.ai/artifact/PNbcquDhGert3dMVP9FV3S . **Castle redesign (Wesley 2026-12-21, approved as mocked): https://claude.ai/artifact/Y67fX34k2MeRMjq68BKmz6** - the event is its own place (castle button on the lane, "Main game" button back), defended only by event towers (6 wall pads) and event heroes (3 gate spots) that start at Lv 0; event gold levels them; Rebuild (event prestige) gives Keystones for upgrades kept until the event ends; score = best castle level x 100 + %.

- Schedule (UTC, `balance.events.slots`): Monday rest; event A Tue 00:00 - Thu 24:00, event B Fri 00:00 - Sun 24:00; the last hour of each is the results hour (no play). Types rotate siege -> hunt -> horde (`types`, `rotation_offset`). Event id = `ev<n>`, n = week * 2 + slot.
- Code: `scripts/event_schedule.gd` (pure schedule + ranking sort), `scripts/events.gd` (autoload `Events`: state, castle sim stepped every frame while the event plays, event gold, pads/heroes, Rebuild/Keystones, milestones, shop, results, rooms), `scripts/event_ui.gd` (screen + results popup) + `scripts/event_view.gd` (castle drawing), `BattleSim.start_castle` (mode "castle"; settings `balance.events.castle` + the type's overrides).
- Rooms: Realtime Database `ev/<id>/seats/<L?group>` counter (ETag write) -> room `L?r<seat / quota>` (quotas per 50: at most 3 big spenders, 5 payers, 14 competitive, 28 casual); rows `ev/<id>/rooms/<room>/<uid>` = {n, s, g, t}, g = group, with a `+` at the end for the crown. Rules (`tools/database.rules.json`) only take scores before `meta/play_end` and cap growth by `meta/rate` per second + `meta/burst`.
- **Schedule (Wesley, 2026-12-24):** 60 h of play, Tue 10:00 UTC to Thu 22:00 UTC and Fri 10:00 to Sun 22:00 UTC (7h to 19h in Brasilia), then the results hour. Slots are `{day, hour, hours}` in `balance.events.slots`; `events.legacy` keeps the old 3-day schedule until 2026-12-25 00:00 UTC so the event that started under it ends as it began. Event ids (`ev<n>`) are the same in both.
- **Every event needs its meta**: `tools/event_admin.py schedule 26` (written 2026-12-21 up to mid 2027). Rerun after changing the schedule, types or rates (also in Remote Config).
- Rewards per rank and milestones in `balance.events` (from grinding: rank 1 = 120 diamonds ~ 1.5 days of a free player's diamonds). Hero Sigils are stored (`Game.sigils`) for hero stars. Sigils per rank (Wesley, 2026-12-24): 1st 15, 2nd 10, 3rd 7, 4-10 4, 11-20 2, 21-50 1; activities give 1 at L10 and 2 at L20, so that a 30-minute player gets them too (L50 takes a free player 4 h in Siege, 8 h in Hunt). Supreme offer (x5) US$69.99, was 99.99.
- Live ranking (Wesley, 2026-12-23): with the event screen open the phone keeps one server-sent events line to its room (`scripts/sse_stream.gd`), so rivals' scores arrive as they are written; its own score goes up at most every `upload_s` (15 s) over one kept connection (`scripts/kept_http.gd`). Screen redraw at most once a second. Outside the event: send and ask every `poll_bg_s`. Line refused (free plan: 100 at once) or lost: retry after 2 s doubling to 5 min, and ask every `poll_s` meanwhile. Measured on the real database: 4.7 KB for a full room of 50, about 130 bytes per score change, keep-alive every 30 s. Database rules unchanged.
- Test builds (Wesley, 2026-12-23): with `Game.DEV_TOOLS` on, every player is in one room, `test_room` (r9999), whatever the join time or spending group, and takes no seat; a phone with a seat elsewhere moves there and keeps progress and score (the score climbs in steps for a few minutes because of the database rules). `DEV_TOOLS` false (store) = the normal rooms.
- Not built yet: alerts (local notifications, needs a plugin), ghost rivals for empty rooms, report button on ranking rows, the Warden / Sigil spending.
- Balance check: `godot --headless --script res://tools/event_sim.gd -- siege 180 1 2 5` (CI runs siege, horde, hunt; workflow `event-sim.yml` runs only this, log on branch `ci-event-sim`): level reached over time per offer.
- Shop (Wesley approved 2026-12-23, design + pictures /mnt/project-files/design/event-shop): offers x2 gold, x2, x3, x5 (`gold_x`/`crest_x`/`sigil_x` in balance `events.shop`; `Events.offer_x`: only the highest one bought counts, it and the smaller ones leave the shop); time skips from `skip_level`, paid at the best rate of the event (`Events.skip_gold`); diamond gold boosts (`Events.boost_x`), War Drums, ad drums. No direct Crest or gold chest sales. Promotion (Wesley, 2026-12-24): the first x2 costs `first_usd` (US$2.99), once per player (`Events.promo`, `bought_once` "ev_x2_first"); meanwhile the dearer gold-only offer is hidden. It needs its own product in the real store. Sim 2026-12-23, siege, 3 h played: free L104, x2 L117, x3 L120, x5 L129, x5 + a 3-day skip L149; free with 6 h L136.

## Horde Night (approved by Wesley 2026-12-24; pictures in /mnt/project-files/design/horde-night)

A camp in an open field at night, no castle, no taps in the battle. On when the type has `camp` in its settings (`balance.events.horde.camp`); rules in `scripts/camp.gd`, state in `BattleSim.camp`, called from `BattleSim` (step, act, clamp, spawn).
- Orcs come from every side (more from one "hot" side that changes). A night ends only when all of its orcs are dead; nights are endless.
- `gate_hp` is the bonfire's life, so score, ranking, results, Crests and shop are shared. The light is small at first, grows with the reach upgrade, shrinks when orcs hit the fire and grows back after `regen_wait` s without a hit. At 0 life the same night starts again.
- Towers and heroes only hit lit orcs (`BattleSim._in_dark`; an orc fighting a hero is always seen). Torches fly by themselves to where most orcs stand in the dark.
- Kills charge the Great Flame (ring around the bonfire); it goes off by itself.
- Gold upgrades (tab with the flame, `camp.ups`): reach, number of torches, throwing speed (these three end), Great Flame damage (never ends). Levels in `st.levels` as `fire_*`, so a Prestige resets them. The Crest upgrade `gate` is the bonfire's life here.
- Drawing: `event_view.gd` (`_draw_under`, `_draw_over`), `ground.gd` (camp ground, moving lights, eyes in the dark), `shaders/camp_night.gdshader`.

## Warlord Hunt (approved by Wesley, 2026-12-24)

One boss at a time in a round lava crater, against a clock, without taps. On when the cfg has `cc.hunt`; numbers and their meaning in `balance.events.hunt.hunt`.

- Rules: `scripts/hunt_battle.gd` (static functions on the pure sim; `BattleSim.start_castle`, `castle_refresh`, `step` and `progress` hand over to it; state in `sim.hunt`). Heroes stand around the boss and break helmet (stun), shoulder pads (more damage) and weapon (smaller blow) in the boss's own order; his big blow is announced by red ground and heroes get out by chance; under 30% life he rages and the floor shrinks. Out of time or all heroes down = the same boss again.
- Bosses take turns by level and never end: Rock Breaker (circle), Twin Blades (two cones), Pack Caller (three circles + goblins).
- Upgrades for event gold, on the heroes and towers tabs: Break (no cap), Dodge, Time (capped); `st.hunt_ups`, back to 0 with a Prestige. The Crest upgrade "gate" gives hunt time here.
- Score, gold, Crests, shop, ranking: as in every mode. A beaten boss counts `points` for the event mission.
- Drawing: `scripts/hunt_view.gd` (used by `event_view.gd`), pictures from `node tools/art/bake_hunt.js`. After moving `pads`, bake again: the rocks are part of the crater picture.
- Pace: `events.hunt` has its own `strength_growth` 1.16 / `gold_growth` 1.11 (first Prestige of a free player at L28 after 39 min, L48 after 3 h).
- Tuning: `EV_HUNT='{"hp":3000}'` and `EV_CFG='{"strength_growth":1.13}'` try other numbers in `tools/event_sim.gd`.

## How an event type plugs in (for new modes, 2026-12-24)

Wesley wants Warlord Hunt and Horde Night to play and look different from Castle Siege. Code a new mode only after he approves its design. Today the three types share one engine, and each type is only a set of overrides:

- **Name and rotation:** the type id goes in `balance.events.types` (rotation order) and `Events.type_name()`. The goal line on the "Next" card is `event_ui._goal_text()`, the look (day/lava/night) is `looks.gd` `EVENT`, and the dev buttons are in `main.gd` (Settings > Test event). After changing types, rerun `tools/event_admin.py schedule 26`.
- **Numbers:** `balance.events.<type>` is merged on top of `events.castle` by `Events.castle_cfg()`, so a mode can change any castle key (layout, gates, crowd, shot_haste, spawn, gold...) without code. The sim reads the result as `sim.cc`.
- **Mechanics:** a mode switches on rules in `BattleSim` with a cfg key, never with the type name, like `cc.hunt` (Warlord Hunt), `cc.camp` (Horde Night) or `cc.drummers` (Siege drummers: speed and life in the sim, drawing in `battle_view._draw_drummers`). Keep the sim pure and add `run_tests` checks for the new rule.
- **Look:** new art goes in `battle_view.gd` and `battle_fx.gd` (drawing only), new road layouts in `events.castle.layout` and `Ground`, and pictures in `tools/art` (baked).
- **Shared by all modes (don't fork):** state, gold, pads/heroes, Rebuild/Crests, milestones, shop, rooms, live ranking, results and rewards in `events.gd` / `event_ui.gd`. If a mode needs its own score, add it to `Events.score()` keyed by a cfg flag.
- **Balance:** add the type to `tools/event_sim.gd` and the CI event sims, and aim for the fast 60 h pace (Siege, Horde and Hunt reach about L95-110 in 2-3 h at x1 spend).
- **Builds:** the event thread keeps the shared code and sends the builds. Work on your own branch from `claude/project-thread-ccwnn8`, and say when a commit is green so it can be merged.

