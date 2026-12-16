# Journey: Open a PDF or the CSV export

Persona: the Main Operator. Screens: Status (document links under Importe and Abgelehnt), Steuern & Gebühren (Jahressteuerbescheinigung links), Trades (button „Export“), and the native preview.

## Behaviour

Links to `/dokumente/:id` (PDFs, `target=_blank`) and to `/trades.csv` (the CSV export) don't load in the web view. The app downloads them with the data store's cookies (the Depot's session cookie) into a temporary file named after the `Content-Disposition` filename (else the last path part), then shows it in QuickLook with the share sheet. The temporary file is deleted when the preview closes.

## Acceptance criteria

- **DF-1** Given Status or Steuern & Gebühren, when the Main Operator taps a document link, then the PDF opens in a native preview inside the app (not Safari), with a share button.
- **DF-2** Given Trades with a Zeitraum, when they tap „Export“, then `ausfuehrungen-<jahr|alle>.csv` opens in the preview with a share button (e.g. to Files or Numbers).
- **DF-3** Given a download that fails (network, 404, 500), then an alert says `file.failed`. Given a login answer instead of the file (a redirect to `/session/new`, 401, 403, an HTML page or another host), then no alert: the app reloads the page, which the Depot redirects to its login page, so the login screen takes over (AB-5) and returns to that page after the sign-in, and the next tap opens the file. A second login answer for the same file with no login in between shows `file.failed` instead of reloading again, so a lasting login answer never loops silently.
- **DF-4** Given the preview is closed, then the temporary file is gone.

## Kit tests

`LinkPolicy` sends `/dokumente/<id>` and any `*.csv` path of the Depot host to `.file`; the filename from `Content-Disposition` (`filename*=` and `filename=`) is a pure function with tests. `NativeAPI.classifyDownload` tells the file (a 200 from the Depot, not HTML) from a login answer (another host, 3xx, 401, 403, HTML) and a failure (404, 500, no answer) for DF-3, with tests. `PreviewFileStore` stages downloaded files into subfolders under `tmp/FilePreview`, removes the source file and empty subfolder if staging fails, deletes a staged file's subfolder idempotently on close, and wipes leftover folders on `cleanAll()` for DF-4, with tests.

## Checked on the simulator

- **2026-11-15** (iPhone simulator, `bin/stub-server` with `/__logout` and `/__basic_logout`, since replaced by the Depot's own login, ADR 0011): DF-3 login answer passed (Access login after `/__logout` then a PDF on Status; Basic Auth sheet after `/__basic_logout` then Trades › Export; then the file on the next tap).
- **2026-12-09** (iPhone 17 simulator on iOS 27.0, `PAGE_DELAY=2 bin/stub-server`): DF-4 passed across all four paths. Double-tapping `/dokumente/1` on Status during the 2 s delay sent one request, showed QuickLook cleanly, and emptied `tmp/FilePreview` on close. Programmatic dismissal via `debugOpenPath /trades?jahr=alle` emptied `tmp/FilePreview` immediately. Calling `/__basic_logout` then tapping `/dokumente/1` showed the Basic Auth sheet with no `CFNetworkDownload_*.tmp` left in `tmp/`. Terminating mid-preview and relaunching wiped `tmp/FilePreview` on startup.
