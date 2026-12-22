# Game plan vs. the idle game evaluation document

Build checked: v0.8.1 (2026-12-19); updated for v0.9.0 (Firebase Analytics, 2026-12-20). Reference: [idle-game-evaluation.md](idle-game-evaluation.md).
Legend: **Done** = in the build · **Partial** = started, stub or missing a key part · **Missing** = not started · **Later** = deliberately deferred.

## Summary

The core loop, prestige (New Campaign / Glory), premium currency, starter pack, Remove Ads, daily rewards and daily missions are all in. Almost everything is still **client-only and stubbed**: no real payments, ads, analytics, cloud save or server checks. So Phase 1–4 features are mostly built, but none of the doc's three things to prove (fun, retention, willingness to pay) can be measured yet. The next work should make the game measurable and put it in front of 100–500 players, not add more systems.

## Section by section

### 1. Business model & revenue
| Item | Status | Notes |
|---|---|---|
| F2P + IAP + ads | Partial | Shop, rewarded-ad placements and banner exist as stubs (`ads.gd`, shop in `balance.json`). No Google Play Billing, no AdMob. |
| Starter pack | Done | $1.99: 300 ◆ + 2 h boost, once. |
| Premium currency | Done | Diamonds: pouch $0.99 / bag $4.99 / chest $9.99. Local-currency display. |
| Remove ads | Done | $4.99 + 500 ◆, rewards granted without watching. |
| Permanent production multiplier | Missing | Strong perceived value in the doc; we only have timed x2 gold boosts. |
| Season / battle pass | Missing | |
| Limited-time offers | Missing | |
| Cosmetics | Missing | Fits the grey stick-figure style well (skins, banners, lane themes). |
| Premium progression package | Partial | Max-out ≈ US$514 in diamond ranks/unlocks is the whale ceiling; no bundles at R$199–499 yet. |
| MAU/DAU/ARPU/LTV tracking | Partial | 0.9.0 sends events to Firebase Analytics; revenue events come with real billing. |
| Subscription | Missing | Open question (e.g. monthly diamond card). |

### 2. Player retention
| Item | Status | Notes |
|---|---|---|
| Offline progression | Done | 50% of gold rate, 4 h cap, x2 by rewarded ad. |
| Daily login rewards | Done | 7-day streak (3 ads = 1 day). |
| Daily missions | Done | 5/day, ◆5 each + ◆25 bonus. |
| Weekly missions | Done (0.9.5) | 4 a week, ◆10 each + ◆40. |
| Prestige | Done | New Campaign → Glory; army re-picked 1 of 3. |
| Long-term systems | Partial | 50 diamond ranks per troop, hero/tower levels via Glory. |
| Equipment collection | Later | Explicit decision: no equipment for now. |
| Limited-time / 3-day events | Partial (0.9.5) | Orc Rush every Fri-Sun: +25% gold, point tiers. First version, to refine with Wesley. |
| Seasonal content | Missing | |
| Leaderboards | Partial | Play Games sign-in scaffold only, plugin not in build. |
| Achievements | Missing | Cheap win via Play Games achievements. |
| D1/D7/D30, session metrics | Partial | 0.9.0: Firebase Analytics gives retention and sessions automatically once Google Analytics is linked. |

### 3. Monetization & economy
| Item | Status | Notes |
|---|---|---|
| Permanent upgrades | Done | Diamond ranks, slot/hero/tower unlocks. |
| Progression accelerators | Done | Boost x2 gold, gold chest (◆20 = 2 h gold). |
| Premium equipment / rarity / random stats | Later | Same decision as above. |
| Limited-time bundles, seasonal rewards, cosmetics | Missing | |
| Free vs paid balance | Partial | Sim models a free player only (map 55 in 2.5 h); a paying-player sim is listed as next in STATUS. |

### 4. Content & long-term gameplay
| Item | Status | Notes |
|---|---|---|
| Increasing difficulty | Done | Endless maps, x1.07 per map, level every 10 maps. |
| Prestige | Done | One layer. |
| Multiple progression paths | Partial | Gold levels, diamond ranks, Glory levels; the 1-of-3 troop pick adds run variety. |
| New worlds / areas | Missing | One lane layout; "several map designs later" in memory. |
| 10 troops, 9 heroes, 9 towers | Done | All in `balance.json` (3 tiers of 3). |
| Skill trees | Missing | Glory could feed a small tree instead of flat levels. |
| Special / seasonal events | Missing | |
| Data-driven content | Done | All numbers in `balance.json`; new troops/orcs are data + a drawing. |

### 5. Progression & economy balancing
| Item | Status | Notes |
|---|---|---|
| Consistent formulas | Done | One place (`balance.json`, `BattleSim` helpers) plus the headless sim. |
| Large numbers | Partial | Gold is a 64-bit float (fine to ~1e308, loses exact digits past ~1e15). Diamonds are int. Need short-scale formatting (K, M, B, aa…) check for late game. |
| Offline exploit protection | Done (0.9.4) | Trusted time from a Google Date header on Android; clock set back never re-opens rewards. Offline phones can still move the clock forward. |
| Remote config | Done (0.9.5) | Firebase Remote Config parameter `balance` overrides balance.json from the next start. |
| Late-game check | Partial | Sim covers ~3 campaigns; no 30-day projection. |

