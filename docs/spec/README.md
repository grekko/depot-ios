# Specification: Depot-App v1

Stage 5 of the `ios-app-pipeline` Blueprint. Design System, Journeys, Mockups and Audit are skipped (`docs/plan.md`): the app shows the existing Depot web UI, so the "screens" below are live pages of depot.grekko.de and the only Persona is the Main Operator. There are no Mockups, so the Journey specs have no "Mockup deltas".

| Journey | File | Prefix |
|---|---|---|
| Anmeldung and browsing the web UI | `anmeldung-and-browse.md` | `AB` |
| Open an App-Mitteilung | `app-mitteilung.md` | `AM` |
| Open a PDF or the CSV export | `files.md` | `DF` |
| The Positionen-Widget on the Home Screen | `widget.md` | `PW` |
| The Limitnähe Live Activity and its Start-Token | `limitnaehe.md` | `LN` |

The server side is the contract in `docs/briefs/handoff-depot-native.md` (Handoff to "Depot"), plus `path-configuration.md`. Until it is live, the app is checked against `bin/stub-server`.

## Decisions

The plan's 16 decisions (`docs/plan.md`) and ADRs 0001–0003 apply. On top:

1. **Hotwire Native iOS, latest release via SPM** (checked at the start of Implementation on GitHub `hotwired/hotwire-native-ios`).
2. **Targets:** one app target `de.grekko.depot-ios` (display name "Depot"), `TARGETED_DEVICE_FAMILY 1,2` since 2026-12-03 (ADR 0005: fills the iPad screen in all four orientations; the iPad's Multitasking setting decides between fullscreen and a window). The Positionen-Widget is `1,2` too. No extension in v1; since 2026-11-10 one WidgetKit extension `de.grekko.depot-ios.Positionen`, the Positionen-Widget (`widget.md`).
3. **`Packages/DepotKit`** holds everything that is not UIKit/WebKit glue: `LinkPolicy` (where a URL opens), `DepotTab` (the tabs read from the page, and which tab a page opens in: its web tab, else ☰), `TabPreloader` (which web tabs to preload one at a time after sign-in), `DepotMenu` and `DepotMenus` (the ☰ items read from the page, the list for the page on screen), push payload parsing, response classification for native requests, the Basic Auth request builder, cookie expiry from the `CF_Authorization` JWT. `swift test` runs it on macOS.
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
4. **The web page's own nav bar** is replaced in the app since 2026-12-03 (ADR 0006): a native tab bar with the web bar's links (today Portfolio, Charts, Losers; ADR 0007), then a ☰ tab under which every other page shows, its list read from the page (ADR 0008, AB-16 to AB-22). The Depot hides its bar only for the app's user agent token (`docs/briefs/handoff-depot-native-nav.md`). Until 2026-12-03 the web bar stayed under the native bar with the page title.
5. **Other sites:** links to other hosts open in a Safari sheet inside the app (`SFSafariViewController`, AB-8); the Main Operator asked to stay in the app (2026-11-26). The Access login's own outside links (Cloudflare's footer) still open in Safari: no share links live there, and the login screen is the window's root, so leaving it for Safari loses nothing.

## Copy awaiting approval

| Key | Text | Where |
|---|---|---|
| App display name | Depot | Home Screen |
| `login.title` | Bei Depot anmelden | Basic Auth sheet title |
| `login.user` | Benutzer | Field label |
| `login.password` | Passwort | Field label |
| `login.submit` | Anmelden | Button |
| `login.failed` | Benutzer oder Passwort stimmt nicht. | Under the fields after a 401 |
| `error.offline.title` | Depot nicht erreichbar | Connection error screen |
| `error.offline.body` | Prüfe die Verbindung und versuch es noch einmal. | Connection error screen |
| `error.retry` | Erneut versuchen | Connection error screen |
| `file.failed` | Datei konnte nicht geladen werden. | Alert when a PDF or CSV download fails |
| `widget.name` | Positionen | Widget gallery, Widget bearbeiten |
| `widget.description` | Die wertvollsten Positionen und wie weit sie im Plus oder Minus sind. | Widget gallery, Widget bearbeiten |
| `widget.key` | Schlüssel | Widget bearbeiten, the token field |
| `widget.needsKey` | Schlüssel fehlt oder falsch | Widget, no or wrong Schlüssel |
| `widget.needsKey.detail` | Lange drücken › Widget bearbeiten | Widget, under it |
| `widget.offline` | Depot nicht erreichbar | Widget, offline and no earlier answer |
| `widget.offline.detail` | Neuer Versuch in 15 Minuten | Widget, under it |
| `widget.empty` | Keine Positionen | Widget, the Depot sends none |
| (missing value) | – | Widget, the en dash as the Depot's `Fmt` (Depot ADR 0015 rule 7) |
| `limitnaehe.near` | %@ bis Limit | Limitnähe, the headline while near (%@ is the distance with its sign: „−0,4 % bis Limit“) |
| `limitnaehe.reached` | Limit erreicht | Limitnähe, the headline when the Kurs reached the limit (never „verkauft“) |
| `limitnaehe.orderGone` | Verkaufsorder nicht mehr offen | Limitnähe, the headline after the end |
| `limitnaehe.stale` | Kurs von %@, veraltet | Limitnähe, the headline when the system marks it stale (%@ is the time of the Kurs: „Kurs von 14:32, veraltet“) |
| `limitnaehe.price` / `limitnaehe.limit` | Kurs / Limit | Limitnähe, the labels of the two figures; „Limit“ also names the bar's right end |
| `limitnaehe.reached.compact` / `.stale.compact` / `.orderGone.compact` | erreicht / veraltet / beendet | Limitnähe, the compact Dynamic Island's right side in place of the distance |

## Approved during Implementation

Specification approved 2026-11-08 as written, with its defaulted questions and copy ("approve spec").

Copy approved 2026-11-15 (Main Operator: "yes approve both"):

| Key | Text | Where |
|---|---|---|
| `widget.stale` | %@ · nicht aktualisiert | Widget footer, medium, offline (%@ is the last answer's time, with the date when not today: "13.11. 17:04") |
| `widget.stale.small` | nicht aktualisiert | Widget footer, small, offline: a line of its own above time and total |

Copy approved 2026-12-03 with the native tab bar and ☰ menu (ADR 0006; screenshots approved the same day; the three `tab.*` strings are gone since ADR 0007, the tab titles are the web's):

| Key | Text | Where |
|---|---|---|
| `menu.label` | Menü | Title of the ☰ tab (AB-16, AB-20; ADR 0008) |
| `menu.label.problems` | Menü, Probleme | VoiceOver label of the ☰ tab with the orange dot, iPhone (AB-18) |
| `menu.item.problems` | %@, Probleme | VoiceOver label of the ☰ list's item with the dot (%@ is its title from the Depot: "Status, Probleme") |
