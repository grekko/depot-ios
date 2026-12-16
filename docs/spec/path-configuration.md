# Path configuration

The Depot serves `GET /native/path_configuration/ios.json` from a controller; `App/path-configuration.json` is the fallback bundle. Compare the copies with `bin/check-path-configuration` (see Coordinating a server change).

```json
{ "settings": {},
  "rules": [
    { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } },
    { "patterns": ["/exit-orders/.*"], "properties": { "context": "modal", "pull_to_refresh_enabled": false } },
    { "patterns": ["/session/new$"], "properties": { "presentation": "replace_root" } } ] }
```

- `.*`: every page opens in the default context with pull to refresh.
- `/exit-orders/.*`: the Exit Order pages (Depot ADR 0027: the slider, Vorschau, the code) are a native sheet over the page it was opened from, without pull to refresh, which would fight the swipe down and could send a form again. Later rules win. The Main Operator chose a sheet over a web popover on 2026-12-04; it is `AB-23`. The Depot serves the same rule: the live app reads the server's. A build without the router change of AB-23 (merged into `main` as 9c036ac, "Merge branch 'worktree-depot-app-show-depot-s-exit-7613'") opens the sheet from the ☰ navigator given that rule, and closing it leaves a blank Menü. So the Depot may serve the rule only once a build containing 9c036ac is installed on every device.
- No `clear_all` rule for `^/$`: since Depot ADR 0008 every Turbo visit uses action `replace`, so each tab (ADR 0006) holds one screen, whose root is the page last open in it. `clear_all` popped to that root and refreshed it, so tapping Portfolio on Trades reloaded Trades. Portfolio is a plain replace visit like every other page.
- Verlierer has no modal rule: it opens like Dividenden and every other page, a replace visit with the bar (Main Operator, 2026-11-26; it was a sheet before). Since ADR 0006 it is the Verlierer tab's own page.
- `/session/new$`: the Depot's own login page (Depot ADR 0032) replaces the root in a plain Hotwire app. This app never shows it in Hotwire (the login screen takes it, ADR 0011), so the rule is inert here; it is bundled so the copies stay equal.
- PDFs and CSV never reach the path configuration: `LinkPolicy` takes them first (`files.md`).

## Coordinating a server change

### Before rollout

Get the candidate response from the Depot change itself, either from its local test server or by printing the controller's read-only configuration constant:

```sh
cd ~/scm/grekko.depot && bin/rails runner 'puts Native::PathConfigurationsController::IOS.to_json' > ~/scm/depot-ios/tmp/depot-path-configuration.json
cd ~/scm/depot-ios
bin/check-path-configuration tmp/depot-path-configuration.json
```

Run the check from the intended Depot iOS checkout. Resolve any difference during the handoff. Keep the app-first order whenever a server rule needs a newer build: install the supporting build on every device before publishing that rule.

### After rollout

The Orchestrator reads `https://depot.grekko.de/native/path_configuration/ios.json` in an already signed-in browser and saves its response body as `tmp/depot-path-configuration.json` in the Depot iOS Home checkout. Run `bin/check-path-configuration tmp/depot-path-configuration.json` there and record the match or differing rule in the Handoff. If Home is ahead of the installed build, extract that build's bundled rules with `git show <build-commit>:App/path-configuration.json > tmp/installed-path-configuration.json` and pass `--bundle tmp/installed-path-configuration.json`.
