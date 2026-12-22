# Paying-player balance sim (2026-12-20, balance of 0.9.5)

`godot --headless --script res://tools/sim.gd -- 80 [pay=USD] free_gems=25` (greedy player, 2.5 h of play, ~25 ◆/h from daily rewards and missions).

| Player | Best map in 2.5 h | Map 30 | Map 50 | Map 60 | New Campaigns |
|---|---|---|---|---|---|
| Free | 56 | 21 min | 42 min | not reached | 3 |
| $20 (starter + chests) | 67 | 13 min | 31 min | 75 min | 3 |
| $100 | 80 (in 1.2 h) | 9 min | 18 min | 25 min | 1 |

Reading:
- Paying speeds progress up (about 1.5x at $20, 2x+ at $100) without removing the walls: every player still needs New Campaigns around maps 55-70.
- Free players are not blocked: they reach map 50 in ~40 min and keep progressing through Glory.
- $100 buys a large head start, close to "pay to skip". If outside testers show the free path feels slow, raise free diamonds (missions/events) through Remote Config before lowering prices.
- Not modelled: offline gold, Boost ads, Orc Rush (+25% gold on weekends), so real players progress a bit faster than these numbers.