### 6. User acquisition & marketing
| Item | Status | Notes |
|---|---|---|
| Organic content | Missing | Crowd battles of hundreds of tiny units are good short-video material. |
| Paid UA | Later | Doc agrees: not before retention is proven. Ask Wesley before anything paid. |
| CPI/ROAS tracking | Missing | Needs real analytics + install attribution. |

### 7. Backend, infrastructure & security
| Item | Status | Notes |
|---|---|---|
| Authentication | Partial | Play Games sign-in scaffold (needs Play Console setup). |
| Persistence | Partial | Local `user://save.json` only; uninstall loses progress. |
| Cross-device sync | Missing | Play Games Saved Games is the low-cost option. |
| Purchase validation | Missing | No billing yet; server receipt check needed before launch. |
| Anti-cheat | Missing | Save is plain JSON; clock not trusted-checked. |
| Leaderboards / events / reward distribution | Missing | |
| Lightweight architecture | Fits | Simulation is deterministic and client-side; the doc's "client sim + thin backend" matches our design. |

### 8. Community & live ops
| Item | Status | Notes |
|---|---|---|
| Feedback loop | Partial | Wesley tests via Firebase App Tester; no in-game feedback or crash reporting. |
| In-game announcements | Missing | |
| Discord / community | Missing | |
| Live-ops tooling (events, compensation) | Missing | Needs remote config first. |

### 9. Costs
Current spend is near zero (Godot, GitHub Actions, Firebase free tier). Known upcoming costs: Google Play developer account (one-time US$25, if not already owned), Play's 15% fee on the first US$1M/year, and later Firebase/hosting beyond free tier. No paid service without Wesley's OK.

### 10. Roadmap phases
| Phase | Status | What is left |
|---|---|---|
| 1 Core gameplay | Mostly done | Validate fun with players outside the team. |
| 2 Long-term progression | Partial | Prestige done; equipment deferred; skill tree and more paths open; economy balanced for free players only. |
| 3 Monetization | Partial | Currency, starter pack and paid upgrades designed; **real billing, receipt check and conversion tracking missing**; season pass not evaluated. |
| 4 Retention | Partial | Daily rewards + missions done; **events, leaderboards, retention analytics missing**. |
| 5 Backend & security | Mostly missing | Auth scaffold only. |
| 6 Testing & validation | Not started | Only internal testing so far. |
| 7 Growth | Not started | Correctly deferred. |

### 11. Key questions: current answers
- **Loop:** endless lane battle, kills give gold, gold levels troops, every 10 maps a level, New Campaign for Glory.
- **Different from other idle games:** hundreds of tiny troops on one lane, 1-of-3 army pick each campaign.
- **Why return daily:** offline gold, 7-day rewards, daily missions. Still missing: events and something social/competitive.
- **Active interaction:** low (spending gold/diamonds, boosts, choosing the army); battles run alone.
- **Purchases:** diamonds, starter, Remove Ads; permanent = ranks, unlocks, Remove Ads.
- **Client vs server:** all client today. Open: what server checks are needed at launch.
- **Big numbers:** float64, formatting to verify.
- **Platform:** Android first (Godot, App Tester). iOS not planned yet.
- **Budget, audience, CAC targets:** not set; need Wesley.

### 12. Strategic recommendation fit
We match "small game, strong loop, no multiplayer" (multiplayer and global chat are already pushed to part 2). The gap is that nothing is measured yet.

## Recommended next priorities (in order)
1. ~~**Real analytics**~~ Done in 0.9.0 (Firebase Analytics). Before a public release: consent prompt (LGPD/GDPR) and Play Data safety form.
2. ~~**Crash reporting**~~ Done in 0.9.4 (Crashlytics + NDK, behind consent).
3. **Google Play internal/closed testing track** with real **Play Billing** (test purchases) and **AdMob** test ads, behind the current `Ads`/shop interfaces.
4. ~~**Cheap safety before outside players**~~ Done in 0.9.4: trusted server time, backward-jump guard, consent prompt + privacy policy. Save checksum still open.
5. **Cloud save via Play Games** (also unlocks leaderboards and achievements at no backend cost).
6. **Remote config** for `balance.json` values so balance can change without a release.
7. **Closed test with 100–500 players for 30 days** (Phase 6); measure D1/D7/D30 against the brief's targets (D1 ≥ 35%, D7 ≥ 12%).
8. Then, based on data: 3-day events, weekly missions, a permanent gold multiplier IAP, season pass, cosmetics.

Deliberately not next: equipment/rarity (decided against for now), skill trees, server backend, paid UA, multiplayer.

## Decisions
- 2026-12-20: Wesley OK'd Firebase Analytics (built in 0.9.0). Crashlytics not yet asked.
- 2026-12-20: no Google Play developer account yet; it will be an organization account under the CNPJ, waiting on the D-U-N-S number (US$25 one-time). Billing, AdMob and the closed test wait for it.

## Still open for Wesley
- Enable Google Analytics on the Firebase project (Console > Project settings > Integrations).
- Should a permanent production multiplier (e.g. x2 gold forever) and a season pass enter the shop plan?
- Budget and target audience for Phase 6–7.
