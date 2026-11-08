# Your tasks (Main Operator)

Only steps nobody else can take. Workers and the Orchestrator do the rest. Tick a box when done and tell the Orchestrator.

## Now

- [x] **Create the APNs key.** Done 2026-11-08: Key ID `2KDWVWC8JA`, Sandbox & Production, at `~/.apns/depot/AuthKey_2KDWVWC8JA.p8` (mode 600).
- [ ] **Create the app record in App Store Connect** (the API can't). appstoreconnect.apple.com → Apps → **+** → New App → iOS, name "Depot" (or "Depot iOS" if taken), language German, Bundle ID `de.grekko.depot-ios` (App ID "Depot iOS" already registered, Push Notifications on: checked 2026-11-08), SKU `depot-ios`, Full Access.
- [ ] **Cloudflare Access for depot.grekko.de** (Zero Trust → Access → Applications → the depot.grekko.de app): Session Duration **730 hours**; Login methods include **One-time PIN** (Google login fails inside the app's web view).
- [x] **Approve the Depot Handoff** (Proposal #485): approved 2026-11-08 in the Worker's chat (the dashboard's Approve didn't work for you) (Turbo, `/native/*`, App-Mitteilungen from `bin/push`).

## Later: the Orchestrator will ask

- [x] **Approve the Specification.** Approved 2026-11-08 as written.
- [ ] **Approve the App Store Connect writes in one batch** (auto mode refuses them for Workers): App Store provisioning profile, internal TestFlight group with you in it, the first `bin/testflight` upload.
- [ ] **Install from TestFlight, do the Anmeldung once** (Access PIN, then Depot user and password) and **allow notifications**.
- [ ] **Merge approval** for any pull request, by name, once the app is past its first TestFlight build.

## Decided (2026-11-08)

See `docs/plan.md`: all 16 questions as recommended; own APNs key `2KDWVWC8JA`.
