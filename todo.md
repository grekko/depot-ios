# Your tasks (Main Operator)

Only steps nobody else can take. Workers and the Orchestrator do the rest. Tick a box when done and tell the Orchestrator.

## Now

- [x] **Create the APNs key.** Done 2026-11-08: Key ID `2KDWVWC8JA`, Sandbox & Production, at `~/.apns/depot/AuthKey_2KDWVWC8JA.p8` (mode 600).
- [x] **Create the app record in App Store Connect.** Done 2026-11-08: "Depot iOS", Apple ID `6832317499`, bundle `de.grekko.depot-ios` (App ID `6M669V7RF2`, Push Notifications on), primary language en-US.
- [x] **Cloudflare Access for depot.grekko.de.** Checked 2026-11-08 via the Cloudflare API, nothing to change: depot.grekko.de is in Access app "more dsm services" (app session 24h), whose reusable policy "Auth via E-Mail" (`466653d3`, email domain grekko.de, also on cc.grekko.de) sets `session_duration: 730h`, which overrides the app's; the only login method is One-time PIN.
- [x] **Approve the Depot Handoff** (Proposal #485): approved 2026-11-08 in the Orchestrator's chat; Worker depot-server-side-for-the-b8c1 builds it (Turbo, `/native/*`, App-Mitteilungen from `bin/push`).

## Later: the Orchestrator will ask

- [ ] **Turn on Time Sensitive Notifications for the app** (the API can't). Why: red Prüfungen and broken runs then break through Focus, as Pushover's priority 1 did; until then they arrive as normal notifications. developer.apple.com → Certificates, IDs & Profiles → Identifiers → **de.grekko.depot-ios** → check whether **Time Sensitive Notifications** is offered there (unconfirmed: the API doesn't list it); if so, tick it → Save; if not, tell the Orchestrator. Then tell the Orchestrator: a Worker deletes and remakes the profile "Depot iOS App Store", adds the entitlement and uploads a new build.

- [x] **Approve the Specification.** Approved 2026-11-08 as written.
- [x] **Approve the App Store Connect writes in one batch.** Approved 2026-11-08 in the Worker's chat: profile "Depot iOS App Store", TestFlight group "Main Operator" with you, build 1.0 (12) uploaded.
- [ ] **Once the Orchestrator says #485 is deployed: install from TestFlight, do the Anmeldung once and allow notifications.** Not before: the live Depot has no Turbo yet, so the app would show "Depot nicht erreichbar" on every page. Then the manual checks in `docs/spec/manual-checks.md`.
- [ ] **Merge approval** for any pull request, by name, once the app is past its first TestFlight build.

## Decided (2026-11-08)

See `docs/plan.md`: all 16 questions as recommended; own APNs key `2KDWVWC8JA`.
