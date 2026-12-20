# Idle Game Development – Discussion & Evaluation Document

> Reference document supplied by Wesley (2026-12-19). Use it as the frame for the Orc Lane Defense game plan. The evaluation against the current build is in [evaluation-vs-build.md](evaluation-vs-build.md).

Purpose: Define the main challenges, business considerations, technical requirements, and development priorities for building and operating a free-to-play idle game.

This document serves as a reference for future discussions and decisions throughout the development process. The topics below should be evaluated before and during implementation.

---

## 1. Business Model & Revenue Potential

The primary business model is free-to-play, supported by in-game purchases and potentially advertising.

### Revenue considerations

Evaluate the following:

- Monthly Active Users (MAU).
- Daily Active Users (DAU).
- Percentage of paying users.
- Average Revenue Per User (ARPU).
- Average Revenue Per Paying User (ARPPU).
- Lifetime Value (LTV).
- Revenue concentration among high-spending players (whales).

### Illustrative revenue scenarios

| Metric | Conservative | Moderate | Excellent |
|---|---|---|---|
| Monthly active users | 500,000 | 500,000 | 500,000 |
| Paying users | 1% | 3% | 5% |
| Average monthly spending | R$40 | R$80 | R$120 |
| Monthly gross revenue | R$200K | R$1.2M | R$3M |

These are hypothetical scenarios, not guaranteed industry benchmarks.

### Potential monetization options

- Starter packs.
- Premium currency.
- Permanent production multipliers.
- Exclusive equipment.
- Battle passes / season passes.
- Limited-time offers.
- Progression boosters.
- Cosmetic items.
- Premium progression packages.

Discussion points:

- Which purchases provide the strongest perceived value?
- How should free and paying players coexist?
- How can monetization encourage recurring purchases without making the game excessively pay-to-win?
- Should there be recurring subscriptions?

---

## 2. Player Retention

One of the most critical challenges: keeping players engaged over time.

A game can attract thousands of players but fail commercially if most of them leave after a few days.

### Features to evaluate

- Offline progression and rewards.
- Daily login rewards.
- Daily and weekly missions.
- Equipment collection.
- Prestige / reset mechanics.
- Long-term progression systems.
- Limited-time events.
- Seasonal content.
- Leaderboards and competitions.
- Achievement systems.

### Important design considerations

- Players should continue progressing even when offline.
- Returning to the game should provide meaningful rewards.
- There should always be another achievable objective.
- Progression should feel rewarding without becoming excessively repetitive.
- New mechanics should introduce meaningful decisions rather than simply increasing numbers.

### Metrics to monitor

| Metric | Description |
|---|---|
| D1 Retention | Players returning after one day |
| D7 Retention | Players returning after seven days |
| D30 Retention | Players returning after thirty days |
| Session Frequency | How often players open the game |
| Session Duration | Average time spent per session |

Discussion point: What gameplay mechanics create enough long-term motivation to keep players engaged for months or years?

---

## 3. Monetization & In-Game Economy

The challenge is balancing progression speed, purchase incentives, and player satisfaction.

### Potential monetization systems

- Permanent upgrades.
- Premium equipment.
- Equipment rarity systems.
- Randomized equipment attributes.
- Premium currency.
- Limited-time bundles.
- Progression accelerators.
- Seasonal rewards.
- Exclusive cosmetics.

### Example pricing structure

| Item | Illustrative Price |
|---|---|
| Starter currency package | R$19.90 |
| Permanent production multiplier | R$49.90 |
| Exclusive equipment | R$79.90 |
| Season pass | R$39.90 |
| Premium progression package | R$199–499 |

### Important considerations

- Avoid making free progression frustrating.
- Avoid making paid progression excessively powerful.
- Create meaningful differences between purchases.
- Ensure purchased items maintain their perceived value.
- Introduce recurring purchase opportunities.
- Evaluate the impact of discounts and limited-time offers.

Discussion point: How can the game create a sustainable economy where players naturally want to spend money without feeling forced to do so?

---

## 4. Content Generation & Long-Term Gameplay

One of the biggest challenges is keeping the game interesting after players have consumed the initial content.

A useful approach is building reusable systems that generate new progression possibilities without requiring entirely new mechanics for every update.

### Systems to evaluate

