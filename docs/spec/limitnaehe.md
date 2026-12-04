# Journey: The Limitnähe Live Activity

Persona: the Main Operator. Screens: the iPhone and iPad Lock Screen and the iPhone's Dynamic Island with the Limitnähe, then the Depot-App's Portfolio.

The decision and the push contract are the Depot's: [ADR 0025](https://github.com/grekko/grekko.depot/blob/main/docs/adr/0025-limitnaehe.md) in `grekko/grekko.depot` (`~/scm/grekko.depot/docs/adr/0025-limitnaehe.md`), with the design in its `docs/proposals/limitnaehe/README.md` (16 decisions). The NAS decides when a Limitnähe starts, changes and ends and pushes all of it; the app registers a Start-Token and draws what arrives. The app and ADR 0025's payload must change together: a renamed field shows nothing on a build that doesn't know it. Fixtures: `docs/spec/payloads/limitnaehe-start.json`, `-update.json`, `-end.json` (the ADR's bodies, verbatim; the Kit tests decode them with a bare `JSONDecoder`, as ActivityKit does).

## Decisions

1. **The type is the contract.** `LimitnaeheAttributes` in `DepotKit` (the push's `attributes-type` is its name): attributes `isin`, `ticker`, `name`; content state `state` (`near`, `reached`, `order_gone`), `price`, `limit`, `distance` (decimal strings, `distance` a ratio the app formats and never recomputes), `checked_at` (Unix seconds, an integer: ActivityKit decodes a Date as seconds since 2001). „Veraltet“ is no state: the app shows it when the system marks the activity stale.
2. **Text as the Positionen-Widget** (Depot ADR 0015): the distance with one decimal, rounded once half away from zero, sign and colour following the rounded figure („−0,4 %“, „+0,4 %“, „0,0 %“), a real minus sign; Kurs and Limit in euros with two decimals („324,30 €“: next to a limit 1 % away, whole euros would hide the difference), the en dash „–“ for a figure that is not a number. The words live in `Positionen/Localizable.xcstrings`; the numbers in `LimitnaeheAttributes.ContentState` (`distanceText`, `priceText`, `limitText`, `barFraction`, `tone`, `checkedTime`).
3. **Colours** as the Positionen-Widget, never red or green (the Main Operator has a red/green deficiency): `reached` cyan, `near` orange, `order_gone` and stale grey, on black. The words and the sign carry the meaning too.
4. **The bar** runs from −2 % (where the NAS ends the activity) to the limit and is filled to the Kurs, clamped; its two ends are labelled „−2 %“ and „Limit“.
5. **Only the NAS starts, updates and ends one.** The app requests none, except the Debug hook (`App/Debug/DebugHooks.swift`, `DebugLimitnaehe`), which starts one locally for the simulator, which can't receive a Live Activity push (the Blueprint's G-PUSH-1).
6. **The tap** opens `depot-ios://portfolio` (the activity's `widgetURL`, on the Lock Screen view and on the Island), which `PushTarget(openURL:)` accepts as `.page("/")` and nothing else: the route a Kursalarm takes (`AppRouter.open`, held until a page has loaded signed in). A cold start gets it from `connectionOptions.urlContexts`.
7. **No sound, ever** (Main Operator, 03.12.2026: „no sound please“): the `sound` key is the Depot's, and the app plays none.

## Acceptance criteria

- **LN-1** Given the push bodies of ADR 0025, then `attributes` and `content-state` decode with a plain `JSONDecoder` into `LimitnaeheAttributes` and its `ContentState`, `order_gone` into `.orderGone` and `checked_at` into `checkedAt`; and a `ContentState` encodes the same keys back.
- **LN-2** Given a state, then the Lock Screen shows the Ticker with the time of `checked_at` (device time zone, „14:32“), the share's `name` underneath in a lighter style truncated to 15 characters with „…“ (omitted when empty or equal to `ticker`), the headline, „Kurs“ and „Limit“ with their figures (ADR 0015 above), the bar and its two labels. No figure is under 10 pt.
- **LN-3** Given `near`, then the headline reads „−0,4 % bis Limit“ (as the start push's alert) in orange; `reached` „Limit erreicht“ in cyan, never „verkauft“; `order_gone` „Verkaufsorder nicht mehr offen“ in grey.
- **LN-4** Given the system marks the activity stale (`isStale`: the NAS's stale date, 5 minutes after its last update, has passed), then the headline reads „Kurs von 14:32, veraltet“ and everything is grey, on the Lock Screen and in the Island, whatever the state except `order_gone`.
- **LN-5** Dynamic Island: compact leading the Ticker, trailing the distance („−0,8 %“; „erreicht“ when reached, „veraltet“ when stale, „beendet“ when the order is gone); minimal the Ticker; expanded the Ticker with its time and the distance on top, and the share's `name` (same 15-character rule), the headline, the figures and the bar below. An ended activity (the `order_gone` end) leaves the Island at once and stays on the Lock Screen: iOS does that, and the Depot's `dismissal-date` keeps it there 15 minutes (ADR 0025).
- **LN-6** When the Main Operator taps the Lock Screen's activity or the Island, then the Depot-App opens on Portfolio (`/`): from the background, and from a cold start.
- **LN-7** Given the app launches, then it observes `Activity<LimitnaeheAttributes>.pushToStartTokenUpdates` and sends each token as `start_token` (lowercase hex) with the Geräte-Token in `POST /native/devices`; a changed token is sent again, a failed call is resent on the next signed-in page load like the Geräte-Token's. The request carries no `start_token` key when the app has none. The Depot ignores the field until its server stage is deployed.
- **LN-8** Given the Release build, then nothing starts a Limitnähe: the Debug hook is excluded (`bin/release-gate-list.txt`).

## Kit tests

`Packages/DepotKit/Tests/DepotKitTests/LimitnaeheTests.swift`: LN-1 against the fixtures, LN-2 and LN-3's figures and `displayName` truncation (the ADR's alert body as the anchor, the 15-character rule and duplicate-ticker omission, the rounding at 0, the dash, the bar's clamp, the tone, the time in two zones), LN-6's link (`PushTarget(openURL:)` accepts only the exact one), LN-7's request body in `DepotKitTests.swift`.

## Checked on the simulator (2026-12-04, iPhone 17, iOS 27, iPad Pro 11-inch (M5), the Debug hook)

LN-2, LN-3, LN-4, LN-5 for near, reached, stale and `order_gone` on the iPhone's Lock Screen, the Dynamic Island (compact, expanded) and the iPad's Lock Screen (the iPad has no Island), plus the share name on Lock Screen and expanded Island in light and dark appearance for a long name („Solstad Maritime ASA“), a short name („Apple“) and a missing ticker. How: `docs/simulator-checks.md`, „Live Activities“. The Island of `order_gone` can't be seen as production sends it (an end), so the hook's `order_gone_live` draws it live to see the layout.

Not checkable on a simulator, left to the TestFlight build on the devices: a push-to-start from the NAS, updates over the broadcast channel (needs the Depot's server stage and the App ID's broadcast capability), LN-6 from a real Lock Screen tap, LN-7 against the Depot (a Start-Token is only issued on a device), whether a start alert without `sound` is silent on a locked device, and whether a force-quit app still gets a push-to-start activity (`docs/spec/manual-checks.md`).
