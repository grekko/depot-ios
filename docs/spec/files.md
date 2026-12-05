# Journey: Open a PDF or the CSV export

Persona: the Main Operator. Screens: Status (document links under Importe and Abgelehnt), Steuern & Gebühren (Jahressteuerbescheinigung links), Trades (button „Export“), and the native preview.

## Behaviour

Links to `/dokumente/:id` (PDFs, `target=_blank`) and to `/trades.csv` (the CSV export) don't load in the web view. The app downloads them with the data store's cookies (`CF_Authorization`, `depot_auth`) into a temporary file named after the `Content-Disposition` filename (else the last path part), then shows it in QuickLook with the share sheet. The temporary file is deleted when the preview closes.

## Acceptance criteria

- **DF-1** Given Status or Steuern & Gebühren, when the Main Operator taps a document link, then the PDF opens in a native preview inside the app (not Safari), with a share button.
- **DF-2** Given Trades with a Zeitraum, when they tap „Export“, then `ausfuehrungen-<jahr|alle>.csv` opens in the preview with a share button (e.g. to Files or Numbers).
- **DF-3** Given a download that fails (network, 404, 500), then an alert says `file.failed`. Given a login answer instead of the file (a redirect to Access, 401 Basic Auth, 403, an HTML page or another host), then no alert: the app reloads the page, which runs the Anmeldung step that is missing (the Access login, which returns to that page, or the sheet "Bei Depot anmelden"), and the next tap opens the file. A second login answer for the same file with no login in between shows `file.failed` instead of reloading again, so a lasting login answer never loops silently.
- **DF-4** Given the preview is closed, then the temporary file is gone.

## Kit tests

`LinkPolicy` sends `/dokumente/<id>` and any `*.csv` path of the Depot host to `.file`; the filename from `Content-Disposition` (`filename*=` and `filename=`) is a pure function with tests. `NativeAPI.classifyDownload` tells the file (a 200 from the Depot, not HTML) from a login answer (another host, 3xx, 401, 403, HTML) and a failure (404, 500, no answer) for DF-3, with tests.

## Checked on the simulator

- **2026-11-15** (iPhone simulator, `bin/stub-server` with `/__logout` and `/__basic_logout`): DF-3 login answer passed (Access login after `/__logout` then a PDF on Status; Basic Auth sheet after `/__basic_logout` then Trades › Export; then the file on the next tap).
