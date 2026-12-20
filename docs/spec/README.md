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

## Contract with Depot

The server side is the contract with the Project "Depot": the Handoffs in `docs/briefs/` (`handoff-depot-native.md`, `handoff-depot-native-nav.md`, `handoff-depot-verlierer-sheet.md`), plus `path-configuration.md`. Until it is live, the app is checked against `bin/stub-server`.

## Copy awaiting approval

None.
