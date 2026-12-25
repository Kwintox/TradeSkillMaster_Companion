# Changelog

## 0.15.3-beta

- Show rising AH trends in green and falling trends in red, including small changes.
- Use WoW coin icons for prices and make Vendor recommendations blue.

## 0.15.2-beta

- Use the standard round gold minimap border around the Companion's coin icon.

## 0.15.1-beta

- Show the installed version and the latest available TSM snapshot or read time in the window header.

## 0.15.0-beta

- Build timestamped market history automatically from completed AH item searches, including existing TSM searches. No external collector is needed for search-based trends.
- Show AH search history separately from synced TSM snapshots. Keep Deal Finder capture independent and opt-in.

## 0.14.1-beta

- Show why the AH trend is missing in Shift tooltips, and display an unverified local trend when there is enough observed price history.
- Show the verified feed status and age of the latest snapshot in Market details.

## 0.14.0-beta

- Base recovery-related Hold recommendations on a fresh, sustained upward AH trend and recent evidence that auction proceeds can beat the current alternative.
- Show the latest trend percentage, elapsed time, and the age of an earlier high in Shift tooltips.

## 0.13.0-beta

- Recommend Vendor or Disenchant when both the lowest AH listing and TSM's Recent Value fall short after fees and the configured margin.
- Use stronger recent sale evidence to retain Hold, and show recent AH proceeds after fees in Shift tooltips.

## 0.12.1-beta

- Correct the provider name and installation link to the forever-db data addon by Fatedfr.

## 0.12.0-beta

- Use exact-item loot lookups and sufficiently sampled drops from the optional, separately installed ForeverDB addon.
- Pool compatible TSM disenchant records from different items with the same loot table. Show the source and contributing samples in Shift tooltips.
- Correct the essence for green weapons at item levels 21–30, and reject incompatible Classic loot rows.

## 0.11.0-beta

- Estimate net disenchant value with built-in Forever yield brackets and standard TSM material prices, without custom TSM settings.
- Learn from recorded TSM disenchants and use the same pricing for recommendations, Inventory, tooltips and Deal Finder.

## 0.10.1-beta

- Show the number of item entries behind each Inventory route total on hover.
- Compare AH earnings with the preceding 30 days when the saved ledger contains sales for that period.

## 0.10.0-beta

- Click an Inventory route total to see the items and stack values included in it.
- Show the source of the AH estimate in Shift tooltips. Inventory tooltips use the bag item's actual binding and recommendation.

## 0.9.5-beta

- Restore the colored TSM Companion heading in item tooltips.

## 0.9.4-beta

- Show bag-wide AH, Vendor and Disenchant values regardless of recommendation, including priced Hold items.
- Show a bag value that counts each stack once, using the same estimates as the item list.

## 0.9.3-beta

- Show estimated proceeds for the entire carried inventory by Auction House, Vendor and Disenchant. Searches and filters narrow the list while the totals still cover all carried bags.

## 0.9.2-beta

- Show estimated stack values for Hold items when an AH or vendor price is available. The Ready to sell total excludes Hold items.

## 0.9.1-beta

- Simplify Inventory to a search, one action filter and a list ordered by estimated proceeds.
- Give Market a 30-day sales summary, top sales and optional data-source details.
- Keep item tooltips to realistic sell price and recommendation. Hold Shift for a shorter explanation.
- Restore the minimap icon. Drag it around the minimap to save its position.
- Show a deal for review when the captured offer itself is the current price floor and enough independent price data and competition remain.

## 0.9.0-beta

- Stabilize quest-only and bound recommendations, inventory filtering and missing-data handling.
- Avoid unnecessary AH price lookups for bound items; refresh expanded tooltips only on state changes and after combat.
- Normalize invalid saved profiles and guard read-only settings.

## 0.7.0-alpha

- Add 30-day transaction analytics and estimated FIFO matched profit in Market.
- Separate recorded gross proceeds, estimated net proceeds and unmatched units with unknown cost.

## 0.6.0-alpha

- Add verified 24-hour price trend, range and dip context to expanded tooltips.
- Add deal evidence tiers, competition, demand and realized sale context.

## 0.5.0-alpha

- Adapt AH recommendation scoring to personal sale and expiry outcomes with bounded influence and minimum evidence.
- Show evidence and outcome counts in expanded tooltips; add opt-out setting.

## 0.4.0-alpha

- Expand inventory dashboard with search, sortable columns, category, quality and binding filters, expiry rounds and actionable value totals.

## 0.3.0-alpha

- Add Quick Sell, Balanced, Maximum Profit and Custom selling profiles in Settings.
- Preserve existing settings on upgrade and unrelated preferences when applying presets.

## 0.2.6-alpha

- Hide AH pricing and market details for confirmed bound and quest-only items, while retaining recommendations and vendor/disenchant information.

## 0.2.5-alpha

- Use a smaller circular minimap button, visible only while hovering the minimap or button.

## 0.2.4-alpha

- Restore the TSM Forever Companion tooltip heading in compact mode.

## 0.2.3-alpha

- Hide confirmed unsellable zero-value items from inventory rows and totals, including quest items.
- Preserve potentially tradable or disenchantable items and incomplete item data.

## 0.2.2-alpha

- Compact tooltips with Realistic sell price and Recommendation; hold Shift for details.
- Update organization repository links.

## 0.2.1-alpha

- Publish a separate BigWigs-compatible release.json asset for WowUp and other compatible addon managers.
- Use a compact version-first Forever ZIP filename, a branded release/asset label and consistent version metadata.
- Add website, MIT license, category and improved description to the addon TOC.
- Generate release notes from the version-specific changelog and verify the published asset names.
- Packaging-only update; existing Companion features, addon folder and SavedVariables are unchanged.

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
