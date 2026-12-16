# Your tasks (Main Operator)

Only steps nobody else can take. Workers and the Orchestrator do the rest. Tick a box when done and tell the Orchestrator.

## Now

- [ ] **Put the Depot's password where the phone's AutoFill finds it, before check 27 in `docs/spec/manual-checks.md`.** The app signs in on the Depot's own login page now (ADR 0011). The password lives only in the Mac's Keychain item `depot-login` (32 random characters): save it in 1Password or iCloud Keychain as a login for `depot.grekko.de`, with the Depot's e-mail address, so AutoFill offers it on the phone.
- [ ] **Run the open device checks in `docs/spec/manual-checks.md`** on build 1.0 (216): iPhone and iPad checks 22, 23, 24; iPhone (or iPad) check 18; iPhone checks 10, 13, 14, 15, 26; iPad checks 19, 20, 21.
- [x] **Create the APNs key.** Done 2026-11-08: Key ID `2KDWVWC8JA`, Sandbox & Production, at `~/.apns/depot/AuthKey_2KDWVWC8JA.p8` (mode 600).
- [x] **Create the app record in App Store Connect.** Done 2026-11-08: "Depot iOS", Apple ID `6832317499`, bundle `de.grekko.depot-ios` (App ID `6M669V7RF2`, Push Notifications on), primary language en-US.
- [x] **Cloudflare Access for depot.grekko.de.** Checked 2026-11-08 via the Cloudflare API, nothing to change: depot.grekko.de is in Access app "more dsm services" (app session 24h), whose reusable policy "Auth via E-Mail" (`466653d3`, email domain grekko.de, also on cc.grekko.de) sets `session_duration: 730h`, which overrides the app's; the only login method is One-time PIN.
- [x] **Approve the Depot Handoff** (Proposal #485): approved 2026-11-08 in the Orchestrator's chat; Worker depot-server-side-for-the-b8c1 builds it (Turbo, `/native/*`, App-Mitteilungen from `bin/push`).

## Later: the Orchestrator will ask

- [x] **Turn on Time Sensitive Notifications for the app.** Skipped 2026-11-11: the Main Operator decided red Prüfungen and broken runs arrive as normal notifications and don't break through Focus.

- [x] **Approve the Specification.** Approved 2026-11-08 as written.
- [x] **Approve the App Store Connect writes in one batch.** Approved 2026-11-08 in the Worker's chat: profile "Depot iOS App Store", TestFlight group "Main Operator" with you, build 1.0 (12) uploaded.
- [x] **Once the Orchestrator says #485 is deployed: install from TestFlight, do the Anmeldung once and allow notifications.** Then the manual checks in `docs/spec/manual-checks.md`. Done 2026-11-12: checks 1 to 8 and 10 passed on build 1.0 (43); later passes are recorded in `docs/spec/manual-checks.md`.
- [x] **Approve the TestFlight Stage.** Approved 2026-11-12.

## Decided (2026-11-08)

See `docs/plan.md`: all 16 questions as recommended; own APNs key `2KDWVWC8JA`.
