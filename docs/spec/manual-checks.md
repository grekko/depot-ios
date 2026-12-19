# Manual checks on the iPhone and the iPad

What the simulator against `bin/stub-server` could not prove. A check passed on the simulator is not passed on a device.

Install the newest build in TestFlight on both devices: it includes every feature below. Before a check, look at the installed build number in TestFlight on that device: one left on an older build lacks the features and fails their checks. Every Depot server prerequisite below is live on the NAS (`depot.grekko.de`). Superseded v1 checks were removed and leave gaps in the numbers on purpose so citations stay stable.

## Open

Ordered so you can work through the sign-in first, then the in-app checks, then the iPad, the Positionen-Widget (ending with the overnight check) and finally the Limitnähe test run from the NAS.

### Check 27. Sign in on the Depot's own login page (AB-1 to AB-5, AB-9, AB-21, AM-3, ADR 0011)

- **Device:** iPhone and iPad.
- **First build:** 1.0 (278), the first with the login screen (1.0 (247) asks in every tab).
- **Depot:** its own login page live (Depot ADR 0032) and Cloudflare Access gone from depot.grekko.de (2026-12-16), both live.
- **Why open:** Checked on the simulator against `bin/stub-server` only (`docs/spec/anmeldung-and-browse.md`); AutoFill needs the device.
- **Before:** Put the Depot's password where the phone's AutoFill finds it, for `depot.grekko.de` (1Password or iCloud Keychain; `todo.md`).
- **Steps:** Install the new TestFlight build over the old one (or delete the app first). Open it: the Depot's login page fills the screen, no tab bar and no notification prompt before you have signed in. Tap the e-mail field: AutoFill offers the saved login; fill it and sign in. Portfolio opens in the tab bar, then the notification prompt: tap Allow. Switch to Charts, Losers and Status: none of them shows the login page. Type a wrong password once: the login page stays, with the Depot's message. Swipe the app away and open it again: Portfolio, no login. Then tap an App-Mitteilung (a Sync, or Kursalarm): its page opens in its tab.
- **iPad:** Delete Depot first, then run the same steps up to the relaunch (tabs at the top). Also, on Status tap ☰ › Dividenden: it opens in the sheet, signed in, without a second login.

### Check 22. Native tab bar, Status tab and Menü-Sheet (AB-16 to AB-22, AM-1)

- **Device:** iPhone and iPad.
- **First build:** 1.0 (152) for the native tab bar, 1.0 (177) for ☰ as the last tab, 1.0 (194) for background tab preloading (fixes through 1.0 (216)), the first build after this branch's merge for the Status tab and the Menü-Sheet (ADR 0010).
- **Depot:** Web bar hidden for `Depot-App native-nav/` (`docs/briefs/handoff-depot-native-nav.md`), live on the NAS (`bfc38b0`).
- **Why open:** Checked on simulators only (`docs/spec/anmeldung-and-browse.md`).
- **Steps:** Open the app on iPhone and iPad: no web bar under the app's bar, the Jahr line right under it; tabs Portfolio, Charts, Losers, as in the web bar, then Status (iPhone at the bottom, iPad at the top). Switch tabs and back: each tab shows its page where you left it. Tap Status: the Status page, a ☰ button at the top right; Portfolio, Charts and Losers have none. Tap ☰: a menu with Trades, Dividenden, Wertpapiere, Steuern & Gebühren and the rest, no Status. Pick Trades: Trades opens in a sheet over Status, with ✕ at the top right and no back button; Status stays highlighted behind it. Swipe it down: Status as it was. ☰ › Wertpapiere, tap ✕: closed. In Portfolio, tap a share: it opens in the sheet over Portfolio; its "← Portfolio" closes the sheet and lands in Portfolio at the row. Jahr or Zeitreise in Portfolio stays in Portfolio. In the sheet, tap a PDF or the CSV export: the preview opens over the sheet; close it: the sheet again. After a red Prüfung (or with one open): an orange dot on the Status tab (VoiceOver on the iPhone: „Status, Probleme“); once all are green again, the dot goes after the next page. Tap an App-Mitteilung: a Kursalarm opens Portfolio in the Portfolio tab, a Sync the Status tab, no back button; with the sheet open, both close it.

### Check 18. Sync from the app and Analysten (AM-6, AM-1)

