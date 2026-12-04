# Manual checks on the iPhone (and the iPad)

What the simulator against `bin/stub-server` could not prove. Start from the installed TestFlight build.

## After #485 is deployed (Turbo on every page)

Without it, every page fails in the app. Then:

1. **AB-1, AB-2.** Open TestFlight, install Depot, open it. The Access login shows inside the app: enter your email, then the PIN. The sheet "Bei Depot anmelden" shows: enter the Depot's user and password, tap Anmelden. Portfolio shows.

    Passed 2026-11-12 on build 1.0 (43).

2. **AB-9.** Tap Allow when asked for notifications.

    Passed 2026-11-12 on build 1.0 (43).

3. **AB-4.** Swipe the app away in the app switcher, open it again: Portfolio, no login.

    Passed 2026-11-12 on build 1.0 (43).

4. **AB-13.** On Portfolio, swipe a row left: 💰 appears; tap it, the row greys out; tap ↩︎. Change the "Stand" date: the page shows that day.

    Passed 2026-11-12 on build 1.0 (43).

5. **AB-7.** Status › Neu aufbauen: a spinner shows over the page until the notice arrives; no second tap needed.

    Passed 2026-11-12 on build 1.0 (43).

6. **DF-1, DF-2, DF-4.** Status: tap a PDF under Importe or Abgelehnt; it opens in a preview with a share button; close it. Trades › Export: the CSV opens likewise.

    Passed 2026-11-12 on build 1.0 (43).

7. **AB-11.** Airplane mode on, pull down on a page: "Depot nicht erreichbar" with "Erneut versuchen"; airplane mode off, tap it: the page loads.

    Passed 2026-11-12 on build 1.0 (43).

8. **AB-12.** Pull down on any page: it reloads.

    Passed 2026-11-12 on build 1.0 (43).

## App-Mitteilungen from the NAS (#485)

