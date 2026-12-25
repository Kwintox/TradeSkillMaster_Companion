# TSM Forever Companion

**Make better decisions about what to sell, disenchant, vendor or hold in World of Warcraft Forever.**

[![Releases](https://img.shields.io/github/v/release/Procion-s-Companion-Addons/TradeSkillMaster_Companion?include_prereleases&label=release)](https://github.com/Procion-s-Companion-Addons/TradeSkillMaster_Companion/releases)
[![Companion checks](https://github.com/Procion-s-Companion-Addons/TradeSkillMaster_Companion/actions/workflows/ci.yml/badge.svg)](https://github.com/Procion-s-Companion-Addons/TradeSkillMaster_Companion/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

TSM Forever Companion is an independent, read-only addon for players who use TradeSkillMaster (TSM). It supplements TSM's historical market prices with conservative resale estimates, local market observations, and practical recommendations for selling farmed materials and loot. Instead of assuming that a 14-day market value reflects what an item will sell for today, the Companion prioritizes evidence from lower, more realistic prices.

**Status:** early alpha. Designed for WoW Forever (1.60.1, interface `16001`) and TSM 4.15.15. API and data adapters were checked against TSM 4.15.12 source, but this version still needs in-game compatibility testing. No Retail or other Classic variants are advertised as supported.

This is a community project and is not affiliated with or endorsed by TradeSkillMaster or Blizzard Entertainment. The project does not distribute or modify TSM source code.

## Features

| Feature | What it does |
| --- | --- |
| Realistic resale price | Caps optimistic market prices using lower, currently available auction and sale price estimates. |
| Net auction value | Accounts for the configurable auction-house commission. |
| Item recommendations | Suggests AH, Disenchant, Vendor or Hold and explains why. |
| Expiry-aware scoring | Discounts auction value after repeated unsuccessful listing rounds. |
| Own AH sale prices | Uses the recent quantity-weighted median of actual sales to cap optimistic estimates, when sufficient receipts exist. |
| Deal Finder | Analyzes existing AH search results for conservative AH resale, direct merchant profit and DE review estimates. |
| 24-hour market context | Displays local observations, or verified provider-timestamped snapshots with the optional collector. |
| Inventory analysis | Groups carried items by recommendation and estimates their aggregate value. |
| In-game settings | Configure thresholds, risk adjustments, tooltip lines and the minimap button independently of TSM. |

## Installation

### Recommended: WowUp

Requirements: World of Warcraft Forever, TradeSkillMaster, and an addon manager that supports GitHub releases for Forever.

1. In WowUp, select your **WoW Forever** installation.
2. Open **Get Addons > Install from URL** and paste:

   ```text
   https://github.com/Procion-s-Companion-Addons/TradeSkillMaster_Companion
   ```

3. Install TSM Forever Companion. This project publishes alpha builds as prereleases; use WowUp's **Alpha** addon channel when available. If the manager does not offer a prerelease on first installation, use the manual release ZIP below for that build.
4. Enable TSM Forever Companion in the game's AddOns list and enter `/tsmfc`.

GitHub releases use a compact `<version>-forever.zip` asset and a separate BigWigs-compatible `release.json` asset with the explicit Forever flavor and interface `16001`. The archive contains only the addon folder at its root, including the complete title, author, version, website, category and license in its TOC. The GitHub release and ZIP display label are branded **TSM Forever Companion**.

Future releases can be managed using the repository URL rather than a fixed ZIP URL. The direct GitHub provider in WowUp uses the repository name for the addon listing and may show the ZIP filename as its version. The compact filename reduces that display to the release version plus the Forever suffix; the in-game TOC title remains TSM Forever Companion. See [WowUp's GitHub install guidance](https://wowup.io/guide/get-addons/overview).

### Manual installation

1. Download the `<version>-forever.zip` asset from [Releases](https://github.com/Procion-s-Companion-Addons/TradeSkillMaster_Companion/releases), not GitHub's automatically generated source archive.
2. Close WoW. Extract the archive into your Forever installation's `Interface/AddOns` directory. The resulting path must be `Interface/AddOns/TradeSkillMaster_Companion/TradeSkillMaster_Companion.toc`.
3. Start WoW and enable the addon.

If you previously installed any custom patches to TSM itself, reinstall a clean copy of your current TSM version first; keep your SavedVariables and operations. The Companion does not remove or migrate those patches automatically.

Developers may also clone the repository and use the explicit game path:

```powershell
python tools/install.py --game-folder "C:\Path\To\WoW\_forever_"
```

## In-game usage

- Run `/tsmfc` or click the minimap coin. Drag the coin to move it. Use `/tsmfc resetminimap` to restore its position.
- The window header shows the installed version and the age of the latest TSM market snapshot when available. Otherwise it shows when the Companion last read TSM prices or the saved ledger.
- **Inventory** shows what to do with each item and the estimated total for its stack. Hold items show the estimated AH proceeds or vendor price when available. The AH, Vendor and Disenchant totals show three ways to value your carried bags, including Hold items with a price for that route. These totals can include the same item. Est. bag value adds each stack’s displayed estimate once, even while you search or filter. A dash means no estimate is available. Hover over a route total for its item count, or click it to see the items and estimates behind it. Click it again to return to the full list. The action filter shows recommendations, and searching works in either view. Hold Shift over an item to see the reason for its recommendation and the source of its AH estimate.
- **Market** shows what you received after AH fees, how many items you sold and estimated profit on tracked purchases over 30 days. When earlier sales are available, the earnings card compares the last 30 days with the previous 30. Open **Details** for the prior total and data sources.
- **Deals** checks existing AH search results for offers that meet your rules. Turn on **Show uncertain deals** to see lower-confidence estimates.
- **Settings** manages selling profiles, tooltip display and price settings. Open **Deal rules** there to adjust budget, profit and other deal requirements.
- Hover an item to see its realistic sell price and recommendation. Hold Shift for the reason and any relevant history.
- Run `/tsmfc refresh` to refresh carried inventory and the saved ledger.

### Selling profiles

Choose Quick Sell, Balanced, Maximum Profit or Custom in Settings. Presets adjust recommendation margins, expiry discounts and price-dip tolerance without changing TSM operations, AH commission or tooltip preferences. Existing settings start as Custom. Editing preset values and saving switches to Custom. Presets are heuristics, not guaranteed sale speeds.

### Understanding recommendations

| Recommendation | Meaning |
| --- | --- |
| **AH** | Estimated risk-adjusted auction proceeds exceed the reliable alternatives by the configured margin. |
| **Disenchant** | Conservatively estimated net materials are worth more than the vendor alternative and discounted AH estimate. |
| **Vendor** | Immediate merchant value is the most attractive reliable option. |
| **Hold** | Better recent sale evidence supports waiting, the market quotes disagree, or the addon lacks enough data to recommend a route. |

Realistic resale is the lowest available positive value from current minimum buyout, a recent verified provider minimum, TSM recent value, market value and regional sale average. A minimum-buyout estimate is required. Net resale deducts the configured AH commission. These are estimates, not guaranteed sale prices or profit; deposits, listing fees and future sale timing are not known.

When the lowest listing and TSM's filtered recent price both fall short of the better vendor or disenchant option after fees and the selected AH margin, the Companion can recommend that option even without a verified timestamp. A recovery-based Hold requires two consecutive rises totaling at least 5% across the latest three verified scans. The scans must span 1–6 hours, with the most recent at most 3 hours old. The AH also needs evidence of a better payout: two higher quotes from the last 12 hours with sufficient sale demand, or enough of your own recorded sales in the last 24 hours. An old high, a flat trend or a falling trend cannot trigger this reason. TSM's Recent Value and minimum buyout come from the same snapshot. They describe the price comparison, while the optional timestamped snapshots show movement over time.

Default expiry weights are 100%, 90%, 75%, 55%, 35% and 20% for 0, 1, 2, 3, 4 and 5+ expiry rounds. Regional sale rates below 20% and 5% apply additional discounts. Expiries are grouped by a one-hour gap rather than counted as separate stack quantities, and a successful AH sale for the same item on the active realm resets the count. Cancelled auctions and vendor sales do not count as successful AH sales.

The saved-ledger adapter may not see recent transactions until TSM serializes its accounting data. Missing or unknown history is shown as unavailable. The score is a configurable heuristic, not a statistical prediction of sale probability.

### Own realized AH sales

The tooltip shows the quantity-weighted median price of your own recorded AH sales, plus receipt count and sold units, for the configurable history window (default seven days, 1–30 days). TSM's saved price field is per item, not per stack. Vendor sales, records outside the window and different item variants are excluded.

After at least three recorded AH sale transactions for the exact item, the median can **lower**, but never raise, the existing conservative resale estimate. Disable the cap in Settings if the market has changed. This does not change TSM's market value or operations. If expiry records are unavailable, valid sale-price records may still be used. No buyer or character names are retained by the Companion.

### Adaptive selling intelligence

The optional adaptive recommendation factor uses grouped personal sale and expiry events over the configured own-sale history window. Events within one hour are grouped separately by outcome. At least five events are required; the factor is shrunk toward neutral and bounded to 65–115% of the AH decision score. It never raises the displayed resale estimate. Shift tooltips show the percentage adjustment when your sales and expiries affect the AH score. This is a heuristic outcome proxy, not a calibrated auction success probability. Disable it in Settings. Missing ledger data leaves the original recommendation unchanged.

### Market and sniper intelligence

Shift tooltips show the percentage change and elapsed time across the latest three verified snapshots, plus how long before the latest snapshot an earlier high occurred. If verified data is missing, they show why or display an unverified trend based on locally observed changes. Unverified observations are informational. Market → Details shows whether the verified feed is loaded and how old its newest snapshot is. Deal hover details include evidence tier, competing price, offer count and regional sale rate where available.

### Deal Finder

Open the Auction House and use `/tsmfc deals`:

1. Click **Start capture** in the Deals tab.
2. Run a normal AH item search, or your existing TSM Shopping, Sniper or Vendor search. The Companion passively observes the resulting item and commodity search events; it sends no AH request of its own.
3. For a stable view, click **Pause capture**, then **Analyze**. You can also analyze while capturing, but new results invalidate the displayed analysis. Run further searches after resuming capture.
4. Filter by **All**, **AH**, **Vendor** or **Disenchant**. Enable **Show Review estimates** to inspect less certain opportunities.
5. Hover a row for the calculation reason, estimated proceeds and snapshot age. The listed purchase is only an estimate: recheck availability and the actual quote in the AH before deciding.

The panel shows the proposed quantity, total purchase cost, estimated net profit and percent return on cost. It does not purchase, bid, select auctions, vendor or disenchant anything.

| Route | Calculation and safeguards |
| --- | --- |
| Vendor | NPC merchant value for the proposed units minus the actual search-result buyout. No AH cut is charged on merchant proceeds. |
| AH | Resale is capped by the conservative market estimate and the lowest remaining competing offer; deduct AH commission and an additional configurable listing reserve. A qualified candidate requires a complete result, recent timestamped provider pricing and sufficient regional sale rate. If the purchase would remove the cheapest listing, a complete search can use historical prices capped by remaining competition. This estimate always requires review. Missing evidence is Review or excluded. |
| Disenchant | Estimate materials using the Companion's disenchant model, then subtract a configurable DE risk discount, AH commission and reserve. Always marked Review because disenchant eligibility, material yields and sale prices are uncertain. |

Default deal rules: at least 1 silver net profit and 20% ROI; no more than 10 gold per proposed purchase; minimum 10% regional sale rate; 5% reserve after AH commission; 25% DE haircut; at most 20 commodity units. These are configurable screening thresholds, not guarantees. A commodity result is priced per unit, whereas an ordinary Forever item search result's quantity can count matching auctions: one ordinary buyout purchases one item. Own/unknown-ownership results are excluded, and remaining cheap quantity prevents an inflated flip estimate.

Only the most recent bounded result sets are held in memory (up to 64 search keys, 80 rows per key). Results expire after two minutes or on closing the AH. Partial or truncated results cannot qualify as complete AH opportunities. This is not a full AH scan or a copy of TSM's search interface; browse summaries alone are not buyable listings. With no recent provider timestamp, vendor deals can still qualify, whereas AH/DE review estimates need the explicit review toggle.

### Disenchant estimates

Disenchant estimates work with standard TSM price sources and default TSM settings. The Companion estimates each material's value from conservative AH quotes and uses eligible personal sales through its existing price model. If a listing quote is unavailable, sufficiently sampled personal sales from the last two days can provide the price. It deducts the configured AH cut. A required material with no usable price makes the estimate unavailable.

The starter model uses conservative minimum quantities within each documented loot outcome, weighted by its chance. It covers common armor and weapon brackets. The rare crystal jackpot is excluded from blue gear estimates when pricing from a loot table. Low-level rare gear below item level 21 needs observed drops because published sources disagree. See the [Forever disenchanting table](https://www.60.tools/auction-house/disenchanting) and [Disenchant Forever's observed corrections](https://github.com/APGM82/DisenchantForever) for the public game mechanics used to cross-check the starter model.

Install [forever-db by Fatedfr](https://www.curseforge.com/wow/addons/forever-db) alongside the Companion to enable item-ID lookups. The Companion reads that separately installed addon's documented schema on demand. The similarly named addon from foreverdb.net is a different project. The MIT Companion release does not distribute ForeverDB's data or require a web API key. [ForeverDB data format and licenses](https://github.com/foreverfraddons/forever-db#using-it-in-another-addon)

- Where ForeverDB has at least 12 valid observed results for the item, it uses those material yields. Otherwise it checks the item's loot table against known Forever materials and uses the listed ranges where they agree.
- Your results from different items can be pooled when the same compatible loot table covers them. Once that pool has 12 valid casts, it can refine the estimate for an item even if you've never disenchanted that item before. Without a verified shared table, the Companion uses its bracket estimate and can refine it from exact-item history.
- Hold Shift to see **Yield source** and the sample count when observations contribute. The Companion reads the latest 100 log entries from the last 60 days for the Disenchant spell. Actual drops vary by cast. Disenchant suggestions use the configured DE margin and existing market freshness safeguards. Soulbound gear requires the current character to know Disenchant.

## Automatic AH history

The Companion records completed, bounded AH item and commodity results when the AH is open, including results from searches TSM already runs. It issues no searches, purchases or bids. It stores one timestamped lowest eligible listing per item per hour, separately from Desktop App observations. The live search history is bounded to 500 item entries per auction house and 24 hours. Inspect it in **Market → Details → Automatic AH history**.

Search-based trends need three complete results for the same item spanning at least two hours. The tooltip labels the source as **AH search trend**. Browsing a summary or hovering a bag item alone cannot create a live search result for it. Deal Finder's scan capture remains a separate opt-in control.

## Optional: genuine 24-hour market history

The main addon requires no Python or external helper. It works with TSM's public API and records distinct local price changes for observed items. Those local observations are **not verified provider download timestamps**; unchanged fingerprints are not repeatedly counted.

For verified 24-hour history, clone or download this source repository and run the offline collector with Python 3. It reads your existing TSM AppHelper data and uses the actual provider download timestamp. It makes no network requests and executes no input Lua.

```powershell
python tools/collect_market.py --game-folder "C:\Path\To\WoW\_forever_" --watch
```

The first successful collection creates an optional second addon, **TSM Forever Companion - Local Market Data**. Restart WoW and enable it once; later updates to snapshots can be loaded with `/reload`. The collector checks every five minutes and stops with Ctrl+C. It needs fresh TSM AppHelper downloads; running the script cannot manufacture current prices.

History contains at most one snapshot per hour per realm/faction, for the last 24 hours. Median requires three observations spanning at least two hours, with the newest no more than six hours old. Items or variants missing from the source remain unknown.

The local data addon's folder is separate from the manager-installed Companion. Normal Companion updates therefore cannot replace the generated history. The data addon is deliberately **not** included in release ZIPs.

## Privacy and security

- No account linking, telemetry, network calls, credentials, or remote data submission in the Companion or collector. Deal results are kept in memory only, not saved or exported.
- TSM files and operations are read only. The addon may inspect the player's carried items, TSM price sources and saved sale/expiry ledger in memory; it does not transmit or copy transaction records to the repository.
- Preferences, bounded local observations and timestamped AH search prices are saved in WoW's own `TradeSkillMaster_Companion.lua` SavedVariables file.
- The collector writes only its local cache in `WTF/TradeSkillMaster_Companion_MarketCache.json` and `Interface/AddOns/TradeSkillMaster_Companion_Data/`. Snapshot data contains realm/faction, timestamps, item keys and prices, not personal transactions.
- Install packages contain an explicit allowlist of addon runtime files and the MIT license. No helper, generated feed, account data or third-party TSM files are bundled.
- Never attach full SavedVariables, AppData.lua, credentials or account folders to public bug reports. See [SECURITY.md](SECURITY.md) for reporting.

### Uninstall

Remove TSM Forever Companion in your addon manager or remove its own addon directory. If you ran the optional collector, stop it and remove the separate `TradeSkillMaster_Companion_Data` directory and market cache if desired. To reset preferences and local observations, close WoW and remove the Companion's own SavedVariables file and backup. Do not remove TradeSkillMaster's SavedVariables.

## Limitations and roadmap

- Existing TSM Auctioning, Shopping, Sniper and Vendoring operations are unchanged. The Companion is not a custom TSM price source or automatic purchasing/posting tool.
- Inventory scanning currently covers carried bags, not banks, mail or auctions.
- Market and accounting adapters may need updates when TSM changes its formats. The core independence reduces update conflicts, but it does not guarantee permanent compatibility.
- Planned: in-game compatibility validation of search events and UI, purchase-to-sale analytics, and more detailed deal-history and demand analysis.

## Development

The repository includes an original Lua addon, optional Python helper tools and deterministic tests. See [CONTRIBUTING.md](CONTRIBUTING.md).

```sh
lua5.1 tests/test.lua
python -m unittest discover -s tests -v
python tools/package.py
```

The ZIP, separate `release.json` metadata and generated release notes are produced in `dist/`. Every new version on `main` is checked and published by the release workflow, provided GitHub Actions is enabled. Version suffixes such as `-alpha` produce prereleases. See [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE). The license covers this Companion's original code and documentation, not TradeSkillMaster, World of Warcraft or their respective assets.

### Transaction analytics

Market displays recorded 30-day gross AH sales and estimated net proceeds. FIFO matches earlier AH purchases from up to 180 days of saved accounting history by exact item string. Unmatched units have unknown cost and are excluded from matched profit. Mixed farmed/purchased stock cannot be reliably distinguished; matching is an accounting estimate, not proof of provenance. Current configured AH cut is applied retrospectively; deposits, fees beyond that cut, and non-AH transactions are excluded. Missing or invalid purchase/sale exports disable matching.
