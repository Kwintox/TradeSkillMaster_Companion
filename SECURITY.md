# Security and privacy reporting

This project is distributed as a World of Warcraft addon plus optional, offline source-repository helper scripts. It does not need an account token, a password, or personal credentials.

## Reporting a vulnerability

If GitHub's private vulnerability reporting is enabled, use the repository's **Security > Report a vulnerability** option. Otherwise open an issue requesting a private contact channel without posting exploitation details, credentials, private paths, or personal data.

Provide affected versions and a concise, redacted reproduction. Do not include complete SavedVariables files, AppData.lua, game account folders, generated market snapshots or logs that identify account/character activity.

## Release boundaries

The official release workflow packages only the explicit runtime file allowlist and project license. Generated data, personal settings, third-party addon source and optional Python scripts are excluded from manager ZIPs. Pull requests run read-only checks and cannot trigger publication. The release workflow uses only GitHub's scoped workflow token; no personal access token is required.

The project is at alpha stage. Compatibility and recommendations should be checked in-game before acting on them.