- Equipment with randomized attributes.
- Equipment rarity and upgrade tiers.
- Multiple progression paths.
- Skill trees.
- New worlds and areas.
- Increasing difficulty levels.
- Prestige and reset systems.
- Seasonal progression.
- Special events.
- Equipment collection and combinations.

### Scalability considerations

The goal should be to create systems that can be expanded continuously. For example:

- New equipment can be introduced without changing the core gameplay.
- New worlds can reuse existing progression mechanics.
- New rarity levels can extend the equipment system.
- New prestige layers can introduce additional long-term objectives.

Discussion point: How can we maximize content variety while minimizing the development effort required for each update?

---

## 5. Progression & Economy Balancing

This is both a game design and technical challenge. The interaction between upgrades, multipliers, equipment, and prestige systems must be carefully controlled.

### Example progression mechanics

- Base production: 100 coins per second.
- Upgrade: 2x production.
- Permanent prestige bonus: +50% production.
- Equipment bonus: +25% production.

These mechanics can quickly create exponential growth.

### Areas requiring evaluation

- Currency inflation.
- Upgrade costs.
- Production multipliers.
- Equipment power progression.
- Prestige rewards.
- Offline progression calculations.
- Premium purchase impact.
- Progression speed.
- Late-game progression.

### Technical considerations

- Avoid integer overflow.
- Evaluate the need for BigInteger or alternative numerical representations.
- Define consistent formulas for calculating production.
- Ensure offline progression cannot be exploited.
- Keep economy calculations consistent between client and server.
- Consider balancing configuration changes without requiring a new game release.

Discussion point: How should the progression formulas be designed to support potentially unlimited growth without breaking the economy or requiring frequent redesigns?

---

## 6. User Acquisition & Marketing

Building a good game does not guarantee that players will discover it. Marketing and distribution must be considered from the beginning.

### Organic acquisition

Potential channels: TikTok, YouTube Shorts, Instagram Reels, gaming communities, Reddit, Discord, small and medium-sized gaming influencers.

Content ideas: impressive progression milestones, rare equipment discoveries, prestige transformations, large production multipliers, new content announcements, competitive challenges.

### Paid acquisition

Potential channels: Google Ads, TikTok Ads, Meta Ads, Unity Ads, other mobile advertising networks.

### Important metrics

| Metric | Description |
|---|---|
| CPI | Cost Per Install |
| CAC | Customer Acquisition Cost |
| LTV | Lifetime Value |
| Conversion Rate | Percentage of players making purchases |
| ROAS | Return on Advertising Spend |

Important: Do not invest heavily in user acquisition before validating retention and monetization.

The LTV should ideally exceed the cost of acquiring a player by a sufficient margin to cover operating expenses and generate profit.

---

## 7. Backend Architecture, Infrastructure & Security

Even relatively simple idle games can require a reliable backend. A significant architectural decision is determining which calculations should happen on the client and which must be validated by the server.

### Core backend requirements

- User authentication.
- Account management.
- Player progression persistence.
- Cross-device synchronization.
- Purchase validation.
- Transaction management.
- Leaderboards.
- Event management.
- Reward distribution.
- Game configuration management.
- Anti-cheat mechanisms.

### Security considerations

Never blindly trust the client. For example:

- Players should not be able to manipulate currency values.
- Production calculations should be validated where necessary.
- Purchase receipts must be verified.
- Duplicate transactions must be prevented.
- Offline progression must be protected against manipulation.
- Leaderboard submissions must be validated.

### Infrastructure considerations

Database selection, cloud infrastructure, scalability, caching, background jobs, analytics, monitoring, logging, backup and recovery.

### Architecture decision

Evaluate how much of the game simulation can safely happen locally.

A lightweight architecture could keep most gameplay calculations on the client while the backend handles authentication, purchases, synchronization, rewards, and critical validation. This can significantly reduce infrastructure costs.

---

## 8. Community Management & Live Operations

Once the game has an active player base, development becomes an ongoing operation rather than simply delivering software.

### Operational requirements

Player support, bug fixes, regular updates, new events, community management, moderation, player feedback, compensation for technical issues, fraud prevention, communication of balance changes.

### Community platforms

Discord, Reddit, social media, in-game announcements.

Discussion point: How much ongoing operational effort will be required to maintain an active community?

---

## 9. Development & Financial Costs

Initial development costs should be evaluated separately from ongoing operating costs.

### Potential expenses

