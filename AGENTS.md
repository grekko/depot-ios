# AGENTS.md

This repo builds the iPhone App Depot iOS (display name "Depot"): the Depot-App for the Main Operator, bundle `de.grekko.depot-ios`, team `G42DG8HWAK`. It wraps the Depot web app (`~/scm/grekko.depot`, Project "Depot").

The App follows the `ios-app-pipeline` skill with only these Stages: Specification, Implementation, TestFlight (Audit, Design System, Journeys and Mockups are skipped: it shows the existing web UI). The current Stage is the `Stage:` line in `README.md`. The agreed v1 plan: `docs/plan.md`.

- Each Stage ends when the user approves its output. Update the `Stage:` line in the same commit as the approval.
- The server side (Turbo on its pages, `/native/*` endpoints, path configuration, sending App-Mitteilungen from `bin/push`) belongs to the Depot Project; never edit `~/scm/grekko.depot` from here. Hand it over as a Handoff to "Depot"; its contract lives in `docs/briefs/`.

## Layout

`docs/plan.md`, `docs/spec/`, `docs/adr/`, `docs/briefs/`, `bin/` (helpers), `Packages/DepotKit`, `App/`, `Positionen/` (the Positionen-Widget extension), `project.yml` (`xcodegen generate`; the `.xcodeproj` is git-ignored).

## Where code goes

- Logic without UIKit or WebKit goes in `Packages/DepotKit`, test-first: `cd Packages/DepotKit && swift test --scratch-path ../../build/kit`.
- `App/` is glue only. Debug-only hooks live in `App/Debug/` behind `#if DEBUG`.
- Build with `-derivedDataPath build -clonedSourcePackagesDirPath build/SourcePackages`.
- Never run `simctl launch --console`; read logs with `xcrun simctl spawn <udid> log show`.

## Checking on the simulator

1. Simulator: iOS 26.5 with an iPhone 17, `xcrun simctl create "<name> iPhone 17" com.apple.CoreSimulator.SimDeviceType.iPhone-17 com.apple.CoreSimulator.SimRuntime.iOS-26-5`. As of 2026-11 this Mac lists iOS 27.0 and 27.1 but refuses to create any device on them ("Unable to create a device", also for iPhone 18 Pro); check `xcrun simctl list runtimes` only after an Xcode update.
2. `bin/stub-server` (plays depot.grekko.de with Turbo, Cloudflare Access on 127.0.0.1 and Basic Auth `depot`/`stub`). Give it no port: other Workers' stubs hold fixed ones, so it binds a free port and prints it on its first line (`Stub Depot on http://localhost:<port> …`), which lands in the background task's output file: read that once. Start it with `run_in_background` and stop it with TaskStop (auto mode refuses `pkill`).
3. Point Debug builds at it: `xcrun simctl spawn <udid> defaults write de.grekko.depot-ios baseURL http://localhost:<port>`. The Positionen-Widget can't read those defaults: build with `DEPOT_BASE_URL=http://localhost:<port>` (never 127.0.0.1, the fake Access).
4. Pushes: `xcrun simctl push <udid> de.grekko.depot-ios docs/spec/payloads/<name>.apns`.
5. Taps: `MCP_DEVICE=<udid> python3 bin/mcp.py <tool> '<json>'` (mobile-mcp, sandbox off). Taps on notifications (banner, Lock Screen, Notification Centre) don't reach the app this way; check those on the iPhone.
6. Logs: `xcrun simctl spawn <udid> log show --info --predicate 'subsystem == "de.grekko.depot-ios"'`.

## TestFlight

`bin/make-profiles` (once), `bin/testflight-group` (once), then `bin/testflight` from a clean checkout. The first two are App Store Connect writes auto mode refuses for Sessions: the Main Operator approves them.

## Ground rules

Coding agents write all code here. The glossary and the ADRs are how a human steers.

### Domain language: `GLOSSARY.md`

- Read it before naming anything. Terms of the Depot itself (Depot, Täglicher Push, Push, Import, Prüfung, …) mean what its own `GLOSSARY.md` says.
- Add a new term in the same change that introduces the concept. Keep the glossary to definitions only.

### Language

- Native strings in the app are German, like the Depot's UI, in a String Catalog. Repo docs are English.

### Decisions: `docs/adr/`

- Read the ADRs that touch the area you are changing.
- Write a new ADR when a decision is hard to reverse, surprising without context, and the result of a real trade-off. Name it `NNNN-slug.md`, one past the highest number.
- Changing what an ADR decides, or what a glossary term means, needs the user's approval.

### Git

- Workers commit on their worktree branch and push it with `cc push-branch`; they open no pull request. The Orchestrator reviews and merges it into `main` with `cc merge` (the Command Center Autonomy of this Project).
