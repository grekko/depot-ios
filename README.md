# Depot-App

A personal, single-user iPhone and iPad companion app for a self-hosted Depot web app (`depot.grekko.de`), built with Hotwire Native iOS, WidgetKit, and ActivityKit: the full web UI in native tabs and sheets, APNs notifications (App-Mitteilungen for Sync, Kursalarm, and Analysten), a Home Screen Positionen-Widget, a Limitnähe Live Activity, and native QuickLook previews for PDFs and CSV exports. Distributed via TestFlight only — not a general-purpose App Store product.

Stage: TestFlight (approved 2026-11-12; v1 done, TestFlight only)

## Local development & tests

Pure Swift logic (no UIKit/WebKit) lives in `Packages/DepotKit` and runs on macOS without a simulator or server:

```sh
cd Packages/DepotKit && swift test
```

To generate the Xcode project and build against the local stub server (`bin/stub-server` plays a synthetic Depot with no real data):

```sh
xcodegen generate
bin/stub-server
```

See `docs/plan.md` (plan), `GLOSSARY.md` (domain terms), `docs/adr/` (architecture decisions), `docs/spec/` (specification), `SECURITY.md` (security policy), and `LICENSE` (MIT License).