| Category | Estimated Cost |
|---|---|
| Initial development | R$30K–150K |
| Art, animations and UI | R$5K–30K |
| Initial infrastructure | R$300–2K/month |
| Backend services and analytics | R$200–1.5K/month |
| Maintenance and updates | R$5K–20K/month |
| Initial marketing | R$3K–15K/month |

These are illustrative estimates for a relatively small project. Actual costs depend on team size, platform, scope, and development effort.

### Additional financial considerations

Google Play and Apple Store commissions, payment processing fees, taxes, refunds and chargebacks, marketing expenses, customer support, ongoing development, third-party services.

---

## 10. Recommended Development Roadmap

The initial objective should be validating the core gameplay loop before investing heavily in additional systems.

### Phase 1 – Core Gameplay
- [ ] Define the main gameplay loop.
- [ ] Implement basic progression.
- [ ] Implement production mechanics.
- [ ] Implement upgrades.
- [ ] Implement offline progression.
- [ ] Validate that the core gameplay is enjoyable.

### Phase 2 – Long-Term Progression
- [ ] Implement prestige/reset mechanics.
- [ ] Introduce equipment and rarity systems.
- [ ] Implement skill trees.
- [ ] Introduce multiple progression paths.
- [ ] Balance the initial economy.

### Phase 3 – Monetization
- [ ] Implement premium currency.
- [ ] Introduce purchasable upgrades.
- [ ] Implement starter packages.
- [ ] Evaluate season passes.
- [ ] Integrate and validate payment processing.
- [ ] Analyze purchase conversion.

### Phase 4 – Retention
- [ ] Implement daily rewards.
- [ ] Introduce missions.
- [ ] Implement events.
- [ ] Introduce leaderboards.
- [ ] Analyze D1, D7 and D30 retention.

### Phase 5 – Backend & Security
- [ ] Implement authentication.
- [ ] Implement persistent player data.
- [ ] Implement purchase validation.
- [ ] Implement synchronization.
- [ ] Implement anti-cheat mechanisms.
- [ ] Evaluate infrastructure scalability.

### Phase 6 – Testing & Validation
- [ ] Release an initial playable version.
- [ ] Recruit 100–500 initial players.
- [ ] Monitor player behavior.
- [ ] Evaluate retention after 7 and 30 days.
- [ ] Identify progression bottlenecks.
- [ ] Evaluate monetization opportunities.
- [ ] Collect player feedback.

### Phase 7 – Growth & Expansion
- [ ] Establish a content update schedule.
- [ ] Build a community.
- [ ] Start organic marketing.
- [ ] Test paid acquisition.
- [ ] Measure LTV against acquisition costs.
- [ ] Expand content based on player behavior.

---

## 11. Key Questions to Evaluate Before Development

### Game Design
- What is the primary gameplay loop?
- What makes the game different from existing idle games?
- What motivates players to return every day?
- How does progression work?
- What makes prestige/reset mechanics interesting?
- How much active interaction is required?

### Monetization
- What are the primary purchasable items?
- Which purchases are permanent?
- How frequently should new purchasable content be introduced?
- How do we balance free and paying players?
- What creates long-term purchase motivation?

### Technical Architecture
- Which calculations happen on the client?
- Which calculations require server validation?
- How will offline progression work?
- How will player data be synchronized?
- How will the system prevent cheating?
- How will the economy support extremely large numbers?

### Operations
- How frequently should new content be released?
- How will events be configured?
- How will player feedback be collected?
- What level of infrastructure is required?
- How much maintenance will the game require?

### Business
- Which platforms should be supported initially?
- What is the initial development budget?
- What is the target audience?
- What are the expected acquisition costs?
- What retention and monetization metrics justify scaling?

---

## 12. Initial Strategic Recommendation

Start with a relatively simple idle game focused on a highly engaging progression loop.

Avoid implementing complex multiplayer systems, MMO features, or hundreds of mechanics in the initial release.

The initial priority should be proving three things:

1. Players enjoy the core gameplay.
2. Players continue playing over an extended period.
3. Players are willing to spend money on the experience.

A useful initial validation target would be 100–500 players, with retention and engagement monitored over at least 30 days.

Once these assumptions are validated, development can expand incrementally through additional progression systems, monetization features, events, and content.

The main objective is not to build a large game immediately. It is to build a small game with a strong retention loop that can evolve into a sustainable business.