- **Device:** iPhone (or iPad).
- **First build:** 1.0 (177) for ☰ routing, the first build after this branch's merge for the Status tab (ADR 0010).
- **Depot:** Sync on the NAS (Depot ADR 0022), live on the NAS.
- **Why open:** No pass recorded on a device.
- **Steps:** On Status, tap „Sync“: a spinner, then „Sync läuft seit …“ updating every few seconds with no white flash, no stacked screens, no back button. When „Freigabe in der Scalable-App ausstehend“ shows, switch to the Scalable app, approve and come back: within seconds Status shows the next step. When the run ends and it changed something (a Sync with nothing new sends none), an App-Mitteilung arrives; tap it: Status reloads in place (AM-6). An App-Mitteilung „Analysten“, when one comes: its tap opens the Wertpapier page (one security) or Wertpapiere in the Menü-Sheet over the current tab, no back button.

### Check 10. App-Mitteilung from closed app on iPhone (AM-3)

- **Device:** iPhone.
- **First build:** 1.0 (152) for ADR 0006, 1.0 (177) for ☰ routing, 1.0 (194) for preloading.
- **Depot:** App-Mitteilungen from the NAS, live on the NAS.
- **Why open:** Cold-start routing was rewritten by ADRs 0006, 0008 and 0009.
- **Previous pass:** 2026-11-12 on build 1.0 (43) (test App-Mitteilung from the Depot's `bin/push --test-notice`).
- **Steps:** Swipe the app away, send one (`docker exec depot bin/rails app_mitteilung:test` on the NAS), tap it on the Lock Screen: the app opens on Status.

### Check 26. Exit Order sheet and 1Password one-time code (AB-23)

- **Device:** iPhone.
- **First build:** 1.0 (182) for the Exit Order sheet, 1.0 (198) for `webcredentials:depot.grekko.de`.
- **Depot:** Exit Order pages (`ce8b357`) and `/.well-known/apple-app-site-association` (`fb591f7`, Depot ADR 0029), live on the NAS. Apple's CDN (`curl -sI https://app-site-association.cdn-apple.com/a/v1/depot.grekko.de`) returned 200 on 2026-12-05. The phone test is described in grekko.depot `docs/research/1password-one-time-codes-state.md` (“The phone test”).
- **Why open:** No pass recorded on the iPhone.
- **Steps:** (1) On the iPhone, check Settings › General › AutoFill & Passwords › AutoFill Passwords and Passkeys on with 1Password enabled, and that the 1Password Login item carrying the TOTP is linked to `depot.grekko.de` (or has `https://depot.grekko.de` as a website). (2) Delete the app and install the latest TestFlight build fresh (216 or later), so iOS fetches the AASA again (Apple only documents the fetch at install). (3) Safety first: iOS may submit the form by itself after filling the code, which could place a real Exit Order. Never tap „Order aufgeben“ in this test. Open the preview on a row without 🔒 at +20 %, then wait at least 2 minutes after the validity time shown on the page, without reloading the page. Why: the page shows minutes while Depot compares seconds, and the phone and NAS clocks can differ; Depot refuses an expired order before it checks the code and before `sc` runs (`app/models/exit_order.rb:103` in grekko.depot), so a form that submits itself places no order. If iOS submits by itself, „✕ Verworfen: abgelaufen“ confirms no order was sent. (4) Only then tap the code field and test two ways, reporting each separately: (A) the suggestion above the keyboard; (B) „Automatisch ausfüllen“ › 1Password › pick the item. Either way the one-time code should fill the field without leaving the app. Also list the choices the AutoFill menu shows.
- **Sheet flow (separate part, real Exit Order):** Open an Exit Order from Portfolio (🎯) and go through Vorschau, code step and result: „Fertig“ reloads Portfolio, or „Zu Status“ closes into the Status tab (since ADR 0010). „Fertig“ only appears for a submitted order (grekko.depot `app/views/exit_orders/show.html.slim:60-74`), so this part places a real order and is not part of the expired-preview test above.

### Check 19. iPad fullscreen and windowed mode (ADR 0005)

- **Device:** iPad.
- **First build:** 1.0 (152).
- **Depot:** No Depot change needed.
- **Why open:** No pass recorded on the iPad.
- **Steps:** On the iPad, open Depot: with Settings › Multitasking & Gestures › Full Screen Apps it fills the screen in portrait and landscape. With Windowed Apps it opens in a window: the rightmost of the three window buttons › Fill makes it full size, and it opens that size next time.

### Check 20. iPad App-Mitteilung from closed app

- **Device:** iPad.
- **First build:** 1.0 (152).
- **Depot:** App-Mitteilungen from the NAS, live on the NAS.
- **Why open:** No pass recorded on the iPad.
- **Steps:** With the app closed on the iPad, tap an App-Mitteilung: the app opens on its page.

### Check 21. iPad Positionen-Widget

- **Device:** iPad.
- **First build:** 1.0 (152).
- **Depot:** Widget-API, live on the NAS.
- **Why open:** No pass recorded on the iPad.
- **Steps:** On the iPad Home Screen, add the Positionen-Widget: only the medium size is offered; with the Schlüssel set on Widget-Zugang it shows the positions.

### Check 13. Small Positionen-Widget (PW-1, PW-4, PW-7, PW-8, PW-9)

- **Device:** iPhone.
- **First build:** 1.0 (189) for the PW-9 small layout change.
- **Depot:** Widget-API, live on the NAS.
- **Why open:** Open again after the small widget's layout changed on 2026-12-04 (`71e0505`, PW-9) after the last pass on build 1.0 (86).
- **Previous passes:** 2026-11-11 on build 1.0 (43) (old "/ 2 % 🔒" form; cyan/orange colours liked); 2026-11-13 on build 1.0 (74) (old "/ 2 % 🔒" form; lock readable); 2026-11-13 on build 1.0 (86).
- **Steps:** On the Home Screen, long-press › Bearbeiten › Widget hinzufügen › Depot › Positionen, add the small one. It shows "Zugang fehlt". Tap it: Widget-Zugang opens. On the Mac, Terminal.app: `security find-generic-password -s depot-widget-api-token -w | pbcopy`; on the iPhone tap Einsetzen, then on the Mac `pbcopy </dev/null`; close the sheet: the top 5 positions show, one line each with nothing wrapped, a security held in both depots as two rows with the same ticker and no "SC" / "ING", the same whole-euro figures and percents as the Depot's Portfolio tab, a Scalable position with an open sell order as "+1,3 %" and "2,0 % 🔒" right-aligned in its own column, no "/", no figure smaller than 10 pt, a missing one as "–" (PW-4, PW-8, PW-9). Tap it: the Depot-App opens.

### Check 14. Medium Positionen-Widget (PW-1)

- **Device:** iPhone.
- **First build:** 1.0 (189).
- **Depot:** Widget-API, live on the NAS.
- **Why open:** Open again because `Positionen/PositionenWidget.swift` changed on 2026-12-04 (`71e0505`, PW-9) after the last pass on build 1.0 (86).
- **Previous passes:** 2026-11-11 on build 1.0 (43) (before the bigger footer); 2026-11-13 on build 1.0 (81) (bigger total reads well); 2026-11-13 on build 1.0 (86).
- **Steps:** Add a medium one too (or long-press › the medium size): the top 5, one line each; a lock reads "2,0 % 🔒" in its own column, with no "/"; below them the summed result as a big cyan or orange figure (e.g. "+1.228 €") and the time in readable grey, nothing cut or overlapping the rows.

### Check 15. Positionen-Widget offline and overnight date (PW-3, PW-10)

- **Device:** iPhone.
- **First build:** 1.0 (98).
- **Depot:** Widget-API, live on the NAS.
- **Why open:** The date after a night offline has not been checked yet.
- **Previous passes:** 2026-11-11 on build 1.0 (43) (before small's own stale line and PW-10); 2026-11-15 on build 1.0 (98) (all except the date after a night offline).
- **Steps:** With a small and a medium widget: Airplane mode on, wait for the next refresh (or put a wrong Schlüssel on Widget-Zugang and the right one again): the positions stay; medium's footer reads "17:04 · nicht aktualisiert" next to its total, small shows "nicht aktualisiert" in yellow above "17:04" and the total, nothing cut. Leave Airplane mode on overnight: next morning both show the date, "13.11. 17:04". Airplane mode off: the next refresh drops "nicht aktualisiert" and, when the Depot answered today, the date.

### Check 23. Limitnähe Start-Token registration and refresh (LN-7)

- **Device:** iPhone and iPad.
- **First build:** 1.0 (171).
- **Depot:** Limitnähe server stage (Depot ADR 0025, `4569914`, plus `06a254d` for the 30-minute schedule) and App ID broadcast capability, both live on the NAS.
- **Why open:** Open only for the reinstall/token-change check.
- **Previous pass:** 2026-12-04 on iPhone and iPad (builds 1.0 (171) to (204); both devices registered a `start_token`).
- **Steps:** Open the app once on both devices after installing (and allow Live Activities when iOS asks); ask the Depot's `Device` rows (or its log) for a `start_token` on each. Force the change: reinstall on one device and open it, the row gets a new one.

### Check 24. Limitnähe Live Activity on both devices (LN-2 to LN-6)

- **Device:** iPhone and iPad.
- **First build:** 1.0 (171) for Limitnähe, 1.0 (216) for the share name under the ticker.
- **Depot:** Limitnähe server stage (`bin/rails limitnaehe:test`, Depot ADR 0025, `4569914`, plus `06a254d` for the 30-minute schedule), live on the NAS.
- **Why open:** Open for the new share name under the ticker in build 1.0 (216) (not seen on a device yet) and for the Live Activity on a locked iPhone (build 1.0 (284) or later, which has the data-protection entitlement; not confirmed).
- **Previous pass:** 2026-12-04 on iPhone and iPad (builds 1.0 (171) to (204); start, update to „Limit erreicht“, end and tap opening Portfolio all confirmed).
- **Steps:** Run `bin/rails limitnaehe:test` with the app closed: the activity starts on the iPhone Lock Screen and Dynamic Island and on the iPad Lock Screen together, updates through near, Limit erreicht, then ends with „Verkaufsorder nicht mehr offen“ (gone from the Island, on the Lock Screen 15 minutes). Tap it on the Lock Screen and in the Island: Portfolio opens, from the background and, after a swipe-away, from a cold start. Run it once more with the iPhone locked, with Settings › Face ID & Passcode › Allow Access When Locked on and then off, and note whether the Live Activity shows and what it shows; if it is hidden, the Positionen-Widget moves into its own extension (`widget.md`, "Device test"). This check stays open until that is noted.

## Passed

- **1. AB-1, AB-2.** Open TestFlight, install Depot, open it. The Access login shows inside the app: enter your email, then the PIN. The sheet "Bei Depot anmelden" shows: enter the Depot's user and password, tap Anmelden. Portfolio shows.
  Passed 2026-11-12 on build 1.0 (43).

- **2. AB-9.** Tap Allow when asked for notifications.
  Passed 2026-11-12 on build 1.0 (43).

- **3. AB-4.** Swipe the app away in the app switcher, open it again: Portfolio, no login.
  Passed 2026-11-12 on build 1.0 (43).

- **4. AB-13.** On Portfolio, swipe a row left: 💰 appears; tap it, the row greys out; tap ↩︎. Change the "Stand" date: the page shows that day.
  Passed 2026-11-12 on build 1.0 (43).

- **5. AB-7.** Status › Neu aufbauen: a spinner shows over the page until the notice arrives; no second tap needed.
  Passed 2026-11-12 on build 1.0 (43).

- **6. DF-1, DF-2, DF-4.** Status: tap a PDF under Importe or Abgelehnt; it opens in a preview with a share button; close it. Trades › Export: the CSV opens likewise.
  Passed 2026-11-12 on build 1.0 (43).

- **7. AB-11.** Airplane mode on, pull down on a page: "Depot nicht erreichbar" with "Erneut versuchen"; airplane mode off, tap it: the page loads.
  Passed 2026-11-12 on build 1.0 (43).

- **8. AB-12.** Pull down on any page: it reloads.
  Passed 2026-11-12 on build 1.0 (43).

- **16. DF-3.** Airplane mode on, on Status tap a PDF: the alert "Datei konnte nicht geladen werden."; Airplane mode off, tap it again: the preview opens. The login answer (the login screen after the session is gone, then the file on the next tap) is simulator-only: on the iPhone, dropping the session means changing the Depot's password (`docs/spec/files.md`).
  Passed 2026-11-16 on build 1.0 (104).

- **25. Open questions of the Handoff.** During a `bin/rails limitnaehe:test` run, answer: (a) The start alert has no `sound`: is the start silent on a locked device? (b) With the app swiped away (force-quit), does the push-to-start still start the activity? (c) Is „Do you want to continue to allow Live Activities from Depot?“ asked, and does „Always Allow“ end it? Write the three answers into the Depot's Handoff report.
  Passed 2026-12-04 on iPhone and iPad (builds 1.0 (171) to (204)): (a) silent start confirmed; (b) push-to-start still started the activity after a force-quit; (c) iOS asked „Do you want to continue to allow Live Activities from Depot?“ and „Always Allow“ ended it.
