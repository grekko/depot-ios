# Glossary

Terms of the Depot iOS app. Terms of the Depot itself (Depot, Push, Täglicher Push, Import, Prüfung, Status, Verkaufsvormerkung, …) are defined in the Depot's `GLOSSARY.md` (`~/scm/grekko.depot`) and mean the same here. Terms are German like the Depot's; definitions English.

**Depot-App**:
The Main Operator's iPhone app for the Depot: the whole web UI through Hotwire Native, plus App-Mitteilungen. Used by the Main Operator alone, installed through TestFlight.
_Avoid_: iOS client, wrapper, Depot (that is one securities account)

**App-Mitteilung**:
A notification the Mac sends to the Depot-App after a Push run with `bin/push --notify` (by hand only: the Täglicher Push was retired on 14.11.2026, Depot ADR 0017), with the same content as its Pushover message: what an Import changed, every red Prüfung, a Konflikt, or a broken run. Tapping it opens Status.
_Avoid_: Push (in the Depot that is the Mac→NAS upload), Pushover-Nachricht

**Anmeldung**:
The Depot-App's one-time two-step login: the Cloudflare Access login in a web view, then a native sheet asking for the Depot's Basic Auth user and password. Afterwards the app holds only the cookies (`CF_Authorization`, `depot_auth`), never the password.
_Avoid_: Login (alone), Sign-in

**Geräte-Token**:
The APNs device token the Depot-App registers on the Depot server (NAS), which `bin/push --notify` reads to send App-Mitteilungen.
_Avoid_: Push-Token (that is the Depot's `push_api.token`)

**Positionen-Widget**:
The Depot-App's own Home Screen widget (a WidgetKit extension, small and medium): the most valuable positions from the Depot's Widget-API and how far each is up or down. Set up once with the Schlüssel; a tap opens the app. Not the Depot's Scriptable widget, which shows the same data.
Code: `Positionen/`, `WidgetSummary`, `WidgetAPI`
_Avoid_: Widget (alone), Depot-Widget

**Schlüssel**:
What the Positionen-Widget's "Widget bearbeiten" sheet calls the Depot's Widget-Token (`widget_api.token`), pasted once on the iPhone.
_Avoid_: Token (alone), Passwort
