# Path configuration

Served by the Depot at `GET /native/path_configuration/ios.json` (from a controller), with a bundled copy `App/path-configuration.json` as fallback. Both must stay equal. Compare them with `bin/check-path-configuration <response.json>`; the command compares the full JSON object, including settings, and reports the first field or rule index that differs. Run it when reviewing a change to either copy. Its `--self-test` uses synthetic responses and makes no network requests. DepotKit tests also check the bundled rules.

```json
{ "settings": {},
  "rules": [
    { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } },
    { "patterns": ["/exit-orders/.*"], "properties": { "context": "modal", "pull_to_refresh_enabled": false } } ] }
```

- `.*`: every page opens in the default context with pull to refresh.
- `/exit-orders/.*`: the Exit Order pages (Depot ADR 0027: the slider, Vorschau, the code) are a native sheet over the page it was opened from, without pull to refresh, which would fight the swipe down and could send a form again. Later rules win. The Main Operator chose a sheet over a web popover on 2026-12-04; it is `AB-23`. The Depot serves the same rule: the live app reads the server's. A build without the router change of AB-23 (merged into `main` as 9c036ac, "Merge branch 'worktree-depot-app-show-depot-s-exit-7613'") opens the sheet from the ☰ navigator given that rule, and closing it leaves a blank Menü. So the Depot may serve the rule only once a build containing 9c036ac is installed on every device.
- No `clear_all` rule for `^/$`: since Depot ADR 0008 every Turbo visit uses action `replace`, so each tab (ADR 0006) holds one screen, whose root is the page last open in it. `clear_all` popped to that root and refreshed it, so tapping Portfolio on Trades reloaded Trades. Portfolio is a plain replace visit like every other page.
- Verlierer has no modal rule: it opens like Dividenden and every other page, a replace visit with the bar (Main Operator, 2026-11-26; it was a sheet before). Since ADR 0006 it is the Verlierer tab's own page.
- PDFs and CSV never reach the path configuration: `LinkPolicy` takes them first (`files.md`).

## Coordinating a server change

Before rollout, compare a saved candidate response from the Depot with the intended Depot iOS checkout:

```sh
bin/check-path-configuration tmp/depot-path-configuration.json
```

The Orchestrator reads `https://depot.grekko.de/native/path_configuration/ios.json` in an already signed-in browser and saves its response body as `tmp/depot-path-configuration.json` in the Depot iOS Home checkout. This read-only check happens after the coordinated rollout. If Home is ahead of the installed build, extract that build's bundled rules with `git show <build-commit>:App/path-configuration.json > tmp/installed-path-configuration.json` and pass `--bundle tmp/installed-path-configuration.json`. Record the match or differing rule in the Handoff. Keep the existing app-first order whenever a server rule needs a newer build: install the supporting build on every device before publishing that rule.
