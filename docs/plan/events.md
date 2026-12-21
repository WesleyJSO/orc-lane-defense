# 3-day competitive events (0.11.0)

Design doc (approved by Wesley 2026-12-21 with changes): https://claude.ai/artifact/KHi2UozHKjvNiBEX447zqy . UI mocks: https://claude.ai/artifact/PNbcquDhGert3dMVP9FV3S .

- Schedule (UTC, `balance.events.slots`): Monday rest; event A Tue 00:00 - Thu 24:00, event B Fri 00:00 - Sun 24:00; the last hour of each is the results hour (no play). Types rotate siege -> hunt -> run (`types`, `rotation_offset`). Event id = `ev<n>`, n = week * 2 + slot.
- Code: `scripts/event_schedule.gd` (pure schedule + ranking sort), `scripts/events.gd` (autoload `Events`: state, army, Supplies, Regroup, perks, milestones, shop, results, rooms), `scripts/event_ui.gd` + `scripts/event_view.gd` (screen), `BattleSim.start_event` (modes siege / hunt / run).
- Rooms: Realtime Database `ev/<id>/seats/<L?group>` counter (ETag write) -> room `L?[hr]<seat / quota>`; rows `ev/<id>/rooms/<room>/<uid>` = {n, s, g, t}. Rules (`tools/database.rules.json`) only take scores before `meta/play_end` and cap growth by `meta/rate` per second + `meta/burst`.
- **Every event needs its meta**: `tools/event_admin.py schedule 26` (written 2026-12-21 up to mid 2027). Rerun after changing the schedule, types or rates (also in Remote Config).
- Rewards per rank and milestones in `balance.events` (from grinding: rank 1 = 120 diamonds ~ 1.5 days of a free player's diamonds). Hero Sigils are stored (`Game.sigils`) for the new hero system (design pending with Wesley).
- Not built yet: alerts (local notifications, needs a plugin), ghost rivals for empty rooms, report button on ranking rows, the Warden / Sigil spending.
- Balance check: `godot --headless --script res://tools/event_sim.gd -- siege 20 1 1.5 3` (CI runs siege, run, hunt).
