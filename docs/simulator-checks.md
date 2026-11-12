# Checking on the simulator

How to run and check the App on a simulator. Logic in `Packages/DepotKit` is checked with `swift test` instead.

1. Simulator: iOS 26.5 with an iPhone 17, `xcrun simctl create "<name> iPhone 17" com.apple.CoreSimulator.SimDeviceType.iPhone-17 com.apple.CoreSimulator.SimRuntime.iOS-26-5`. A newer runtime that `simctl list runtimes` lists may still refuse to create a device: see G-XC-12 in the `ios-app-pipeline` skill (`reference/gotchas-xcode.md`).
2. `bin/stub-server` (plays depot.grekko.de with Turbo, Cloudflare Access on 127.0.0.1 and Basic Auth `depot`/`stub`). Give it no port: other Workers' stubs hold fixed ones, so it binds a free port and prints it on its first line (`Stub Depot on http://localhost:<port> …`), which lands in the background task's output file: read that once. Start it with `run_in_background` and stop it with TaskStop (auto mode refuses `pkill`).
3. Point Debug builds at it: `xcrun simctl spawn <udid> defaults write de.grekko.depot-ios baseURL http://localhost:<port>`. The Positionen-Widget can't read those defaults: build with `DEPOT_BASE_URL=http://localhost:<port>` (never 127.0.0.1, the fake Access).
4. Pushes: `xcrun simctl push <udid> de.grekko.depot-ios docs/spec/payloads/<name>.apns`.
5. Taps: `MCP_DEVICE=<udid> python3 bin/mcp.py <tool> '<json>'` (mobile-mcp, sandbox off). Taps on notifications (banner, Lock Screen, Notification Centre) don't reach the app this way; check those on the iPhone.
6. Logs: `xcrun simctl spawn <udid> log show --info --predicate 'subsystem == "de.grekko.depot-ios"'`.
