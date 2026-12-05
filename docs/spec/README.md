# Specification: Depot-App v1

Stage 5 of the `ios-app-pipeline` Blueprint. Design System, Journeys, Mockups and Audit are skipped (`docs/plan.md`): the app shows the existing Depot web UI, so the "screens" below are live pages of depot.grekko.de and the only Persona is the Main Operator. There are no Mockups, so the Journey specs have no "Mockup deltas".

## Files

| Journey | File | Prefix |
|---|---|---|
| Anmeldung and browsing the web UI | `anmeldung-and-browse.md` | `AB` |
| Open an App-Mitteilung | `app-mitteilung.md` | `AM` |
| Open a PDF or the CSV export | `files.md` | `DF` |
| The Positionen-Widget on the Home Screen | `widget.md` | `PW` |
| The Limitnähe Live Activity and its Start-Token | `limitnaehe.md` | `LN` |

Companion files: `decisions.md` (specification decisions and defaulted questions), `approved-copy-2026-11-08.md` (approved native strings by date and Journey), `path-configuration.md` (Hotwire Native path rules), `manual-checks.md` (open and passed checks on the iPhone and iPad). A spec nearing 50 KB (`bin/md-size` warns at 48 KB) splits at its headings into parts flat beside it.

The server side is the contract in `docs/briefs/handoff-depot-native.md` (Handoff to "Depot"), plus `path-configuration.md`. Until it is live, the app is checked against `bin/stub-server`.

## Copy awaiting approval

| Key | Text | Where |
|---|---|---|
| `widget.name` | Positionen | Widget gallery, Widget bearbeiten |
| `widget.description` | Die wertvollsten Positionen und wie weit sie im Plus oder Minus sind. | Widget gallery, Widget bearbeiten |
| `widget.key` | Schlüssel | Widget bearbeiten, the token field |
| `widget.needsKey` | Schlüssel fehlt oder falsch | Widget, no or wrong Schlüssel |
| `widget.needsKey.detail` | Lange drücken › Widget bearbeiten | Widget, under it |
| `widget.offline` | Depot nicht erreichbar | Widget, offline and no earlier answer |
| `widget.offline.detail` | Neuer Versuch in 15 Minuten | Widget, under it |
| `widget.empty` | Keine Positionen | Widget, the Depot sends none |
| (missing value) | – | Widget, the en dash as the Depot's `Fmt` (Depot ADR 0015 rule 7) |
| `limitnaehe.near` | %@ bis Limit | Limitnähe, the headline while near (%@ is the distance with its sign: „−0,4 % bis Limit“) |
| `limitnaehe.reached` | Limit erreicht | Limitnähe, the headline when the Kurs reached the limit (never „verkauft“) |
| `limitnaehe.orderGone` | Verkaufsorder nicht mehr offen | Limitnähe, the headline after the end |
| `limitnaehe.stale` | Kurs von %@, veraltet | Limitnähe, the headline when the system marks it stale (%@ is the time of the Kurs: „Kurs von 14:32, veraltet“) |
| `limitnaehe.price` / `limitnaehe.limit` | Kurs / Limit | Limitnähe, the labels of the two figures; „Limit“ also names the bar's right end |
| `limitnaehe.reached.compact` / `.stale.compact` / `.orderGone.compact` | erreicht / veraltet / beendet | Limitnähe, the compact Dynamic Island's right side in place of the distance |
