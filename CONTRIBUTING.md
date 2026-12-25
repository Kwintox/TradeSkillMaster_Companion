# Contributing

Issues and pull requests are welcome. This addon targets WoW Forever; changes for other game variants should not imply compatibility without testing.

## Development and testing

- Keep TSM integration read-only. Prefer its documented public API and isolate version-sensitive read adapters.
- Preserve the default behavior that incomplete or stale data cannot trigger a liquidation recommendation.
- Do not automate actions in the game or include TSM source/assets in this repository.
- Use synthetic data for tests. Never commit game folders, SavedVariables, AppHelper datasets, generated feeds, credentials, or private logs.
- Keep package runtime entries and the explicit allowlist in `tools/package.py` synchronized.

Run from the repository root:

```sh
lua5.1 tests/test.lua
python -m unittest discover -s tests -v
python tools/package.py
```

For changes affecting UI or TSM integration, test the addon in the actual game client. Verify `/tsmfc`, all tabs, settings persistence, a tooltip on materials and gear, saved ledger/price-source status, and passive item/commodity capture while at the Auction House. Never introduce a purchase, bid, post or query side effect.

For a new release, update `## Version` in the TOC, update the fallback version in Core.lua and add a changelog entry. The release workflow only publishes after tests pass on `main`; it will not overwrite an existing versioned release. The package script derives the ZIP filename, release.json, game flavor, interface, and release notes from the current TOC and matching changelog entry. Do not edit release.json by hand.

## Bug reports

Include the WoW game version, TSM version, Companion version, reproduction steps and a sanitized error message. Avoid uploading complete game logs or saved settings.
