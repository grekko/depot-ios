# Journey: Anmeldung and browsing the web UI

Persona: the Main Operator, on their iPhone or iPad with iOS 26 or later. Screens: the live pages of depot.grekko.de (Portfolio `/`, Charts `/charts`, Verlierer `/verlierer`, Trades `/trades`, Status `/status`, Übersicht `/uebersicht`, Wertpapiere `/wertpapiere`, Steuern & Gebühren `/steuern`), the Cloudflare Access login and the native Basic Auth sheet.

## Behaviour

The app opens on Portfolio in a Hotwire Native web view. The first time, the Anmeldung runs (ADR 0002): Cloudflare Access's one-time-PIN login inside the app, then a native sheet asking for the Depot's user and password. The sheet's answer goes to WebKit's Basic Auth challenge as a credential WebKit doesn't keep; the Depot answers with its `depot_auth` cookie (one year, renewed on each visit), which WebKit keeps in the web view's data store. The app never stores the password; iOS may offer to save it in Passwords. Every page and form works as in Safari. After the Anmeldung, the app asks for notification permission once and posts its Geräte-Token on every launch.

## States

- First launch: Access login page, then the Basic Auth sheet, then Portfolio.
- Signed in: the tab bar (the Depot's top navigation, today Portfolio, Charts, Losers; ADR 0007) with the first tab selected, the page's `<title>` as title and the ☰ button (ADR 0006). The Depot's own bar is hidden in the app. Every visit replaces the page in its tab (Depot ADR 0008), also a page the app opens itself (an App-Mitteilung, the asked-for page after the Access login), so there is no back button anywhere.
- Access session expired (730 h): the Access login shows again, then the app returns to the asked-for page; no Basic sheet while `depot_auth` is valid.
- `depot_auth` gone (Depot password or master key changed): the Basic sheet shows again.
- Wrong user or password: the sheet stays, with `login.failed`.
- Offline or server down: connection error screen with Erneut versuchen.
- Notifications denied: the app works as a browser; no prompt again.

## Acceptance criteria

- **AB-1** Given a fresh install, when the Main Operator opens the app, then the Access login (`grekko.cloudflareaccess.com`) shows inside the app, not in Safari; after the PIN, the Basic Auth sheet shows.
- **AB-2** Given the Basic Auth sheet, when they enter the right user and password and tap Anmelden, then the sheet closes, the page loads with the `depot_auth` cookie stored in `WKWebsiteDataStore.default()`, and Portfolio shows. The app stores nothing else of the login (no Keychain item of its own, no defaults key, credential persistence `.none`); its one defaults key is the tab list (AB-16).
- **AB-3** Given a wrong user or password (answer 401), then the sheet stays with `login.failed` and the fields keep the user, the password field is emptied.
- **AB-4** Given the Main Operator signed in, when they quit and reopen the app, then Portfolio shows with no login. A `CF_Authorization` cookie that arrived without an expiry is stored again with the `exp` of its JWT, so this holds after a quit.
- **AB-5** Given any page load that answers 401 with `WWW-Authenticate: Basic`, then the app shows the Basic Auth sheet, and after it reloads that page.
- **AB-6** Given Portfolio, when they tap a ☰ item or a link in the page, then that page replaces the current one in the same tab (Depot ADR 0008): no new screen, no back button, the title becomes the new page's `<title>` (centred on iPhone; on iPad at the bar's leading edge, since the tab bar takes its centre). Another Jahr, Depot or Zeitreise day on the same page keeps the scroll position.
- **AB-7** Given a form that redirects (Verkaufsvormerkung 💰/↩︎, Neu aufbauen, Upload), then the page updates in place (same URL: no new screen) and shows the flash notice; a spinner shows over the page while the submit runs.
- **AB-8** Given a link to another host (onvista, ING, also with `target="_blank"`), when tapped, then it opens in a Safari sheet inside the app (`SFSafariViewController`, not via a universal link into the site's own app); swiping it down or its close button (✕) returns to the same Depot page. `mailto:` and `tel:` open their system app (`UIApplication.open`).
- **AB-9** Given the first signed-in page after the Anmeldung, then the app asks for notification permission once (alert, sound); on Allow it registers for remote notifications and posts `POST /native/devices {apns_token, environment}` (JSON, lowercase hex) with the data store's cookies; on every later launch it posts again (upsert).
  - Edge: a first page that fails (Depot unreachable, a 500) is not a signed-in page: no prompt until a page has rendered.
- **AB-10** Given a native request whose answer is a redirect to Access, a 401, or a 200 that isn't the expected answer, then DepotKit classifies it as "needs login", never success, and the app retries after the next signed-in page load.
- **AB-11** Given no network, when the app opens, then the connection error screen shows `error.offline.title`, `error.offline.body` and `error.retry`, which reloads.
- **AB-12** Given a page, when they pull down, then it reloads.
- **AB-13** Given Portfolio on the phone, then the Verkaufsvormerkung swipe (row slides left to show 💰) and the Zeitreise date field work as in Safari (checked on the device).
- **AB-14** Given a Debug build with `baseURL` set in defaults, then the app uses that server; a Release build has no such code.
- **AB-15** Given a page, when they tap a link to another Depot page (Trades in the ☰, say), then the page, its title and the ☰ button stay on screen, with a spinner, until the next page has rendered; the screen never goes blank in between (ADR 0004).
- **AB-16** Given the app signed in, then a tab bar shows the links that are direct children of the Depot's `nav.main` (today Portfolio `/`, Charts `/charts`, Losers `/verlierer`), titled with the web's text, in the web's order, at the bottom on iPhone and at the top on iPad, no sidebar. Those three paths have their own SF Symbols, any other tab `doc.text`. Each tab keeps its own page: switching back shows it at once, where it was. A tab loads its page the first time it shows (ADR 0007).
  - A page with another list rebuilds the tab bar: a tab whose path stays keeps its page and stays selected; when the selected tab is gone, the first tab shows. A page without `nav.main` changes nothing.
  - The last list is stored: after a relaunch its tabs are there before the first page loads. A fresh install starts with today's three.
  - Limit: at most five top links on the iPhone (ADR 0007).
- **AB-17** Given a Depot page with its bar (`nav.main`), then the app's bar has a ☰ button (`menu.label`) listing the bar's `.menu-items` links in the Depot's order, without the tabs' pages (the top links that page shows), the page on screen ticked. A tap replaces the current tab's page (AB-6, AB-15); the links keep the Jahr the Depot put in them (Trades after Wertpapiere 2024 opens with `jahr=2024`). A page without `nav.main` has no ☰ button.
- **AB-18** Given a Prüfung with a problem (`nav.main .alert-dot`), then the ☰ button shows an orange dot (`menu.label.problems`) in every tab, and the item that carries the Depot's dot (Status) shows one too (`menu.item.problems`); orange, never red. A Status submit that sets or clears it updates the dot without leaving the page. A page that reloads itself (Portfolio every 60 s, `data-reload-in`) leaves an open ☰ open when nothing in it changed.
- **AB-19** Given a link in a page to a tab's page (a top navigation link's path: Portfolio from Trades, any query), when tapped in another tab, then the app switches to that tab; it keeps the tab's page if it is that page already, else that page replaces it.
- **AB-20** Given a ☰ item replaced a tab's page (Trades in the Charts tab), when they tap the selected tab again, then the tab's own page replaces it.
- **AB-21** Given the Access login takes over, then it replaces the whole tab bar; after it every tab starts fresh, at the asked-for page's tab. A Basic Auth answer in one tab covers every tab (one data store); challenges that arrive while the sheet is up (two tabs loading at once) get the same answer, with one sheet. An App-Mitteilung tapped while the Basic sheet is up waits for the answer, then opens (AM-3).
- **AB-22** Given any page in the app, then its user agent contains `Depot-App native-nav/1;`, and the Depot hides its own bar (`body.native-nav`, `docs/briefs/handoff-depot-native-nav.md`); the period subbar stays. Older builds don't send the token and keep the web bar.
- **AB-23** Given a page under `/exit-orders/` (path configuration, `path-configuration.md`), then it opens as a native sheet with the large detent over the page on screen, not as a push, and not in a tab: the tab matcher takes exact paths only. The sheet has no pull to refresh. Its first line is clear of its bar. A form inside it (Vorschau, the code) stays in the sheet; a request of up to 90 s (the Depot's Thruster) is waited for. A swipe down closes it. A link out of it to another page (Status, from a refused Vorschau) closes it and replaces the page in the tab, no back button (Hotwire would push it). „Fertig“ closes it and reloads the page behind, which stays on screen until the reload has rendered (no blank page). The code field's `one-time-code` and number pad are the web view's own.

## Kit tests

`DepotTab.list`, `stored` and `store` (the tabs from the page and across a relaunch: `AB-16`), `[DepotTab].tab(for:)` (which tab a page opens in: `AB-16`, `AB-19`, `AM-1`), `DepotTab.isOwnPage` and `DepotTab.isShown` (`AB-20`, `AB-19`), `DepotMenu` (the ☰ items from the page's message: `AB-17`, `AB-18`), `DepotMenus` (every tab's ☰, the dot from the newest page, which buttons change: `AB-17`, `AB-18`), `LinkPolicy` (Depot page in Hotwire; Access login in the app's own web view; PDF and CSV natively, `files.md`; other hosts outside), the Basic request builder (`AB-2`), the 401/Access/non-JSON classification (`AB-5`, `AB-10`) and the JWT `exp` reading (`AB-4`) are pure functions in DepotKit with unit tests.
