# Changelog

## 0.2.0-alpha

- Add Deal Finder for existing AH item and commodity search results: vendor profit, capped AH resale and review-only disenchant estimates.
- Add configurable purchase budget, profit/ROI, demand, fee reserve, DE discount and quantity rules.
- Exclude own auctions, distinguish ordinary auction counts from commodity quantity, and expire result captures after two minutes.
- Add seven-day own realized AH sale-price median and optional downward resale cap, with configurable history and receipt counts.
- Extend deterministic tests for individual buyouts, commodity tiers, ownership, stale/partial data, sale records and profit calculations.
- No new TSM source modifications or automatic auction actions. In-game verification is still required.

## 0.1.1-alpha

- Prepare original addon for public MIT-licensed distribution.
- Create dedicated WoW Forever GitHub release ZIPs with a single addon folder.
- Add version-triggered release automation, public documentation and packaging tests.
- Move the optional generated market feed into a separate local data addon so manager updates preserve the market history.
- Remove hardcoded local installation paths from tools and documentation.

## 0.1.0-alpha

- Initial independent Companion, including item tooltips, conservative market pricing, expiry-adjusted recommendations, carried inventory analysis and settings.
- Optional offline timestamped market collector.
