# Depot iOS v1: the agreed plan

Agreed with the Main Operator on 2026-11-08 ("yes all" to the 16 questions below, each as recommended). Model: Command Center iOS (`~/scm/command-center-ios`), read-only.

## v1 features

1. **The whole Depot web UI** (depot.grekko.de) through Hotwire Native: Portfolio, Trades, Status, Übersicht, Wertpapiere, Steuern & Gebühren, with native navigation, pull to refresh and a native spinner during form submits. Verkaufsvormerkung swipe and the Zeitreise date field stay web; checked on the device.
2. **Anmeldung** once: Cloudflare Access in a web view, then a native Basic Auth sheet (ADR 0002).
3. **App-Mitteilungen** from the NAS (Sync, Kursalarm, Analysten; Depot ADR 0022, ADR 0003). After a Sync a tap opens Status, after a Kursalarm Portfolio, after Analysten the Wertpapier page or Wertpapiere. Pushover was removed on 14.11.2026 (Depot ADR 0006 note).
4. **PDFs and the CSV export** download with the app's cookies and open in a native preview (QuickLook) with the share sheet.
5. **Path configuration** served by the Depot from a controller at `/native/path_configuration/ios.json`; a bundled fallback copy in the app, kept equal by a Kit test.

Not in v1: printing the Jahresbericht, any write over a native API beyond device registration.

## Decisions

1. iPhone only (`TARGETED_DEVICE_FAMILY 1` on every target), minimum iOS 26, Swift 6 strict concurrency, XcodeGen, a pure `Packages/DepotKit` for logic, latest Hotwire Native iOS via SPM, team `G42DG8HWAK`, TestFlight only, the Main Operator the only user, no analytics.
2. Stages: Specification → Implementation → TestFlight. Audit, Design System, Journeys and Mockups skipped.
3. The Depot adds Turbo Drive (ADR 0001), via Handoff.
4. Basic Auth through a native one-time sheet, keeping only the `depot_auth` cookie (ADR 0002).
5. Access login in the app's own web view, as Command Center iOS ADR 0004; Access session 730 h.
6. App-Mitteilungen sent with the Depot's own APNs key `2KDWVWC8JA`, from the NAS since 19.11.2026 (Depot ADR 0022); Geräte-Tokens registered on the NAS (ADR 0003).
7. Name "App-Mitteilung"; "Push" stays the Depot's Mac→NAS upload (retired 19.11.2026).
8. Native push registration, no bridge component.
9. PDFs and CSV: native download plus QuickLook and share sheet.
10. Jahresbericht printing: out of v1.
11. Native widget: later. Since 2026-11-10 (Improvement approved by the Main Operator): the Positionen-Widget, a WidgetKit extension reading the Depot's Widget-API with its own Schlüssel (`docs/spec/widget.md`). Whether the Scriptable widget goes is the Main Operator's call after using it.
12. Verkaufsvormerkung swipe and Zeitreise: web as is.
13. Bundle `de.grekko.depot-ios`, display name "Depot", a glass app icon `App/AppIcon.icon` (candlesticks and sparkline; was the Depot's `public/icon.png`).
14. Native strings German; repo docs English.
15. Path configuration served by the Depot, bundled fallback.
16. Standing permission: upload internal TestFlight builds of this app without asking; never external testing, never an App Store submission.

## Server side: Handoff to "Depot"

`docs/briefs/handoff-depot-native.md`: Turbo Drive on every page, fast and idempotent form submits, `/native/path_configuration/ios.json`, `/native/devices` (Geräte-Token registration, behind Access and Basic Auth like every page), a push-API read of the Geräte-Tokens for `bin/push`, App-Mitteilungen from `bin/push --notify` over APNs. (As handed over on 2026-11-08; since Depot ADR 0022 the NAS sends them and that read is gone.)

## Access

| What | Where | State |
|---|---|---|
| App Store Connect API key | `~/.appstoreconnect/` (`access` skill) | exists |
| Apple Distribution certificate | Mac keychain | exists |
| APNs key `2KDWVWC8JA`, Sandbox & Production | `~/.apns/depot/AuthKey_2KDWVWC8JA.p8`, mode 600 | done 2026-11-08; since 19.11.2026 the NAS sends with it (Depot ADR 0022), nothing on the Mac uses it |
| App record "Depot iOS", Apple ID `6832317499` | App Store Connect | done 2026-11-08 |
| App ID, Push capability, App Store profile, TestFlight group, uploads | `bin/asc`, `bin/testflight`; auto mode refuses these writes for Workers | one batch approved by the Main Operator in chat (`todo.md`) |
| Cloudflare Access for depot.grekko.de: 730 h session (policy `466653d3`), One-time PIN only | Cloudflare | holds already, checked 2026-11-08 |
