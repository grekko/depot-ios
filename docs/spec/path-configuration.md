# Path configuration

Served by the Depot at `GET /native/path_configuration/ios.json` (from a controller), with a bundled copy `App/path-configuration.json` as fallback. Both must stay equal; a DepotKit test reads the bundled copy and checks its rules.

```json
{ "settings": {},
  "rules": [
    { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } },
    { "patterns": ["^/$"], "properties": { "presentation": "clear_all" } } ] }
```

- `.*`: every page pushes with pull to refresh.
- `^/$`: Portfolio clears the stack (the web nav bar's Portfolio link and the redirect after a Verkaufsvormerkung go back to the root, not onto a deeper stack).
- PDFs and CSV never reach the path configuration: `LinkPolicy` takes them first (`files.md`).
