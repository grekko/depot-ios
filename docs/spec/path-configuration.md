# Path configuration

Served by the Depot at `GET /native/path_configuration/ios.json` (from a controller), with a bundled copy `App/path-configuration.json` as fallback. Both must stay equal; a DepotKit test reads the bundled copy and checks its rules.

```json
{ "settings": {},
  "rules": [
    { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } } ] }
```

- `.*`: every page opens in the default context with pull to refresh.
- No `clear_all` rule for `^/$`: since Depot ADR 0008 every Turbo visit uses action `replace`, so each tab (ADR 0006) holds one screen, whose root is the page last open in it. `clear_all` popped to that root and refreshed it, so tapping Portfolio on Trades reloaded Trades. Portfolio is a plain replace visit like every other page.
- No modal rule: Verlierer opens like Dividenden and every other page, a replace visit with the bar (Main Operator, 2026-11-26; it was a sheet before). Since ADR 0006 it is the Verlierer tab's own page.
- PDFs and CSV never reach the path configuration: `LinkPolicy` takes them first (`files.md`).
