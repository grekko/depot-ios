# AGENTS.md

@docs/blueprint-rules.md

This repo builds the iPhone and iPad App Depot-App (display name "Depot"): the Depot-App for the Main Operator, bundle `de.grekko.depot-ios`, team `G42DG8HWAK`. It wraps the Depot web app (`~/scm/grekko.depot`, Project "Depot").

The App follows the `ios-app-pipeline` skill with only these Stages: Specification, Implementation, TestFlight (Audit, Design System, Journeys and Mockups are skipped: it shows the existing web UI). The current Stage is the `Stage:` line in `README.md`. The agreed v1 plan: `docs/plan.md`. Built from blueprint `rails-companion-ios`. The iPad layout is the blueprint's `reference/ipad.md`; a deviation goes into an ADR.

- The server side (Turbo on its pages, `/native/*` endpoints, path configuration, sending App-Mitteilungen from the NAS: Sync, Kursalarm, Analysten, Depot ADR 0022) belongs to the Depot Project; never edit `~/scm/grekko.depot` from here. Hand it over as a Handoff to "Depot"; the contract: the "Contract with Depot" section of `docs/spec/README.md`.

## Layout

`docs/plan.md`, `docs/spec/`, `docs/adr/`, `docs/briefs/`, `bin/` (helpers), `Packages/DepotKit`, `App/`, `Shared/` (glue compiled into the app and the extension), `Positionen/` (the Positionen-Widget extension), `project.yml`.

- `Depot.xcodeproj` is git-ignored and generated from `project.yml`. `bin/git-hooks/` regenerates it after every merge, commit and checkout (setup: the header of `bin/git-hooks/xcodegen`). Without the hooks, run `xcodegen generate` yourself.

## Where code goes

- Logic without UIKit or WebKit goes in `Packages/DepotKit`, test-first: `cd Packages/DepotKit && swift test --disable-sandbox --scratch-path ../../build/kit` (`--disable-sandbox`: SwiftPM's manifest sandbox can't start inside a sandboxed Session, which macOS refuses to nest; `bin/check` passes the same to `xcodebuild` as `'OTHER_SWIFT_FLAGS=$(inherited) -disable-sandbox'` and `-IDEPackageSupportDisableManifestSandbox=YES`).
- `App/` is glue only. Debug-only hooks live in `App/Debug/` (files named `Debug*.swift`, excluded from Release) behind `#if DEBUG`; `App/ReleaseHooks.swift` holds their empty Release counterparts.
- Release builds always use `https://depot.grekko.de`; Debug builds take `xcrun simctl spawn <udid> defaults write de.grekko.depot-ios baseURL http://127.0.0.1:<port>` (never a launch argument).
- Build with `-derivedDataPath build -clonedSourcePackagesDirPath build/SourcePackages`.
- Read the App log with `bin/simulator log <udid>` (`docs/blueprint-rules.md`).

## Simulators

- Run, stub and drive the App on a simulator: `docs/simulator-checks.md`.

## TestFlight

`bin/deploy` (the Blueprint's, through the shim; what this Project's `cc deploy --project` runs, on its own while Auto Deploy is on for the Project; with it off, by hand only, the Orchestrator running it after each merge) uploads a build when app code changed, sets What to Test from the commit subjects since the previous build, and waits until it is in the internal group: write each commit subject that changes app code as a plain sentence a tester understands. By hand: `bin/testflight` from a clean checkout; it runs `bin/release-gate` on the archive and stops before the upload if a check fails. After a manual `bin/testflight` upload only (`bin/deploy` already set What to Test and waited; running `--notes` after it overwrites its notes), write the build's notes to a file (a bullet list, one line per user-visible change since the previous build, in plain words) and run `bin/testflight-wait --build <number> --notes <file>` in the background; omit `--attach` for this TestFlight-only app.

## Ground rules

Coding agents write all code here. The glossary and the ADRs are how a human steers.

### Domain language: `GLOSSARY.md`

- Read it before naming anything. Terms of the Depot itself (Depot, Sync, Push, Import, Prüfung, …) mean what its own `GLOSSARY.md` says.
- Add a new term in the same change that introduces the concept. Keep the glossary to definitions only.

### Language

- Native strings in the app are German, like the Depot's UI, in a String Catalog. Repo docs are English.

### Colour

- The Main Operator has a red/green colour deficiency. In any native UI, show gain/loss and good/bad as cyan/orange (or blue/yellow), never green/red, with a sign, word or icon as the second signal, on a high-contrast background (`docs/spec/widget.md`).

### Secrets and private data

This repository is public (or prepared to be public). Never commit, stage or paste into any tracked file, commit message, test fixture or doc:

- Secrets, API keys, passwords, tokens, session cookies or signing material (`.p8`, `.p12`, `.cer`, `.pem`, `.key`, `.mobileprovision`, `.keychain-db`, `.env`).
- Personal or private-infrastructure data: personal email addresses, local user paths (`/Users/<name>`), private/LAN/Tailscale IPs, sibling private subdomains, or Cloudflare account/policy IDs.
- Real financial or portfolio data: real holdings, balances, statements, account numbers, or screenshots of the live Depot UI with real numbers. Use synthetic fixtures (`docs/spec/payloads/`, `bin/stub-server`) only.

**Where secrets live instead (never inside the repo):**

- App Store Connect API key and signing keychain: `~/.appstoreconnect/` (`config`, `private_keys/AuthKey_<ASC_KEY_ID>.p8`, `signing/`) or environment variables (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEYCHAIN`, `ASC_KEYCHAIN_PASSWORD`).
- `depot-widget-api-token`: read on the Mac with `~/.claude/skills/access/login read depot-widget-api-token`, always piped on or captured, never run bare (it prints the value).
- `depot-login`: the Main Operator's own sign-in to Depot; no Session reads it.
- APNs signing key: on the Depot server only; never copied into this repo or printed in logs.

**If a secret slips into a commit:**

- Stop immediately. Never "fix" it with a follow-up commit that merely deletes the line — git history still holds it.
- Tell the Main Operator at once so they can rotate or revoke the exposed credential first.
- If the commit has not been pushed yet, amend or rewrite it locally before pushing; if it has been pushed to a public remote, assume compromise, rotate first, then purge history (`git filter-repo`) and force-push only with the Main Operator's Go.

### Decisions: `docs/adr/`

- Read the ADRs that touch the area you are changing.
- Write a new ADR when a decision is hard to reverse, surprising without context, and the result of a real trade-off. Name it `NNNN-slug.md`, one past the highest number.
- Changing what an ADR decides, or what a glossary term means, needs the user's approval.

### Git

- Run `bin/check` (tests, Debug and Release builds, no Debug code in Release) before handing back; it must pass. It can run past the Bash tool's 600 s limit: run it with `run_in_background`.
- Workers commit on their worktree branch and push it with `~/scm/grekko.command-center/bin/cc push-branch`; they open no pull request. The Orchestrator reviews and merges it into `main` with `~/scm/grekko.command-center/bin/cc merge` (the Command Center Autonomy of this Project).
