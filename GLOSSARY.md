# Glossary

Terms of the Depot iOS app. Terms of the Depot itself (Depot, Push, Täglicher Push, Import, Prüfung, Status, Verkaufsvormerkung, …) are defined in the Depot's `GLOSSARY.md` (`~/scm/grekko.depot`) and mean the same here. Terms are German like the Depot's; definitions English.

**Depot-App**:
The Main Operator's iPhone app for the Depot: the whole web UI through Hotwire Native, plus App-Mitteilungen. Used by the Main Operator alone, installed through TestFlight.
_Avoid_: iOS client, wrapper, Depot (that is one securities account)

**App-Mitteilung**:
A notification the Depot sends to the Depot-App, from one of two senders: the Mac after a manual Push with `bin/push --notify` (Depot ADR 0017), saying what an Import changed, every red Prüfung, a Konflikt, or a broken run (a tap opens Status); and the NAS as a Kursalarm (Depot ADR 0018; a tap opens Portfolio).
_Avoid_: Push (in the Depot that is the Mac→NAS upload), Pushover-Nachricht

**Kursalarm**:
An App-Mitteilung the NAS sends when a held security's Heute reaches a further 2 % step up or down on a Handelstag; defined in the Depot's own `GLOSSARY.md`. Its target is Portfolio (`path: "/"`), the app's start page, so a tap mostly lands on the page already open and reloads it in place.

**Anmeldung**:
The Depot-App's one-time two-step login: the Cloudflare Access login in a web view, then a native sheet asking for the Depot's Basic Auth user and password. Afterwards the app holds only the cookies (`CF_Authorization`, `depot_auth`), never the password.
_Avoid_: Login (alone), Sign-in

**Geräte-Token**:
The APNs device token the Depot-App registers on the Depot server (NAS), which `bin/push --notify` (over the push API) and the Kursalarm (on the NAS itself) read to send App-Mitteilungen.
_Avoid_: Push-Token (that is the Depot's `push_api.token`)

**Positionen-Widget**:
The Depot-App's own Home Screen widget (a WidgetKit extension, small and medium): the most valuable positions from the Depot's Widget-API and how far each is up or down. Set up once with the Schlüssel; a tap opens the app. Not the Depot's Scriptable widget, which shows the same data.
Code: `Positionen/`, `WidgetSummary`, `WidgetAPI`
_Avoid_: Widget (alone), Depot-Widget

**Schlüssel**:
What the Positionen-Widget's "Widget bearbeiten" sheet calls the Depot's Widget-Token (`widget_api.token`), pasted once on the iPhone.
_Avoid_: Token (alone), Passwort
