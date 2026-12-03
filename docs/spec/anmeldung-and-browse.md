# Journey: Anmeldung and browsing the web UI

Persona: the Main Operator, on their iPhone or iPad with iOS 26 or later. Screens: the live pages of depot.grekko.de (Portfolio `/`, Trades `/trades`, Status `/status`, Übersicht `/uebersicht`, Wertpapiere `/wertpapiere`, Steuern & Gebühren `/steuern`), the Cloudflare Access login and the native Basic Auth sheet.

## Behaviour

The app opens on Portfolio in a Hotwire Native web view. The first time, the Anmeldung runs (ADR 0002): Cloudflare Access's one-time-PIN login inside the app, then a native sheet asking for the Depot's user and password. The sheet's answer goes to WebKit's Basic Auth challenge as a credential WebKit doesn't keep; the Depot answers with its `depot_auth` cookie (one year, renewed on each visit), which WebKit keeps in the web view's data store. The app never stores the password; iOS may offer to save it in Passwords. Every page and form works as in Safari. After the Anmeldung, the app asks for notification permission once and posts its Geräte-Token on every launch.

## States

- First launch: Access login page, then the Basic Auth sheet, then Portfolio.
- Signed in: Portfolio, with the page's `<title>` as title. Every visit inside the Depot replaces the page on the same screen (Depot ADR 0008), so there is no back button; only a page the app opens itself (an App-Mitteilung, `AM-1`, unless it names the page already open, `AM-6`, or the asked-for page after the Access login) is pushed with one.
- Access session expired (730 h): the Access login shows again, then the app returns to the asked-for page; no Basic sheet while `depot_auth` is valid.
- `depot_auth` gone (Depot password or master key changed): the Basic sheet shows again.
- Wrong user or password: the sheet stays, with `login.failed`.
- Offline or server down: connection error screen with Erneut versuchen.
- Notifications denied: the app works as a browser; no prompt again.

## Acceptance criteria

- **AB-1** Given a fresh install, when the Main Operator opens the app, then the Access login (`grekko.cloudflareaccess.com`) shows inside the app, not in Safari; after the PIN, the Basic Auth sheet shows.
- **AB-2** Given the Basic Auth sheet, when they enter the right user and password and tap Anmelden, then the sheet closes, the page loads with the `depot_auth` cookie stored in `WKWebsiteDataStore.default()`, and Portfolio shows. The app stores nothing else (no Keychain item of its own, no defaults key, credential persistence `.none`).
- **AB-3** Given a wrong user or password (answer 401), then the sheet stays with `login.failed` and the fields keep the user, the password field is emptied.
- **AB-4** Given the Main Operator signed in, when they quit and reopen the app, then Portfolio shows with no login. A `CF_Authorization` cookie that arrived without an expiry is stored again with the `exp` of its JWT, so this holds after a quit.
- **AB-5** Given any page load that answers 401 with `WWW-Authenticate: Basic`, then the app shows the Basic Auth sheet, and after it reloads that page.
- **AB-6** Given Portfolio, when they tap Trades or a menu item, then that page replaces the current one on the same screen (Depot ADR 0008): no new screen, no back button, the title becomes the new page's `<title>`. Another Jahr, Depot or Zeitreise day on the same page keeps the scroll position.
- **AB-7** Given a form that redirects (Verkaufsvormerkung 💰/↩︎, Neu aufbauen, Upload), then the page updates in place (same URL: no new screen) and shows the flash notice; a spinner shows over the page while the submit runs.
- **AB-8** Given a link to another host (onvista, ING, also with `target="_blank"`), when tapped, then it opens in a Safari sheet inside the app (`SFSafariViewController`, not via a universal link into the site's own app); swiping it down or its close button (✕) returns to the same Depot page. `mailto:` and `tel:` open their system app (`UIApplication.open`).
- **AB-9** Given the first signed-in page after the Anmeldung, then the app asks for notification permission once (alert, sound); on Allow it registers for remote notifications and posts `POST /native/devices {apns_token, environment}` (JSON, lowercase hex) with the data store's cookies; on every later launch it posts again (upsert).
- **AB-10** Given a native request whose answer is a redirect to Access, a 401, or a 200 that isn't the expected answer, then DepotKit classifies it as "needs login", never success, and the app retries after the next signed-in page load.
- **AB-11** Given no network, when the app opens, then the connection error screen shows `error.offline.title`, `error.offline.body` and `error.retry`, which reloads.
- **AB-12** Given a page, when they pull down, then it reloads.
- **AB-13** Given Portfolio on the phone, then the Verkaufsvormerkung swipe (row slides left to show 💰) and the Zeitreise date field work as in Safari (checked on the device).
- **AB-14** Given a Debug build with `baseURL` set in defaults, then the app uses that server; a Release build has no such code.
- **AB-15** Given a page, when they tap a link to another Depot page (Trades in the web nav, say), then the page and its title stay on screen, with a spinner, until the next page has rendered; the screen never goes blank in between (ADR 0004).

## Kit tests

`LinkPolicy` (Depot page in Hotwire; Access login in the app's own web view; PDF and CSV natively, `files.md`; other hosts outside), the Basic request builder (`AB-2`), the 401/Access/non-JSON classification (`AB-5`, `AB-10`) and the JWT `exp` reading (`AB-4`) are pure functions in DepotKit with unit tests.
