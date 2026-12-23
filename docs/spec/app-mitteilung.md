# Journey: Open an App-Mitteilung

Persona: the Main Operator. Screens: the iOS Lock Screen and Notification Centre, then the page the App-Mitteilung names: Status (`/status`) after a Sync, Portfolio (`/`) for a Kursalarm, the Wertpapier page (`/wertpapiere/<ISIN>`) or Wertpapiere (`/wertpapiere`) for Analysten.

Three senders, all on the NAS with the Depot's own APNs key (Depot ADR 0022): the Sync, the Kursalarm (Depot ADR 0018, every 15 minutes, 08:00–21:45 on Handelstage) and the Analysteneinstufung (Depot ADR 0020, 07:30 on weekdays). A test one: `docker exec depot bin/rails app_mitteilung:test`.

## Payload after a Sync (Depot `AppMitteilung.payload`, `Sync.run`)

```json
{
  "aps": {
    "alert": { "title": "Depot", "body": "Dokumente +3 · Ausführungen +2\nPrüfung rot: Bestand ING" },
    "sound": "default",
    "thread-id": "depot",
    "interruption-level": "time-sensitive"
  },
  "path": "/status"
}
```

Sent by `Sync.run` → `AppMitteilung.deliver_here` at the end of a Sync that changed something, found a Konflikt or failed, started from „Sync“ on Status, by `ScheduledSyncJob` at 08:00 on weekdays („Sync (geplant)“), or by `/sync-depot` over `POST /api/v1/sync`. Text from `PushNotice.for_run`; `time-sensitive` for a broken run or a red Prüfung, else `active`. The app has no Time Sensitive Notifications entitlement (skipped 2026-11-11), so iOS delivers a `time-sensitive` one as a normal notification: it doesn't break through Focus.

## Kursalarm payload (Depot `AppMitteilung.payload`, `KursalarmJob`)

```json
{
  "aps": {
    "alert": { "title": "Kursalarm", "body": "TSLA −2,3 % heute (178,40 €)" },
    "sound": "default",
    "thread-id": "depot",
    "interruption-level": "active"
  },
  "path": "/"
}
```

## Analysten payload (Depot `AnalysteneinstufungJob`, ADR 0020)

```json
{
  "aps": {
    "alert": { "title": "Analysten", "body": "NVDA Buy 57→58, Hold 15→14" },
    "sound": "default",
    "thread-id": "depot",
    "interruption-level": "active"
  },
  "path": "/wertpapiere/US67066G1040"
}
```

One line per changed security. `path` is `/wertpapiere/<ISIN>` when one security changed, else `/wertpapiere`.

## Acceptance criteria

- **AM-1** Given an App-Mitteilung with `path`, when the Main Operator taps it (app closed, in background or open), then the app shows that page (base URL + `path`) in its tab when it is a tab's page (a top navigation link: today Portfolio, Charts, Losers, ADR 0007; and Status, ADR 0010: a Kursalarm in Portfolio, a Sync in Status), selecting that tab and closing the Menü-Sheet; else in the Menü-Sheet over the current tab (Wertpapiere, a Wertpapier page), replacing its page when it is up; no back button (ADR 0006; until 2026-12-03 it was pushed with one).
- **AM-2** Given a `path` that is not relative (doesn't start with `/`, starts with `//`, or has a scheme), or none, then the app shows Status. A push never loads a foreign site.
- **AM-3** Given the app was not running, when an App-Mitteilung is tapped, then the app launches and opens its target once the first page is ready, also after an Anmeldung. When a second one is tapped before that page has loaded, the newer target opens and the older one doesn't (`HeldTarget`).
- **AM-4** Given the app is open, when an App-Mitteilung arrives, then it shows as a banner with sound.
- **AM-5** Given a long body (several red Prüfungen), then the expanded notification shows all its lines.
- **AM-6** Given an App-Mitteilung whose target is the page its tab shows (a Kursalarm on Portfolio, a Sync on Status, an Analysten one on the Wertpapier page in the Menü-Sheet), when the Main Operator taps it, then that page reloads in place: the old page stays on screen until the new one renders (as AB-15), no second copy, no back button. Portfolio is the same page with or without the trailing `/`; the Portfolio tab's Navigator starts at Portfolio with the `/`, as Turbo's links and the Kursalarm name it, so Hotwire agrees with the app. Since ADR 0006 nothing is pushed, so every target replaces the page in its tab as in AM-1, with the old page on screen until the new one renders; a PDF preview, Safari sheet, Exit Order sheet or the Menü on screen closes first, and the Menü-Sheet too when the target is a tab's page.

## Kit tests

`HeldTarget` (`AM-3`: the newest target wins, opens once, held through the login screen). Parsing `userInfo` into a target (`.page(path)`, `.status`) with every case of `AM-1`, `AM-2`, from the payload files in `docs/spec/payloads/` (`kursalarm.apns` and `analysten.apns` among them), which also feed `xcrun simctl push`. Which tab a target opens in (`[DepotTab].tab(for:)`, `anmeldung-and-browse.md`): `""` and `/` are both Portfolio, the query doesn't count, no tab means the Menü-Sheet; `/status` is the Status tab.

## Checked on the simulator

- **2026-11-17** (iPhone simulator, `bin/stub-server` with `PAGE_DELAY=2`, Debug open hook): AM-6 passed for Portfolio fresh after launch (page stays during reload, one `GET /`), Portfolio after the web nav, the Verlierer sheet open over either, Status, Status pushed over Portfolio (one `GET /`, old Portfolio on screen during load), and an open 2 s into a cold launch. The app in the background and closed is checkable on the simulator with `bin/mcp.py push` (`docs/simulator-checks.md`, step 4); Notification Centre and Lock Screen taps still don't reach it.
