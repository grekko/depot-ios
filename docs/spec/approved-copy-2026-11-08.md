# Approved copy: Depot-App v1

Part of `docs/spec/README.md`. New copy approvals go here until `bin/md-size` warns.

## 2026-11-08

Specification approved 2026-11-08 as written, with its defaulted questions and copy ("approve spec").

### Anmeldung and browsing the web UI (`anmeldung-and-browse.md`)

| Key | Text | Where |
|---|---|---|
| App display name | Depot | Home Screen |
| `login.title` | Bei Depot anmelden | Basic Auth sheet title |
| `login.user` | Benutzer | Field label |
| `login.password` | Passwort | Field label |
| `login.submit` | Anmelden | Button |
| `login.failed` | Benutzer oder Passwort stimmt nicht. | Under the fields after a 401 |
| `error.offline.title` | Depot nicht erreichbar | Connection error screen |
| `error.offline.body` | Prüfe die Verbindung und versuch es noch einmal. | Connection error screen |
| `error.retry` | Erneut versuchen | Connection error screen |

### Open a PDF or the CSV export (`files.md`)

| Key | Text | Where |
|---|---|---|
| `file.failed` | Datei konnte nicht geladen werden. | Alert when a PDF or CSV download fails |

## 2026-11-15

Copy approved 2026-11-15 (Main Operator: "yes approve both").

### The Positionen-Widget on the Home Screen (`widget.md`)

| Key | Text | Where |
|---|---|---|
| `widget.stale` | %@ · nicht aktualisiert | Widget footer, medium, offline (%@ is the last answer's time, with the date when not today: "13.11. 17:04") |
| `widget.stale.small` | nicht aktualisiert | Widget footer, small, offline: a line of its own above time and total |

## 2026-12-03

Copy approved 2026-12-03 with the native tab bar and ☰ menu (ADR 0006; screenshots approved the same day; the three `tab.*` strings are gone since ADR 0007, the tab titles are the web's).

### Anmeldung and browsing the web UI (`anmeldung-and-browse.md`)

| Key | Text | Where |
|---|---|---|
| `menu.label` | Menü | Title of the ☰ tab (AB-16, AB-20; ADR 0008) |
| `menu.label.problems` | Menü, Probleme | VoiceOver label of the ☰ tab with the orange dot, iPhone (AB-18) |
| `menu.item.problems` | %@, Probleme | VoiceOver label of the ☰ list's item with the dot (%@ is its title from the Depot: "Status, Probleme") |
