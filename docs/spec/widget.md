# Journey: The Positionen-Widget

Persona: the Main Operator. Screens: the iOS Home Screen with the Positionen-Widget (small or medium), its "Widget bearbeiten" sheet, then the Depot-App.

## Data (contract: the Depot's ADR 0003, `app/models/widget_summary.rb`)

`GET https://depot.grekko.de/api/v1/widget` with `Authorization: Bearer <Schlüssel>`, outside Cloudflare Access and Basic Auth (an Access bypass on this path only). The Schlüssel is the Depot's Widget-Token, the same one the Scriptable widget uses. The answer: `generated_at`, `live`, and the top 5 `positions` by value, each with `isin`, `ticker`, `name`, `depot`, `buy_price`, `price`, `price_source`, `value`, `cost`, `unrealized`, `unrealized_ratio`: plain decimal strings, `null` when unknown. Fixture: `docs/spec/payloads/widget.json` (Kit tests and `bin/stub-server`).

## Decisions

1. **The widget has its own Schlüssel**, set once through an `AppIntentConfiguration` text parameter ("Widget bearbeiten"). No App Group, no keychain sharing with the app, no settings screen: the app's Access and Basic Auth cookies don't open this path anyway. The token sits on the phone as plainly as in Scriptable (Depot ADR 0003 accepts that).
2. **Text as the Scriptable widget** (`grekko.scriptable-widgets/widgets/depot.js`): the same German formatting, so both read the same during the overlap. Colours differ: always a black background with dark-mode text, gain cyan and loss orange instead of green and red (the Main Operator has a red/green deficiency); the sign (+/−) carries it too.
3. **The last good answer** is kept in the extension's own defaults, so an offline refresh still shows positions.
4. **A tap opens the app** where it was. No `widgetURL`: landing on Portfolio would need routing in `SceneDelegate`; add it when wanted.
5. **Refresh**: one request per timeline entry, the next one asked for after 15 minutes (iOS decides the real interval).

## Acceptance criteria

- **PW-1** Given the Schlüssel is right, then small shows the top 3 positions (ticker, else name; percent; buy price → price; value and result) and the summed result; medium shows the top 5 on one line each (label, buy price → price, percent). The footer shows the time of `generated_at`.
- **PW-2** Given no Schlüssel or a wrong one (401), then the widget shows "Schlüssel fehlt oder falsch" and "Lange drücken › Widget bearbeiten", and no positions. An empty Schlüssel sends no request; spaces and line breaks around a pasted one are dropped.
- **PW-3** Given the Depot can't be reached (offline, 429, 5xx, or something else than the Depot answers, such as the Access login), then the widget keeps the last good positions and the footer reads "<time> · nicht aktualisiert". Without any earlier answer it shows "Depot nicht erreichbar".
- **PW-4** Given a position without `price`, then its percent, prices and value show "—", never "0,00 €" or an orange percent, and it adds nothing to the summed result.
- **PW-5** Given a Depotauszug price (`price_source: statement`), then its percent and result are grey, not cyan or orange. A gain (also exactly 0) is cyan, a loss orange.
- **PW-6** Given the same security in both depots, then each row carries its depot hint ("ING", "SC"); a unique one carries none.
- **PW-7** When the Main Operator taps the widget, then the Depot-App opens.

## Kit tests

`Packages/DepotKit/Tests/DepotKitTests/PositionenWidgetTests.swift`: PW-1 to PW-6 against the fixture (formatting, tones, hints, total, time; request and answer classification).

## Checked on the simulator (2026-11-10, iPhone 17, iOS 26.5, `bin/stub-server`)

PW-1 small and medium, on its black background; PW-2 with a wrong Schlüssel; PW-3 with the stub stopped; PW-4, PW-5, PW-6 in the fixture's rows; PW-7. On the iPhone: `manual-checks.md`.
