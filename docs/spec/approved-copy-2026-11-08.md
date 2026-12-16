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
| `menu.label` | Menü | VoiceOver label of the ☰ button on the Status tab (AB-20; ADR 0010; until then the ☰ tab's title) |

`menu.label.problems` („Menü, Probleme“) and `menu.item.problems` („%@, Probleme“) are gone since ADR 0010.

## 2026-12-05

Copy approved 2026-12-05 (Main Operator: "Approve all 15 rows as they are", Needs you entry m0vh).

### The Positionen-Widget on the Home Screen (`widget.md`)

| Key | Text | Where |
|---|---|---|
| `widget.name` | Positionen | Widget gallery |
| `widget.description` | Die wertvollsten Positionen und wie weit sie im Plus oder Minus sind. | Widget gallery |
| `widget.offline` | Depot nicht erreichbar | Widget, offline and no earlier answer |
| `widget.offline.detail` | Neuer Versuch in 15 Minuten | Widget, under it |
| `widget.empty` | Keine Positionen | Widget, the Depot sends none |
| (missing value) | – | Widget, the en dash as the Depot's `Fmt` (Depot ADR 0015 rule 7) |

`widget.key`, `widget.needsKey` and `widget.needsKey.detail` are gone since 2026-12-16: the Schlüssel is pasted on Widget-Zugang (see 2026-12-16 below).

### The Limitnähe Live Activity and its Start-Token (`limitnaehe.md`)

| Key | Text | Where |
|---|---|---|
| `limitnaehe.near` | %@ bis Limit | Limitnähe, the headline while near (%@ is the distance with its sign: „−0,4 % bis Limit“) |
| `limitnaehe.reached` | Limit erreicht | Limitnähe, the headline when the Kurs reached the limit (never „verkauft“) |
| `limitnaehe.orderGone` | Verkaufsorder nicht mehr offen | Limitnähe, the headline after the end |
| `limitnaehe.stale` | Kurs von %@, veraltet | Limitnähe, the headline when the system marks it stale (%@ is the time of the Kurs: „Kurs von 14:32, veraltet“) |
| `limitnaehe.price` / `limitnaehe.limit` | Kurs / Limit | Limitnähe, the labels of the two figures; „Limit“ also names the bar's right end |
| `limitnaehe.reached.compact` / `.stale.compact` / `.orderGone.compact` | erreicht / veraltet / beendet | Limitnähe, the compact Dynamic Island's right side in place of the distance |

## 2026-12-10

Copy approved 2026-12-10 with ADR 0010 (Main Operator: "Yes to all", grilling Q11).

### Anmeldung and browsing the web UI (`anmeldung-and-browse.md`)

| Key | Text | Where |
|---|---|---|
| `status.label` | Status | Title of the Status tab (AB-16) |
| `status.label.problems` | Status, Probleme | VoiceOver label of the Status tab with the orange dot, iPhone (AB-18) |

## 2026-12-16

Copy approved 2026-12-16 (Main Operator: "approve the widget wording as is", "approve the Widget-Zugang wording as is").

### The Positionen-Widget without access (`widget.md`, PW-2)

| Key | Text | Where |
|---|---|---|
| `widget.needsAccess` | Zugang fehlt | Widget, no Schlüssel or the Depot refuses it |
| `widget.needsAccess.detail` | Tippen, um den Schlüssel einzusetzen | Widget, under it |

### Widget-Zugang (`widget.md`, WA-1 to WA-3)

| Key | Text | Where |
|---|---|---|
| `access.title` | Widget-Zugang | Title of the sheet |
| `access.body` | Kopiere am Mac den Zugang in die Zwischenablage und setze ihn hier ein. Der Wert bleibt nur im Schlüsselbund dieses iPhones. | Text at the top |
| `access.token` | Schlüssel | The row's label |
| `access.stored` | gespeichert | The row's value, with a check mark |
| `access.missing` | fehlt | The row's value, with a minus sign |
| `access.saved` | Gespeichert. | Under the paste button after a save |
| `access.invalid` | Die Zwischenablage enthält keinen Zugang (eine Zeile). | Under the paste button, nothing or more than one line pasted |
| `access.failed` | Nicht gespeichert: Der Schlüsselbund hat abgelehnt. Bitte erneut einsetzen. | Under the paste button, the Keychain refused |
| `access.done` | Fertig | Button that closes the sheet |
