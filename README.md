# TSM Forever Companion

**Make better decisions about what to sell, disenchant, vendor or hold in World of Warcraft Forever.**

[![Releases](https://img.shields.io/github/v/release/Kwintox/TradeSkillMaster_Companion?include_prereleases&label=release)](https://github.com/Kwintox/TradeSkillMaster_Companion/releases)
[![Companion checks](https://github.com/Kwintox/TradeSkillMaster_Companion/actions/workflows/ci.yml/badge.svg)](https://github.com/Kwintox/TradeSkillMaster_Companion/actions/workflows/ci.yml)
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
| 24-hour market context | Displays local observations, or verified provider-timestamped snapshots with the optional collector. |
| Inventory analysis | Groups carried items by recommendation and estimates their aggregate value. |
| In-game settings | Configure thresholds, risk adjustments, tooltip lines and the minimap button independently of TSM. |

## Installation

### Recommended: WowUp

Requirements: World of Warcraft Forever, TradeSkillMaster, and an addon manager that supports GitHub releases for Forever.

1. In WowUp, select your **WoW Forever** installation.
2. Open **Get Addons > Install from URL** and paste:

   ```text
   https://github.com/Kwintox/TradeSkillMaster_Companion
   ```

3. Install TSM Forever Companion. This project publishes alpha builds as prereleases; use WowUp's **Alpha** addon channel when available. If the manager does not offer a prerelease on first installation, use the manual release ZIP below for that build.
4. Enable TSM Forever Companion in the game's AddOns list and enter `/tsmfc`.

GitHub releases use a ZIP ending in `-forever.zip`, with the addon folder at the archive root and the Forever-specific interface version in its TOC. Future releases can be managed using the repository URL rather than a fixed ZIP URL. See [WowUp's GitHub install guidance](https://wowup.io/guide/get-addons/overview).

### Manual installation

1. Download the `TradeSkillMaster_Companion-v<version>-forever.zip` asset from [Releases](https://github.com/Kwintox/TradeSkillMaster_Companion/releases), not GitHub's automatically generated source archive.
2. Close WoW. Extract the archive into your Forever installation's `Interface/AddOns` directory. The resulting path must be `Interface/AddOns/TradeSkillMaster_Companion/TradeSkillMaster_Companion.toc`.
3. Start WoW and enable the addon.

If you previously installed any custom patches to TSM itself, reinstall a clean copy of your current TSM version first; keep your SavedVariables and operations. The Companion does not remove or migrate those patches automatically.

Developers may also clone the repository and use the explicit game path:

```powershell
python tools/install.py --game-folder "C:\Path\To\WoW\_forever_"
```

## In-game usage

- Run `/tsmfc` or click the minimap coin icon to open the interface.
- **Inventory**: filter carried items by recommendation and refresh the scan.
- **Market**: inspect data source status, snapshot freshness and accounting availability.
- **Settings**: control tooltip visibility, AH commission, alternative-sale margins, expiry weights, stale data and price-dip thresholds.
- Hover an ordinary item in your bags to see the Companion section in the tooltip.
- Run `/tsmfc refresh` to refresh carried inventory and the saved ledger.

### Understanding recommendations

| Recommendation | Meaning |
| --- | --- |
| **AH** | Estimated risk-adjusted auction proceeds exceed the reliable alternatives by the configured margin. |
| **Disenchant** | Conservatively estimated net materials are worth more than the vendor alternative and discounted AH estimate. |
| **Vendor** | Immediate merchant value is the most attractive reliable option. |
| **Hold** | Pricing is incomplete, stale, inconsistent, potentially depressed, or another action is uncertain. |

Realistic resale is the lowest available positive value from current minimum buyout, a recent verified provider minimum, TSM recent value, market value and regional sale average. A minimum-buyout estimate is required. Net resale deducts the configured AH commission. These are estimates, not guaranteed sale prices or profit; deposits, listing fees and future sale timing are not known.

Default expiry weights are 100%, 90%, 75%, 55%, 35% and 20% for 0, 1, 2, 3, 4 and 5+ expiry rounds. Regional sale rates below 20% and 5% apply additional discounts. Expiries are grouped by a one-hour gap rather than counted as separate stack quantities, and a successful AH sale for the same item on the active realm resets the count. Cancelled auctions and vendor sales do not count as successful AH sales.

The saved-ledger adapter may not see recent transactions until TSM serializes its accounting data. Missing or unknown history is shown as unavailable. The score is a configurable heuristic, not a statistical prediction of sale probability.

### Disenchant price configuration

TSM's `destroy` value can be inflated if its price source relies on historical asking prices. This version trusts only the named conservative TSM custom source `ffresale`, with the following formula (whitespace and case ignored):

```text
check(dbminbuyout, min(dbminbuyout, dbrecent, dbmarket, dbregionsaleavg))
```

Create or select this custom source in TSM's Custom Sources, then select `ffresale` as its Destroy Value Price Source and reload. The Companion does **not** make this configuration change automatically. Without a trusted source, DE recommendations are restricted.

Only eligible-looking gear is considered; actual disenchantability, skill requirements and material sales are not guaranteed. A recommendation never performs an action on your behalf.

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

- No account linking, telemetry, network calls, credentials, or remote data submission in the Companion or collector.
- TSM files and operations are read only. The addon may inspect the player's carried items, TSM price sources and saved sale/expiry ledger in memory; it does not transmit or copy transaction records to the repository.
- Preferences and bounded local observations are saved in WoW's own `TradeSkillMaster_Companion.lua` SavedVariables file.
- The collector writes only its local cache in `WTF/TradeSkillMaster_Companion_MarketCache.json` and `Interface/AddOns/TradeSkillMaster_Companion_Data/`. Snapshot data contains realm/faction, timestamps, item keys and prices, not personal transactions.
- Install packages contain an explicit allowlist of addon runtime files and the MIT license. No helper, generated feed, account data or third-party TSM files are bundled.
- Never attach full SavedVariables, AppData.lua, credentials or account folders to public bug reports. See [SECURITY.md](SECURITY.md) for reporting.

### Uninstall

Remove TSM Forever Companion in your addon manager or remove its own addon directory. If you ran the optional collector, stop it and remove the separate `TradeSkillMaster_Companion_Data` directory and market cache if desired. To reset preferences and local observations, close WoW and remove the Companion's own SavedVariables file and backup. Do not remove TradeSkillMaster's SavedVariables.

## Limitations and roadmap

- Existing TSM Auctioning, Shopping, Sniper and Vendoring operations are unchanged. The Companion is not a custom TSM price source or automatic purchasing/posting tool.
- Inventory scanning currently covers carried bags, not banks, mail or auctions.
- Market and accounting adapters may need updates when TSM changes its formats. The core independence reduces update conflicts, but it does not guarantee permanent compatibility.
- Planned: in-game compatibility validation, improved personal sale data analysis, and dedicated conservative deal-evaluation views.

## Development

The repository includes an original Lua addon, optional Python helper tools and deterministic tests. See [CONTRIBUTING.md](CONTRIBUTING.md).

```sh
lua5.1 tests/test.lua
python -m unittest discover -s tests -v
python tools/package.py
```

The ZIP is produced in `dist/`. Every new version on `main` is checked and published by the release workflow, provided GitHub Actions is enabled. Version suffixes such as `-alpha` produce prereleases. See [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE). The license covers this Companion's original code and documentation, not TradeSkillMaster, World of Warcraft or their respective assets.
