Depot: server side for the Depot-App (iPhone, Hotwire Native): Turbo Drive, /native endpoints, App-Mitteilungen from bin/push

Note, 19.11.2026: the Mac sender, `bin/push` and the push-API device reads below are retired; the NAS sends every App-Mitteilung (Depot ADR 0022). Kept as handed over.

Why: the Main Operator agreed v1 of an iPhone app for the Depot on 2026-11-08 (repo `grekko/depot-ios`, Project "Depot iOS"). It shows the Depot's web UI through Hotwire Native and replaces the Täglicher Push's Pushover message with App-Mitteilungen. The app is built in parallel against the contract below.

## Agreed with the Main Operator (do not reopen)

Read in `~/scm/depot-ios` (worktree branch `worktree-depot-ios-plan-v1-of-the-depot-b0db` until merged): `docs/plan.md`, `GLOSSARY.md` (Depot-App, App-Mitteilung, Anmeldung, Geräte-Token), `docs/adr/0001`–`0003`.
- **Turbo Drive on every page** (iOS ADR 0001). Hotwire Native reports `pageLoadFailed` on a page without `window.Turbo`. Write a Depot ADR for it. How Turbo is loaded (turbo-rails with importmap, or its asset through propshaft) is yours to pick.
- **Anmeldung needs no server change** (iOS ADR 0002): the app sends one request with `Authorization: Basic` plus the Access cookie and keeps the `depot_auth` cookie `ApplicationController#persist_auth_cookie` sets. Keep that behaviour as it is.
- **App-Mitteilungen are sent from the Mac** by `bin/push --notify` (iOS ADR 0003), with the Depot's own APNs key at `~/.apns/depot/AuthKey_2KDWVWC8JA.p8` (Key ID `2KDWVWC8JA`, team `G42DG8HWAK`, Sandbox & Production). Not in `~/.apns/` directly: the Command Center's `Apns` takes the first `~/.apns/AuthKey_*.p8`. Never print or copy the key; the NAS never gets it.
- **Pushover in parallel for 7 days** from the first App-Mitteilung APNs accepted, then off for Depot messages, but only if a Geräte-Token was registered and App-Mitteilungen were delivered in that time; otherwise Pushover stays on.
- **Glossary:** "Push" stays the Mac→NAS upload. Add App-Mitteilung and Geräte-Token to the Depot's `GLOSSARY.md`, pointing to the iOS repo.

## Work

1. **Turbo Drive** on every page.
   - Inline scripts in `layouts/application`, `portfolio/show` and `status/show` must keep working after a Turbo visit, without stacking `document`/`window` listeners per visit (move them to `<head>` or guard them; `pageshow` becomes `turbo:load`).
   - Every non-GET form ends in a redirect (or a 422 render on error), never a 200 render. That already holds for `status#*` and `sale_earmarks#*`; keep it.
   - **Fast, idempotent submits:** Command Center iOS lost the 303 of a submit that took 9–11 s; the form came back unchanged and the Main Operator tapped twice. Neu aufbauen and Upload should answer within a few seconds (start the Import after responding, Status shows it running) and refuse a second one while one runs.
   - Links to PDFs (`dokumente/:id`, `target=_blank`) and the CSV export (`/trades.csv`) stay as they are; the app opens them natively.
2. **`GET /native/path_configuration/ios.json`**, served from a controller (production caches `public/` for a year), behind Access and Basic Auth like every page:
   ```json
   { "settings": {},
     "rules": [
       { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } },
       { "patterns": ["^/$"], "properties": { "presentation": "clear_all" } } ] }
   ```
   The app bundles a copy. When reviewing a change to either copy, compare the candidate server response with the intended app checkout using `bin/check-path-configuration <response.json>` in Depot iOS. Before rollout, compare the saved server response with the intended app checkout and record the match or differing rule in the Handoff. Preserve the app-first order whenever a server rule needs a newer build: install it on every device before publishing that rule.
3. **`POST /native/devices`** with JSON `{apns_token, environment: "sandbox"|"production"}`: upsert per token (lowercase hex, 32–200 hex chars), 204; 422 bad input; 415 without `Content-Type: application/json`. Authenticated like every page (Access + the `depot_auth` cookie); skip CSRF on `/native/*` only. The app posts on every launch after the Anmeldung.
4. **Push API for `bin/push`** (bearer `push_api.token`, like `/api/v1/documents`): `GET /api/v1/devices` → `[{apns_token, environment}]`, and `DELETE /api/v1/devices/:apns_token` for a token APNs answers 410/BadDeviceToken/DeviceTokenNotForTopic for. The widget token opens neither.
5. **App-Mitteilung from `bin/push --notify`**: wherever `PushNotice.deliver` runs, also send the same `[title, message, priority]` over APNs to every Geräte-Token. The Command Center's `app/models/apns.rb` (HTTP/2 through `/usr/bin/curl`, ES256 provider token cached ~50 min in a 0600 file) is a model.
   - Topic `de.grekko.depot-ios`; host by the token's environment.
   - Payload: `aps.alert.title`, `aps.alert.body` (the PushNotice message; cut to ~1000 chars), `aps.sound` `default`, `aps.thread-id` `depot`, `aps.interruption-level` `time-sensitive` for priority 1 else `active`; custom `path` `"/status"`.
   - A failing APNs send must not stop Pushover in the overlap, nor fail the run silently: log it.
   - The launchd wrapper (`depot-push`) runs it; `~/.apns/depot/` is not a protected folder.
6. ADR, GLOSSARY terms, tests: Turbo (request tests still 200; a system or JS check that a second visit doesn't double the menu/chart listeners), `/native/*` (auth, 415, 422, upsert), push API (token scoping), payload building and the Pushover cutover rule.

## Context

- The Command Center did the same for its app: `~/scm/grekko.command-center` `app/controllers/native/*`, `app/models/apns.rb`, its ADR 0019; and `~/scm/command-center-ios/docs/briefs/handoff-command-center-app-pushes.md` for the contract shape.
- Cloudflare Access session 730 h and the One-time PIN login for depot.grekko.de are the Main Operator's steps (`~/scm/depot-ios/todo.md`); no change needed for the `/native/*` paths, which stay behind Access.

## Done when

A draft pull request in the Depot repo with Turbo on every page, the endpoints, the APNs sender in `bin/push --notify`, the Pushover cutover, the ADR and GLOSSARY terms and their tests; deployed to the NAS once the Main Operator merges it; the Handback names anything that changed in this contract.
