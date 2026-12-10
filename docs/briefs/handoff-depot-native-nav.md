Depot: hide the web bar in the Depot-App, which now has native tabs and a ☰ menu

*(Since depot-ios ADR 0010 the native ☰ tab is gone: Status is the last tab, and the ☰ items are a menu on the Status tab that opens them in a sheet. Nothing changes for the Depot: the app still reads `nav.main` and the token below.)*

Why: in the Depot-App every page shows two bars at the top, the app's with the page title and the Depot's `nav.main` right under it. The app now has a native tab bar and a native ☰ tab, both read from the page's `nav.main` (depot-ios ADR 0006, 0007 and 0008, approved by the Main Operator on 2026-12-03). In the app the web bar is a duplicate; hiding it lets the content start higher. A plain browser keeps the bar exactly as it is.

**Deploy only after the depot-ios build with the native navigation is on TestFlight** (the Orchestrator sends this Handoff then). Older builds don't send the token below, so they keep the web bar either way.

## Work

1. **Detect the app.** The new app's user agent contains `Depot-App native-nav/1;` (Hotwire Native puts it in front of "Hotwire Native iOS; Turbo Native iOS; …"). Match on `Depot-App native-nav/` (any version), e.g. a helper `native_nav? = request.user_agent.to_s.include?("Depot-App native-nav/")`. Don't use `hotwire_native_app?` alone: older TestFlight builds are Hotwire Native too and have no other navigation.
2. **Hide the bar, keep it in the DOM.** In `layouts/application.html.slim`, add the class `native-nav` to `body` when `native_nav?`, next to `page-<controller>`. In `application.css`: `body.native-nav nav.main { display: none; }`. That hides the brand, the three links and the ☰ (`details.menu`) together. Keep the markup: the app reads it.
3. **Keep `.subbar`** (Jahr, Monat, Zeitreise) visible and unchanged; check that `header.top` leaves no empty band above it in the app.
4. **Amend Depot ADR 0008** ("A sheet has no bar" says "every page in the app has the bar"): in the app, since depot-ios ADR 0006, no page shows the bar; the app shows native tabs and a ☰ menu read from the bar's markup, which stays in the DOM, hidden by `body.native-nav`.

## Contract the app reads (keep it, or change the app first)

- `nav.main .menu-items a`, in DOM order: one ☰ item each. Title: the link's `textContent`, trimmed (the `.alert-dot` span adds no text). URL: its `href`, an absolute same-origin URL after the browser resolves it; Trades, Wertpapiere and Steuern keep their `jahr` from `jahr_param`.
- `.active` on the link of the page shown: the ☰ item gets a checkmark.
- `.alert-dot` inside a `.menu-items` link (Status): that item gets the orange dot. Any `.alert-dot` inside `nav.main` (the summary's or Status's): the ☰ tab gets it.
- `nav.main > a` (the links that are direct children of `nav.main`; today Portfolio, Charts, Losers), in DOM order: one tab each. Title: the link's `textContent`, trimmed. Path: its `href`, an absolute same-origin URL after the browser resolves it; the query doesn't count. A `.menu-items` link to a tab's path is left out of the app's ☰, and the app sends a link to one of these paths to its tab; a link to any other Depot page opens under the app's ☰ tab (ADR 0008). Nothing new to build for this. `/`, `/charts` and `/verlierer` have their own tab symbols in the app; any other tab gets a neutral one.
- At most four `nav.main > a` links: the app's ☰ tab takes the fifth place, and with more the iPhone puts ☰ and the later tabs behind iOS's "Mehr" (depot-ios ADR 0008).
- The script runs on `turbo:load` and `turbo:morph`, so a Status submit that morphs the page updates the dot without a visit, and a changed top navigation changes the app's tabs.

## Test

A request test (e.g. in `test/integration/native_test.rb`):

- With `User-Agent: … Depot-App native-nav/1; Hotwire Native iOS; Turbo Native iOS;` on `/`: `body.native-nav` is present, and `nav.main .menu-items a` lists Trades (`href` with `jahr=`), Dividenden, Status, Wertpapiere, Steuern & Gebühren; on `/status`, the Status link has `.active`.
- With a problem (a failing Prüfung), `nav.main .alert-dot` is present, also inside the Status link.
- Without the token (a browser, and `Hotwire Native iOS; Turbo Native iOS;` alone): no `native-nav` class, the bar as before.
- `nav.main > a` lists Portfolio, Charts, Losers with the routes `/`, `/charts`, `/verlierer`.

## Checked on the app side

On the iPhone 17 and iPad Pro 11-inch simulators against depot-ios `bin/stub-server`, which renders the Depot's `nav.main` markup and hides it for the token: the bar is hidden, the ☰ lists the menu items with the active one ticked and the Jahr kept, the dot follows a Status submit, links to `/` switch to the Portfolio tab.

## Done when

A pull request in the Depot repo with the layout class, the CSS, the request test and the ADR 0008 amendment, deployed to the NAS once the Main Operator merges it. Then the Main Operator runs depot-ios `docs/spec/manual-checks.md` check 22 on the iPhone and iPad.
