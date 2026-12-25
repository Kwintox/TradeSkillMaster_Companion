# TSM Forever Companion

Independent, read-only companion addon for TradeSkillMaster, initially targeting World of Warcraft Forever (Interface 16001). Alpha 0.1.0 is designed for TSM 4.15.15; the public API and local data formats were inspected against supplied 4.15.12 source. Actual 4.15.15 in-game testing is still required.

## Why this addon exists

For a player selling primarily farmed loot, skinning, herbs and BoE items, a high historical market value is not a realistic promise of a sale. The Companion shows conservative per-unit resale and net values alongside a recommended next action: AH, Disenchant, Vendor or Hold. It does not replace TSM's market database or automate transactions.

## Features

- Independent item tooltip under TSM's existing tooltip, with realistic resale, net AH revenue, optional 24-hour median, merchant value, estimated net disenchant value and recommendation.
- Carried inventory overview, filtered by recommendation, with quantities and estimated totals.
- Separate GUI: `/tsmfc`, minimap coin button or WoW's AddOns settings launcher.
- Configurable commission, AH and DE alternative margins, low-price dip threshold, maximum data age, expiry window, expiry weights and tooltip visibility.
- Own `TSMCompanionDB` saved variables. TSM's files and existing operations are never modified.
- Optional offline market collector using timestamps from the locally installed TSM AppHelper. No external API or network request.

## Installation

1. Close WoW. If the earlier V5.2/V5.3 **core** patch was installed, reinstall a clean copy of your currently installed TSM version with your addon manager. Preserve the `WTF` directory and the TSM SavedVariables: your operations and custom price sources are not part of the core patch. Do not copy older patched TSM source over the current version.
2. Clone or download this repository. Open PowerShell in its root. With Python 3 installed:

   ```powershell
   python tools/install.py --game-folder "G:\World of Warcraft\_forever_"
   ```

   Alternatively, copy just the directory `TradeSkillMaster_Companion` into `Interface\AddOns`. The addon's TOC must be directly inside that directory, not nested another level.
3. Start WoW; enable both TSM and TSM Forever Companion at character selection. In game, enter `/tsmfc`. Inspect the **Market** page for API, ledger and data status, and hover an item in your bags.

To uninstall, remove only `Interface\AddOns\TradeSkillMaster_Companion`. To also remove its preferences, close WoW and remove its own SavedVariables file. TSM is unaffected.

## Timestamped 24-hour data

The WoW addon sandbox cannot independently refresh TSM desktop pricing or reliably retrieve a provider download timestamp through the supported price API. Without the collector, the Companion records distinct changes in price fingerprints for items it observes in bags or tooltips. These are local observations, **not verified provider snapshots**. It will not count unchanged prices again after reload. Local observations are useful context but never trigger a verified price-dip or an unverified liquidation by default.

For genuine timestamped 24-hour history, run this optional collector outside WoW while the TSM AppHelper has pricing data:

```powershell
python tools/collect_market.py --game-folder "G:\World of Warcraft\_forever_" --watch
```

It checks the file every five minutes and uses the actual AppHelper `downloadTime`, not the computer observation time. There is at most one snapshot per hour per realm/faction. The cache keeps only the last 24 hours, then generates the Companion's own `MarketFeed.lua`. Run `/reload` in WoW to load updated prices. Stop the collector with Ctrl+C. Without new AppHelper downloads, the data does not become fresh simply because the script is running.

A median is displayed only with at least three valid price observations, at least two hours of coverage and the newest observation no more than six hours old. Items absent from the source aren't assigned invented prices. Variants not present under the exact TSM key may lack verified history.

The collector writes only `WTF/TradeSkillMaster_Companion_MarketCache.json` and the Companion's `MarketFeed.lua`. Neither contains personal AH transactions. Do not commit generated feeds or local cache to the repo.

## How decisions work

- **Realistic resale** is the lowest available positive value of the current minimum buyout, the provider minimum (when timestamped and recent), TSM recent price, TSM market price and regional average sale price. It requires a current minimum-buyout estimate. Net resale deducts the configured AH commission. It is an estimate, not guaranteed profit; listing fees and future sale timing are not known.
- **AH** when risk-adjusted net sale value exceeds merchant/DE alternatives by the configured margin. A known TSM minimum-price conflict is surfaced as Hold; this is not a replacement for TSM's posting scan.
- **Disenchant** only for eligible-looking uncommon, rare or epic armor/weapons with a recognized conservative TSM destroy-value source. It is an estimate of potential materials, not a guarantee of ability to disenchant or sale of those materials.
- **Vendor** if immediate merchant proceeds win after conservative risk adjustment, subject to stale-data and unknown-DE safety checks.
- **Hold** when data is insufficient, the market appears temporarily depressed, a credible alternative is uncertain, or AH pricing is unverified and would otherwise trigger liquidation.

The default expiry weight schedules are 100%, 90%, 75%, 55%, 35% and 20% for 0, 1, 2, 3, 4 and 5+ expiry rounds. Regional sale rates below 20% and 5% apply additional discounts. These are deliberately configurable heuristics, not measured individual sale probabilities. Expiries are grouped by a one-hour gap rather than counted as item quantities. A successful AH sale resets the count for the same item on the active realm; vendor sales and cancelled auctions don't. The ledger adapter reads TSM's last-saved CSV data, so recent sale/expiry events may only be reflected after TSM has serialized them and WoW is reloaded or restarted.

### Disenchant price source

TSM's `destroy` source can be inflated if calculated from historical market value. This alpha trusts only the already-established custom source named `ffresale`, with exactly this formula (whitespace and case ignored):

```text
check(dbminbuyout, min(dbminbuyout, dbrecent, dbmarket, dbregionsaleavg))
```

If it exists, select `ffresale` in the TSM settings for its Destroy Value Price Source, then reload WoW. If your latest TSM settings already have it selected, no changes are necessary. If it is absent, create it in TSM's Custom Sources first. Without a trusted source the Companion will explain why DE data is restricted. No source is added or changed automatically.

## Compatibility and scope

The Companion uses the public TSM API for item strings and prices; short-window timing and saved accounting are isolated adapters, which can fail closed if TSM changes its formats. It does not modify TSM internals or add price sources to TSM, so existing v5 custom operations remain in TSM, but the Companion's independent 24h value is not yet a usable TSM custom price string. Sniper, shopping and vendoring scans remain controlled by TSM. No automatic purchases, auction posting, vendoring or disenchanting. The inventory scanner covers only carried bags, not bank, mail or auctions.

This separation avoids overwriting core patches during TSM updates but is not a guarantee that every future client/API version will work without maintenance.

## Development

- `TradeSkillMaster_Companion/`: in-game addon (Lua/TOC).
- `tools/install.py`: independent installation, preserves existing generated feed.
- `tools/collect_market.py`: optional local timestamped market collector.
- `tests/`: synthetic deterministic Lua and Python tests.

Run the suite from the repository root:

```sh
lua5.1 tests/test.lua
python -m unittest discover -s tests -v
```

A separate in-game smoke test is required on WoW Forever and TSM 4.15.15: open/close the GUI, check all tabs and toggle settings, hover looted gear and materials, verify the ledger on the Market tab, change the settings and reload, compare sample prices against an actual AH scan. Test before making irreversible decisions.

## Roadmap

- Validate native WoW Forever 1.60.1 UI hooks and TSM 4.15.15 in game.
- Improve live accounting / purchase-to-sale tracking through a stable interface if available.
- Add a dedicated conservative deal-evaluation view for sniper, vendor searches and shopping without relying on inflated historical market values.
- Explore public, documented extension points for custom sources, without changing TSM internals.
