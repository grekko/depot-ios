# Your tasks (Main Operator)

Only steps nobody else can take. Workers and the Orchestrator do the rest. Tick a box when done and tell the Orchestrator.

## Now

- [x] **Create the APNs key.** Done 2026-11-08: Key ID `2KDWVWC8JA`, Sandbox & Production, at `~/.apns/depot/AuthKey_2KDWVWC8JA.p8` (mode 600).
- [ ] **Create the app record in App Store Connect** (the API can't). appstoreconnect.apple.com → Apps → **+** → New App → iOS, name "Depot" (or "Depot iOS" if taken), language German, Bundle ID: register `de.grekko.depot-ios` first if it isn't offered (developer.apple.com → Identifiers → **+** → App IDs → App, explicit `de.grekko.depot-ios`, tick **Push Notifications**), SKU `depot-ios`, Full Access.
- [ ] **Cloudflare Access for depot.grekko.de** (Zero Trust → Access → Applications → the depot.grekko.de app): Session Duration **730 hours**; Login methods include **One-time PIN** (Google login fails inside the app's web view).
- [ ] **Approve the Depot Handoff** on the Depot card (Turbo, `/native/*`, App-Mitteilungen from `bin/push`).

## Later: the Orchestrator will ask

- [ ] **Approve the Specification.**
- [ ] **Approve the App Store Connect writes in one batch** (auto mode refuses them for Workers): Push capability on `de.grekko.depot-ios` (if not ticked above), App Store provisioning profile, internal TestFlight group with you in it, the first `bin/testflight` upload.
- [ ] **Install from TestFlight, do the Anmeldung once** (Access PIN, then Depot user and password) and **allow notifications**.
- [ ] **Merge approval** for any pull request, by name, once the app is past its first TestFlight build.

## Decided (2026-11-08)

See `docs/plan.md`: all 16 questions as recommended; own APNs key `2KDWVWC8JA`.
