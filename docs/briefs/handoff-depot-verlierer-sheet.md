Depot: Verlierer opens as a native sheet in the Depot-App (one path configuration rule)

Superseded 2026-11-26: the Main Operator dropped the sheet; Verlierer opens as a normal page (`docs/spec/path-configuration.md`).

Why: the Main Operator asked that the new "Verlierer" menu item open in a native modal in the Depot-App. The app decides that from the path configuration, and the copy the Depot serves at `GET /native/path_configuration/ios.json` replaces the app's bundled copy once the app is signed in. So without this change the app keeps pushing Verlierer like every other page. The app side (bundled copy, Done button) is grekko/depot-ios#2.

## Work

1. In `Native::PathConfigurationsController::IOS`, append a third rule, after `^/$` (later rules win the merge):
   ```json
   { "patterns": ["^/verlierer(\\?|$)"], "properties": { "context": "modal", "pull_to_refresh_enabled": false } }
   ```
   As Ruby: `{ patterns: [ "^/verlierer(\\?|$)" ], properties: { context: "modal", pull_to_refresh_enabled: false } }`.
   - `(\?|$)`, not `$`: Hotwire Native iOS matches path plus query string, and "1 Woche" is `/verlierer?zeitraum=woche`; it must stay in the sheet.
   - `pull_to_refresh_enabled: false`: pull to refresh fights the sheet's swipe-down.
2. Update the exact-JSON assertion in `test/integration/native_test.rb` ("the path configuration is the one the app bundles") with the third rule.

The served JSON must have the same rules in the same order as depot-ios `App/path-configuration.json`.

**Deploy timing:** the served rule applies to every installed build. TestFlight build 12 lacks the "Fertig" button (`showDoneButtonOnModals`), so there the sheet closes only by swipe-down or a nav link. The Main Operator decided on 2026-11-09: deploy now, without waiting for a new build.

## Checked on the app side

On the simulator against `bin/stub-server` (which serves the bundled copy): Verlierer opens as a sheet with a "Fertig" button; "Heute" / "1 Woche" replace inside the sheet (no back stack, thanks to the Depot's every-visit-replaces script); Trades from inside the sheet closes it and pushes Trades on the main stack; Portfolio closes it and clears the stack.

## Done when

A draft pull request in the Depot repo with the rule and the updated test, deployed to the NAS once the Main Operator merges it.
