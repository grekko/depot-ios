# Glossary

Terms of the Depot-App. Terms of the Depot itself (Depot, Push, Sync, Import, Prüfung, Status, Verkaufsvormerkung, …) are defined in the Depot's `GLOSSARY.md` (`~/scm/grekko.depot`) and mean the same here. Terms are German like the Depot's; definitions English.

**Depot-App**:
The Main Operator's iPhone and iPad app for the Depot: the whole web UI through Hotwire Native, plus App-Mitteilungen. Used by the Main Operator alone, installed through TestFlight.
_Avoid_: iOS client, wrapper, Depot (that is one securities account)

**App-Mitteilung**:
A notification the Depot sends to the Depot-App, all sent from the NAS (Depot ADR 0022): after a Sync, saying what an Import changed, every red Prüfung, a Konflikt, or a broken run (a tap opens Status); a Kursalarm (Depot ADR 0018; a tap opens Portfolio); and „Analysten“ when an Analysteneinstufung changed (Depot ADR 0020; a tap opens the Wertpapier page when one security changed, else Wertpapiere).
_Avoid_: Push (in the Depot that is the retired Mac→NAS upload), Pushover-Nachricht

**Kursalarm**:
An App-Mitteilung the NAS sends when a held security's Heute reaches a further 2 % step up or down on a Handelstag; defined in the Depot's own `GLOSSARY.md`. Its target is Portfolio (`path: "/"`).

**Limitnähe**:
The Live Activity the NAS starts on iPhone and iPad when a Scalable position's Kurs is within 1 % of its Verkaufsorder's limit; defined in the Depot's own `GLOSSARY.md`. Lock Screen on both, Dynamic Island on iPhone. The app only draws what the NAS sends and never starts, updates or ends one itself (outside its Debug hook); a tap opens Portfolio.
Code: `Positionen/` (the Live Activity), `LimitnaeheAttributes` in `DepotKit`
_Avoid_: Kursalarm, Live-Aktivität (alone), Widget

**Start-Token**:
The ActivityKit push-to-start token the Depot-App registers on the Depot server (NAS) together with its Geräte-Token, so the NAS can start a Limitnähe while the app is closed.
_Avoid_: Geräte-Token, Push-Token

**Anmeldung**:
The Depot-App's login on the Depot's own login page (`/session/new`, Depot ADR 0032): one page in a web view that fills the screen before the tabs exist, e-mail and password, AutoFill offering the password. Afterwards the app holds only the Depot's session cookie, never the password (ADR 0011).
_Avoid_: Login (alone), Sign-in

**Geräte-Token**:
The APNs device token the Depot-App registers on the Depot server (NAS), which only the NAS reads to send App-Mitteilungen.
_Avoid_: Push-Token (that is the Depot's `push_api.token`)

**Positionen-Widget**:
The Depot-App's own Home Screen widget (a WidgetKit extension, small and medium): the most valuable positions from the Depot's Widget-API and how far each is up or down. Set up once with the Schlüssel on the Widget-Zugang screen; a tap opens the app. Hides its positions on a locked iPhone. Not the Depot's Scriptable widget, which shows the same data.
Code: `Positionen/`, `WidgetSummary`, `WidgetAPI`
_Avoid_: Widget (alone), Depot-Widget

**Widget-Zugang**:
The app's screen (a sheet, `depot-ios://widget-access`) where the Main Operator pastes the Schlüssel from the clipboard into the shared Keychain; it shows only whether it is stored. Also the Positionen-Widget's state "Zugang fehlt" when it has no Schlüssel or the Depot refuses it.
Code: `App/WidgetAccessView.swift`, `WidgetAccess`, `Keychain`

**Schlüssel**:
The Depot's Widget-Token (`widget_api.token`) as the Positionen-Widget uses it: pasted once on the Widget-Zugang screen, kept in the shared Keychain.
_Avoid_: Token (alone), Passwort

**Tab**:
One of the pages of the Depot-App's tab bar: one per link of the Depot's top navigation, read from the page (today Portfolio `/`, Charts `/charts`, Losers `/verlierer`), and last Status (`/status`), each showing only its own page. Carries the orange problem dot on Status when a Prüfung has a problem (ADR 0007, ADR 0010).
Code: `DepotTab`, `TabBarController`

**Menü**:
The items of the Depot's own ☰ (Trades, Dividenden, Wertpapiere, Steuern & Gebühren, …), read from the page, without the Tabs' pages; offered by the ☰ button at the top right of the Status Tab. Picking one opens it in the Menü-Sheet (ADR 0010).
Code: `DepotMenu`, `DepotMenus`
_Avoid_: Navigation, Seitenleiste, Mehr

**Menü-Sheet**:
The sheet over the current Tab that shows every Depot page that is no Tab's own: a Menü item, a link in a page, the „Analysten“ App-Mitteilung. Closed by ✕ or a swipe down; a link to a Tab's page closes it (ADR 0010).
Code: `TabBarController.newSheet()`, `shownSheet`, `sheetKey`
_Avoid_: Modal (alone), Popover