9. **AM-1, AM-4.** Send a test App-Mitteilung (`docker exec depot bin/rails app_mitteilung:test` on the NAS) or tap „Sync“ on Status (it sends one only when the run changed something, found a Konflikt or failed): an App-Mitteilung "Depot" arrives; tap it: Status opens.

    Passed 2026-11-12 on build 1.0 (43) (test App-Mitteilung from the Depot's `bin/push --test-notice`). The tap opens Status with a back button.

    Superseded by check 22 since ADR 0006: the web nav is hidden in the app, and nothing opens with a back button.

10. **AM-3.** Swipe the app away, send one (`docker exec depot bin/rails app_mitteilung:test` on the NAS), tap it on the Lock Screen: the app opens on Status.

    Passed 2026-11-12 on build 1.0 (43) (test App-Mitteilung from the Depot's `bin/push --test-notice`).

## After a build without the Verlierer sheet

11. **Verlierer as a page.** Tap Verlierer in the web nav: it opens like Dividenden, on the main screen with the bar, no sheet, no "Fertig". Tap "1 Woche": the week shows, no back button. Pull down: the page refreshes.

    The sheet version passed 2026-11-12 on build 1.0 (43); the page version is open.

    Superseded by check 22 since ADR 0006: the web nav is hidden in the app, and nothing opens with a back button.

## After a build with ADR 0004

12. **AB-15.** In TestFlight, install the newest Depot build and open Depot: Portfolio shows. In the web nav, tap Trades: Portfolio and its title stay on screen, with a spinner, until Trades shows; no white screen in between. Tap Portfolio, then Status: the same each time, the page you left stays until the next one shows.

    Passed 2026-11-11 on build 1.0 (43).

    Superseded by check 22 since ADR 0006: the web nav is hidden in the app, and nothing opens with a back button.

## The Positionen-Widget (any build with it; doesn't wait on #485)

13. **PW-1, PW-7.** Install the build from TestFlight. On the Home Screen, long-press › Bearbeiten › Widget hinzufügen › Depot › Positionen, add the small one. It shows "Schlüssel fehlt oder falsch". Long-press it › Widget bearbeiten, paste the Widget-Token from the Scriptable script into Schlüssel, close the sheet: the top 5 positions show, one line each with nothing wrapped, a security held in both depots as two rows with the same ticker and no "SC" / "ING", the same whole-euro figures and percents as the Depot's Portfolio tab, a Scalable position with an open sell order as "+1,3 %" and "2,0 % 🔒" right-aligned in its own column, no "/", no figure smaller than 10 pt, a missing one as "–" (PW-4, PW-8, PW-9). Tap it: the Depot-App opens.

    Passed 2026-11-11 on build 1.0 (43), checked with the old "/ 2 % 🔒" form. The Main Operator found the cyan/orange colours great.
    Passed 2026-11-13 on build 1.0 (74), checked with the old "/ 2 % 🔒" form; the lock in small is readable.
    Passed 2026-11-13 on build 1.0 (86).

14. **PW-1.** Add a medium one too (or long-press › the medium size): the top 5, one line each; a lock reads "2,0 % 🔒" in its own column, with no "/"; below them the summed result as a big cyan or orange figure (e.g. "+1.228 €") and the time in readable grey, nothing cut or overlapping the rows.

    Passed 2026-11-11 on build 1.0 (43), checked before the bigger footer.
    Passed 2026-11-13 on build 1.0 (81): the bigger total reads well.
    Passed 2026-11-13 on build 1.0 (86).

15. **PW-3, PW-10.** With a small and a medium widget: Airplane mode on, wait for the next refresh (or change the Schlüssel and back): the positions stay; medium's footer reads "17:04 · nicht aktualisiert" next to its total, small shows "nicht aktualisiert" in yellow above "17:04" and the total, nothing cut. Leave Airplane mode on overnight: next morning both show the date, "13.11. 17:04". Airplane mode off: the next refresh drops "nicht aktualisiert" and, when the Depot answered today, the date.

    Passed 2026-11-11 on build 1.0 (43), before small's own stale line and PW-10: open again.
    Passed 2026-11-15 on build 1.0 (98); the date after a night offline is not checked yet.

## The first build with iPad support (ADR 0005)

19. **iPad, fullscreen.** On the iPad, open Depot: with Settings › Multitasking & Gestures › Full Screen Apps it fills the screen in portrait and landscape. With Windowed Apps it opens in a window: the rightmost of the three window buttons › Fill makes it full size, and it opens that size next time.
20. **iPad, App-Mitteilung.** With the app closed on the iPad, tap an App-Mitteilung: the app opens on its page.
21. **iPad, Positionen-Widget.** On the iPad Home Screen, add the Positionen-Widget: only the medium size is offered; with the Schlüssel set it shows the positions.

## After a build with AM-6 (Kursalarm on Portfolio)

17. **AM-6, AM-1.** On Portfolio, wait for (or ask the Depot for) a Kursalarm, tap it: Portfolio stays on screen until the fresh one shows, no back button. On Status, tap one: Portfolio opens with a back button. On Portfolio, tap a test App-Mitteilung (Status opens with a back button), then a Kursalarm: Portfolio shows again, reloaded (fresh figures), no back button, no blank screen. With the app in the background on Portfolio, and with it closed, tap one: a single Portfolio, no back button.

    Simulator 2026-11-17 against `bin/stub-server` with `PAGE_DELAY=2`, through the Debug open hook (`docs/simulator-checks.md`): Portfolio fresh after launch (the page stays during the reload, one `GET /`), Portfolio after the web nav, the Verlierer sheet open over either, Status, Status pushed over Portfolio (one `GET /`, the old Portfolio on screen during the load), and an open 2 s into a cold launch all pass. The app in the background and a real tap with the app closed are iPhone-only (Notification Centre taps don't reach the simulator app).
    Passed 2026-11-17 on build 1.0 (113), all five cases, with fake Kursalarms (title "Kursalarm", `path: "/"`) sent through the Depot's `AppMitteilung.send_all`.

    Superseded by check 22 since ADR 0006: the web nav is hidden in the app, and nothing opens with a back button.

## After a build with DF-3's login answer

16. **DF-3.** Airplane mode on, on Status tap a PDF: the alert "Datei konnte nicht geladen werden."; Airplane mode off, tap it again: the preview opens. The login answer (Access login after an expired Access session, the sheet "Bei Depot anmelden" after `depot_auth` is gone, then the file on the next tap) is simulator-only: on the iPhone, Access lasts 730 h and dropping `depot_auth` means changing the Depot's password.

    Login answer passed on the simulator 2026-11-15 against `bin/stub-server` (`/__logout` then a PDF on Status; `/__basic_logout` then Trades › Export).
    Passed 2026-11-16 on build 1.0 (104).

## After the Sync runs on the NAS (Depot ADR 0022)

18. **Sync from the app, AM-6, AM-1.** On Status, tap „Sync“: a spinner, then „Sync läuft seit …“ updating every few seconds with no white flash, no stacked screens, no back button. When „Freigabe in der Scalable-App ausstehend“ shows, switch to the Scalable app, approve and come back: within seconds Status shows the next step. When the run ends and it changed something (a Sync with nothing new sends none), an App-Mitteilung arrives; tap it: Status reloads in place (AM-6). An App-Mitteilung „Analysten“, when one comes: its tap opens the Wertpapier page (one security) or Wertpapiere under ☰, no back button.

## After the Depot hides its bar for the app (handoff-depot-native-nav.md)

Needs the TestFlight build with ADR 0006 and the Depot's change deployed. Before the Depot deploys, the build shows both bars.

22. **AB-16 to AB-22, AM-1.** On the iPhone and the iPad, open the app: no web bar under the app's bar, the Jahr line right under it; tabs Portfolio, Charts, Losers, as in the web bar, then ☰ (iPhone at the bottom, iPad at the top); no ☰ in the app's bar. When the Depot gets a new top navigation entry, it shows up as a tab before ☰ after the next page, without an app update, and is there at the next launch. Switch tabs and back: each tab shows its page where you left it. In Portfolio, tap ☰: the list opens, Portfolio stays highlighted; close it: nothing changed. ☰ › Trades: ☰ highlighted, no back button. Tap Portfolio: same page, same place. Tap ☰: Trades again, no list; tap it again: the list. ☰ › Wertpapiere, choose 2024, ☰ › Trades: Trades shows 2024, the list ticks Trades. A share from Portfolio opens under ☰; its "← Portfolio" lands in Portfolio at the row. Jahr or Zeitreise in Portfolio stays in Portfolio. After a red Prüfung (or with one open): an orange dot on the ☰ tab and on Status in the list; once all are green again, the dot goes after the next page. Tap an App-Mitteilung: a Kursalarm opens Portfolio in the Portfolio tab, a Sync one Status under ☰, no back button.

    Simulator 2026-12-03 against `bin/stub-server` (iPhone 17 and iPad Pro 11-inch, iOS 27): all of it, App-Mitteilungen through the Debug open hook, plus the Access login (`/__logout`) restarting every tab and one Basic answer (`/__basic_logout`) covering the next tab's visit.
    Re-checked 2026-12-03 after the QA Review, on both simulators (stub with `RELOAD_IN=6`):
    - AB-9: fresh install, logged out of Access. No notification prompt and a single `path_configuration` request at the Access login. `path_configuration … 200` comes after the first signed-in page, the prompt too (seen on the iPad; the iPhone simulator had answered it before). With `/charts` held through Access and Basic: no `POST /native/devices` before the sheet, then Charts opens and Portfolio is not loaded. A simulator keeps a permission prompt queued across a reinstall: reboot it before this check. With the stub down at first launch: "Depot nicht erreichbar" and no prompt; with the stub up, after "Erneut versuchen" and sign-in `path_configuration … 200` follows the first page and the prompt comes (this one on the iPhone only).
    - AM-1 over a presentation: on Status, open the PDF preview, then an App-Mitteilung `/trades?jahr=alle`. The preview closes and Trades replaces Status, no back button, also after ☰ › Dividenden. The same with the Safari sheet (Dividenden › Stub AG, then `/status`).
    - AM-3 over the Basic sheet: `/__basic_logout`, ☰ › Trades (the sheet shows), then an App-Mitteilung `/`. The sheet stays; after the answer Trades loads, then Portfolio opens. One sheet.
    - A target for a tab not shown yet (`/verlierer?zeitraum=woche`): one `Routing`, no "Navigator starting", one request, the week figure. Switching tabs logs no "Start can only be run".
    - AB-18: on Portfolio, which reloads itself every 6 s, the open ☰ stays open through three reloads.
    Re-checked 2026-12-03 after QA's second round, on both simulators:
    - AB-21, two tabs at once without `depot_auth`: `/__basic_logout`, relaunch, an App-Mitteilung `/charts` right after `Debug hooks active` (QA also tapped the Charts tab within a second). Two `Basic Auth challenge` lines a few ms apart, one sheet. Then `/verlierer`, which is held. After the one answer Portfolio and Charts load, then Verlierer opens.
    - AM-3, two App-Mitteilungen around one Anmeldung: logged out of Access, `/charts` is held, then sign in and `/verlierer?zeitraum=woche` within 2.5 s, before any page has loaded. Two challenges, one sheet; after the answer Charts and Verlierer load once each, the app ends on Verlierer, and there is no further `Routing` (`/charts` doesn't open over it).
    Simulator 2026-12-03 with the tabs read from the page (ADR 0007), iPhone 17 and iPad Pro 11-inch, `bin/stub-server` with `GET /__tabs`:
    - Fresh install: the three tabs. A fourth link (`/dividenden`) appears after the next page load; the chart page on screen stays; no `GET /dividenden` before its first tap; its ☰ doesn't list Dividenden. After a relaunch with the server unreachable all four tabs are there.
    - A link removed: another selected tab stays; removing the selected one lands on Portfolio.
    - With the changed list: App-Mitteilungen (Debug open hook) open in their tab or the current one, tapping the selected tab brings its page back, with two tabs one Basic sheet answers both and the Access login replaces the tab bar. The problem dot and a page link to `/` (iPhone only).
    - iPhone with six top links: the fifth and sixth are behind iOS's "Mehr", where their pages don't show (the limit in ADR 0007).
    Simulator 2026-12-04 with ☰ as the last tab (ADR 0008), `bin/stub-server` (`RELOAD_IN=6`; `PAGE_DELAY=3` for the first page):
    - iPhone 17 and iPad Pro 11-inch: tabs then ☰, no ☰ in the app's bar. Nothing under ☰ yet: ☰ opens the list (a popover at the tab), Portfolio stays highlighted, closing changes nothing. ☰ › Trades: ☰ highlighted, no back button; Portfolio keeps its page and scroll position; ☰ brings Trades back, a second tap the list. The list stays open over Portfolio through four self-reloads, no stacked screen afterwards. The dot: badge on the iPhone („Menü, Probleme“), a dot at the tab on the iPad's top bar (also landscape and with four tabs; a tap on it still opens the list), on Status in the list, gone after „grün“. ☰ on the error page opens the newest list; ☰ before the first page does nothing (iPhone).
    - iPhone only (routing, no device-specific code): Wertpapiere 2024 then Trades keeps 2024 and ticks Trades; a share from Portfolio and one from Charts open under ☰ with their own title, "← Portfolio" / "← Charts" lands in that tab at the row; 💰 and "1 Woche" stay in their tab; App-Mitteilungen `/status`, `/trades?jahr=alle` → ☰, `/` → Portfolio, the shown one reloads in place, the list, the PDF preview and the Safari sheet close first; Access login with `/status` held: Portfolio, then Status under ☰, Charts not loaded; four top links fit with ☰, a fifth puts ☰ behind "Mehr"; with four, the list leaves Dividenden out, and back at three, Portfolio's stored list shows it again without a reload.
    - Not met: VoiceOver on the iPad's top bar says only „Menü“ with the dot (ADR 0008).
    Simulator 2026-12-04 with background tab preloading (ADR 0009), iPhone 17 and iPad Pro 11-inch (M5) on iOS 27.0, `bin/stub-server` (`PAGE_DELAY=1.5`):
    - Fresh sign-in on both devices: single Access login and single Basic Auth sheet, no `/charts` or `/verlierer` requests before sign-in; once Portfolio rendered, `/charts` then `/verlierer` preloaded sequentially (~1.5 s apart). First tap on Charts and Losers showed each page within 0.35 s with zero additional stub requests; ☰ opened the popover with zero menu pages preloaded.
    - iPhone 17 extras: adding `/dividenden` via `/__tabs` preloaded only `/dividenden` after Portfolio reloaded (first tap immediate, zero extra requests, Charts/Losers untouched); an App-Mitteilung `/verlierer?zeitraum=woche` kept its week figure (`−7,9 %`) while `/` and `/charts` preloaded; opening the ☰ popover while preloads were in flight kept the popover open through both background preloads.

## The Exit Order sheet (AB-23)

Simulator 2026-12-04, iPhone 17, against a detached worktree of Depot's branch `worktree-exit-order-portfolio-build-6c9b` (`DEPOT_ROLE=server`, a throwaway TOTP secret, a stub `sc` that answers `no_session` after a delay, `ExitOrder.prepare` stubbed to a pending copy of an old Exit Order): 🎯 on a row (swipe the row left) opens the sheet; Vorschau and the code page stay in it; a valid code gives the result page in it; „Order ist da“ then „Fertig“ closes it into a reloaded Portfolio (`POST /exit-orders/fertig`, `GET /refresh_historical_location`, `GET /`); a swipe down closes it; the number pad shows for the code field; a preview of 80 s completes; a refused Vorschau (stub `sc` without a session) stays in the sheet, and its „Zu Status“ link closes the sheet and replaces the page in the tab, no back button. With a Portfolio that takes 2 s to answer, the page behind went blank for the 2 s until `handle(proposal:)` took its screenshot first (G-HSHEET-3); now it stays. Again on top of the ☰ tab (Depot `main` at ce8b357, the branch merged): 🎯 opens the sheet over Portfolio, not under Menü; Vorschau, the code and the result stay in it; „Zu Status“ closes it and lands under Menü; „Fertig“ closes it, the Portfolio tab stays selected and its page stays on screen through a 2 s reload. iPhone: the same on a build with the rule, and the one-time-code suggestion in the keyboard bar (not possible on a simulator).

26. **AB-23, 1Password one-time code in the Exit Order sheet.** Needs a TestFlight build with `webcredentials:depot.grekko.de`, Depot's `/.well-known/apple-app-site-association` deployed (Depot ADR 0029) and served by Apple's CDN (`app-site-association.cdn-apple.com/a/v1/depot.grekko.de` returns 200), and on the iPhone: Settings › General › AutoFill & Passwords › AutoFill Passwords and Passkeys on with 1Password enabled, and the 1Password Login item carrying the TOTP linked to `depot.grekko.de` (or `https://depot.grekko.de` added as a website of that Login item). Install or update the build from TestFlight after Apple's CDN returns 200 (iOS fetches the AASA at install), open an Exit Order to the code step, tap the focused code field, choose „Automatisch ausfüllen“, then pick Passwords or 1Password: the one-time code fills the field without leaving the app. A build installed while Apple's AASA CDN still answered 404 has to be deleted and reinstalled before re-testing; TestFlight offers no update for the same build. Check the CDN with `curl -sI https://app-site-association.cdn-apple.com/a/v1/depot.grekko.de`.

## After the Depot's server stage sends a test activity (Depot ADR 0025, `bin/rails limitnaehe:test`)

Needs the TestFlight build with the Limitnähe on the iPhone and the iPad, the App ID's broadcast capability on, and the Depot's server stage deployed. Open the app once on each device after installing it (the Start-Token is registered then) and allow Live Activities when iOS asks.

23. **LN-7.** Open the app on both devices; ask the Depot's `Device` rows (or its log) for a `start_token` on each. Force the change: reinstall on one device and open it, the row gets a new one.
24. **LN-2 to LN-6, on both devices at once.** Run `bin/rails limitnaehe:test` with the app closed: the activity starts on the iPhone Lock Screen and Dynamic Island and on the iPad Lock Screen together, updates through near, Limit erreicht, then ends with „Verkaufsorder nicht mehr offen“ (gone from the Island, on the Lock Screen 15 minutes). Tap it on the Lock Screen and in the Island: Portfolio opens, from the background and, after a swipe-away, from a cold start.
25. **Open questions of the Handoff.** (a) The start alert has no `sound`: is the start silent on a locked device? (b) With the app swiped away (force-quit), does the push-to-start still start the activity? (c) Is „Do you want to continue to allow Live Activities from Depot?“ asked, and does „Always Allow“ end it? Write the three answers into the Depot's Handoff report.
