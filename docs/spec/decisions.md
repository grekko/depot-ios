# Specification decisions: Depot-App v1

Part of `docs/spec/README.md`.

Specification approved 2026-11-08 as written, with its defaulted questions and copy ("approve spec").

## Decisions

The plan's 16 decisions (`docs/plan.md`) and ADRs 0001–0003 apply. On top:

1. **Hotwire Native iOS, latest release via SPM** (checked at the start of Implementation on GitHub `hotwired/hotwire-native-ios`).
2. **Targets:** one app target `de.grekko.depot-ios` (display name "Depot"), `TARGETED_DEVICE_FAMILY 1,2` since 2026-12-03 (ADR 0005: fills the iPad screen in all four orientations; the iPad's Multitasking setting decides between fullscreen and a window). The Positionen-Widget is `1,2` too. No extension in v1; since 2026-11-10 one WidgetKit extension `de.grekko.depot-ios.Positionen`, the Positionen-Widget (`widget.md`).
3. **`Packages/DepotKit`** holds everything that is not UIKit/WebKit glue: `LinkPolicy` (where a URL opens), `DepotTab` (the tabs read from the page, and which tab a page opens in: its tab, else the Menü-Sheet), `TabPreloader` (which web tabs to preload one at a time after sign-in), `DepotMenu` and `DepotMenus` (the ☰ items read from the page, the Menü on the Status tab from the Status page's menu or the newest), `ProposalRoute` and `PageRoute` (where a proposed visit and a page the app opens go, and what closes first), push payload parsing, response classification for native requests, the Basic Auth request builder, cookie expiry from the `CF_Authorization` JWT. `swift test` runs it on macOS.
4. **Cookies for native requests** come from `WKWebsiteDataStore.default().httpCookieStore`, as Command Center iOS (its ADR 0004).
5. **Environment:** Debug registers `sandbox`, Release `production` (`aps-environment` entitlement per configuration).
6. **Debug only:** base URL from `defaults write de.grekko.depot-ios baseURL …` (a launch argument is lost on a notification launch), and `bin/stub-server` (Python stdlib) playing depot.grekko.de with Turbo pages, Access, Basic Auth, `/native/*`, a PDF and a CSV. Pushes on the simulator via `xcrun simctl push` from `docs/spec/payloads/`.
7. **Build number** `git rev-list --count HEAD`, version 1.0; `ITSAppUsesNonExemptEncryption NO`.
8. **App icon:** `App/AppIcon.icon` (Icon Composer format, Liquid Glass): blue gradient, four candlesticks behind a white sparkline with an end dot; iOS renders light, dark and tinted from its layers. Replaces the Depot's red-dot `icon.png` (2026-11-08, the Main Operator asked for it).
9. **No analytics, no crash reporting** beyond TestFlight's.

## Open questions, defaulted to the recommendation

1. **Ask for notifications when?** Right after the Anmeldung, on the first signed-in page. Default: yes.
2. **Badge on the app icon** (e.g. red Prüfungen)? Not in v1.
3. **App-Mitteilungen while the app is open:** shown as banners all the same.
4. **The web page's own nav bar** is replaced in the app since 2026-12-03 (ADR 0006): a native tab bar with the web bar's links (today Portfolio, Charts, Losers; ADR 0007), then a Status tab whose ☰ button opens the Menü read from the page; every other page shows in the Menü-Sheet over the current tab (ADR 0010, AB-16 to AB-22). The Depot hides its bar only for the app's user agent token (`docs/briefs/handoff-depot-native-nav.md`). Until 2026-12-03 the web bar stayed under the native bar with the page title.
5. **Other sites:** links to other hosts open in a Safari sheet inside the app (`SFSafariViewController`, AB-8); the Main Operator asked to stay in the app (2026-11-26). The Access login's own outside links (Cloudflare's footer) still open in Safari: no share links live there, and the login screen is the window's root, so leaving it for Safari loses nothing.
