# Journey: The Positionen-Widget

Persona: the Main Operator. Screens: the iOS Home Screen with the Positionen-Widget (small or medium), its "Widget bearbeiten" sheet, then the Depot-App.

## Data (contract: the Depot's ADR 0003, `app/models/widget_summary.rb`)

`GET https://depot.grekko.de/api/v1/widget` with `Authorization: Bearer <Schlüssel>`, outside Cloudflare Access and Basic Auth (an Access bypass on this path only). The Schlüssel is the Depot's Widget-Token, the same one the Scriptable widget uses. The answer: `generated_at`, `live`, and the top 5 `positions` by value, each with `isin`, `ticker`, `name`, `depot`, `buy_price`, `price`, `price_source`, `value`, `cost`, `unrealized`, `unrealized_ratio`, `sell_order_ratio` (a Scalable position's open limit sell order against its Einstand, Depot ADR 0011; `null` without one): plain decimal strings, `null` when unknown. Fixture: `docs/spec/payloads/widget.json` (Kit tests and `bin/stub-server`).

## Decisions

1. **The widget has its own Schlüssel**, set once through an `AppIntentConfiguration` text parameter ("Widget bearbeiten"). No App Group, no keychain sharing with the app, no settings screen: the app's Access and Basic Auth cookies don't open this path anyway. The token sits on the phone as plainly as in Scriptable (Depot ADR 0003 accepts that).
2. **Text as the Depot's Portfolio tab** (its `Fmt` and `ApplicationHelper#sell_order`): whole euros, each figure rounded once half away from zero, sign and colour following the rounded figure (plain at 0, never "+0" or "−0"); no share count, price or portfolio share. Colours differ: always a black background with dark-mode text, gain cyan and loss orange instead of green and red (the Main Operator has a red/green deficiency); the sign (+/−) carries it too.
3. **The last good answer** is kept in the extension's own defaults, so an offline refresh still shows positions.
4. **A tap opens the app** where it was. No `widgetURL`: landing on Portfolio would need routing in `SceneDelegate`; add it when wanted.
5. **Refresh**: one request per timeline entry, the next one asked for after 15 minutes (iOS decides the real interval).

## Acceptance criteria

- **PW-1** Given the Schlüssel is right, then both sizes show the top 5 positions on one line each and the summed result of those 5: small shows label and percent, medium label, value, result and percent. The footer shows the time of `generated_at` and that summed result (Unrealisiert €, not a sum of the values), toned like a result. Small: both 9 pt. Medium uses the room below its rows: the total 15 pt semibold with tabular digits, the time 11 pt, muted, never shrinking below 10 pt (also "… · nicht aktualisiert").
- **PW-2** Given no Schlüssel or a wrong one (401), then the widget shows "Schlüssel fehlt oder falsch" and "Lange drücken › Widget bearbeiten", and no positions. An empty Schlüssel sends no request; spaces and line breaks around a pasted one are dropped.
- **PW-3** Given the Depot can't be reached (offline, 429, 5xx, or something else than the Depot answers, such as the Access login), then the widget keeps the last good positions and the footer reads "<time> · nicht aktualisiert". Without any earlier answer it shows "Depot nicht erreichbar".
- **PW-4** Given a position without `price`, then its percent and value show "—", never "0,00 €" or an orange percent, and it adds nothing to the summed result.
- **PW-5** Given a Depotauszug price (`price_source: statement`), then its percent and result are grey, not cyan or orange. A gain is cyan, a loss orange, a figure shown as 0 plain.
- **PW-6** Given the same security in both depots, then it shows as two rows with the same label and no depot hint (the Main Operator dropped "SC" / "ING", 2026-11-13).
- **PW-7** When the Main Operator taps the widget, then the Depot-App opens.
- **PW-8** Euros show whole, with German thousands separators: "289.50" shows "290 €", "-0.40" shows "0 €" (plain), "197343.49" "197.343 €". The percent keeps one decimal: "+1,3 %", "0,0 %" (no sign at 0).
- **PW-9** Given a `sell_order_ratio`, then small reads "+1,3 % / 2 % 🔒" and medium shows "2 % 🔒" in its own lock column, no "/": the order's percent rounded once to one decimal, a trailing ",0" dropped, no plus sign ("0.0230" shows "2,3 %", "-0.0300" "−3 %"), and the lock part in plain text. Value, result (medium only), percent and lock are fixed-width columns with tabular digits, the lock right-aligned in medium and left-aligned next to the percent in small. A row never wraps: medium shrinks a too-wide figure to 80 % (the label to 60 %) and cuts a percent of 1.000 % or more ("+1.234,…"), as before; small gives the percent a column wide enough for "−12,3 %", shrinks the ticker to 70 % and below that cuts it ("GOO…"); a rare figure ("+1.234,6 %", "/ −12,5 % 🔒") shrinks to 50 % instead of being cut. The lock ("2 % 🔒", "/ 2 % 🔒") never breaks apart or shows "…".

## Kit tests

`Packages/DepotKit/Tests/DepotKitTests/PositionenWidgetTests.swift`: PW-1 to PW-6, PW-8, PW-9 against the fixture and single positions (formatting, tones, lock, total, time; request and answer classification).

## Checked on the simulator (2026-11-10, iPhone 17, iOS 26.5, `bin/stub-server`; PW-1, PW-8, PW-9 again 2026-11-13, small and medium, light and dark Home Screen)

PW-1 small and medium, on its black background (the bigger medium footer total of 2026-11-13 with the fixture, `widget-stress.json` ("+20.554 €") and stale; the 5-row small layout of 2026-11-13 also with `docs/spec/payloads/widget-stress.json`: GOOGL in both depots with locks, percents up to "+1.234,6 %", a long name); PW-2 with a wrong Schlüssel; PW-3 with the stub stopped; PW-4, PW-5, PW-6 in the fixture's rows; PW-7. On the iPhone: `manual-checks.md`.
