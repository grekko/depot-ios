# Path configuration

Served by the Depot at `GET /native/path_configuration/ios.json` (from a controller), with a bundled copy `App/path-configuration.json` as fallback. Both must stay equal; a DepotKit test reads the bundled copy and checks its rules.

```json
{ "settings": {},
  "rules": [
    { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } },
    { "patterns": ["^/verlierer(\\?|$)"], "properties": { "context": "modal", "pull_to_refresh_enabled": false } } ] }
```

- `.*`: every page opens in the default context with pull to refresh.
- No `clear_all` rule for `^/$`: since Depot ADR 0008 every Turbo visit uses action `replace`, so the app holds one screen whose root is the page last open. `clear_all` popped to that root and refreshed it, so tapping Portfolio on Trades reloaded Trades. Portfolio is a plain replace visit like every other page.
- `^/verlierer(\?|$)`: Verlierer (the web nav bar's menu item) opens as a native sheet with a Done button (`Hotwire.config.showDoneButtonOnModals`). Its "Heute" / "1 Woche" links (`?zeitraum=woche`) stay in the sheet, hence `(\?|$)` rather than `$`; any other page closes the sheet and opens on the main stack. No pull to refresh: it fights the sheet's swipe-down.
- PDFs and CSV never reach the path configuration: `LinkPolicy` takes them first (`files.md`).
