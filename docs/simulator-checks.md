# Checking on the simulator

How to run and check the App on a simulator. Logic in `Packages/DepotKit` is checked with `swift test` instead.

1. Simulator: only through `bin/simulator` (sandbox off; usage, exits and rules in its docstring): `udid=$(bin/simulator create "iPhone 17")`, `bin/simulator boot $udid`, `xcrun simctl bootstatus $udid` (boot returns before the simulator is ready), `bin/simulator down` before `cc done`.
2. `bin/stub-server` (plays depot.grekko.de with Turbo, Cloudflare Access on 127.0.0.1 and Basic Auth `depot`/`stub`). Give it no port: other Workers' stubs hold fixed ones, so it binds a free port and prints it on its first line (`Stub Depot on http://localhost:<port> …`), which lands in the background task's output file: read that once. Start it with `run_in_background` and stop it with TaskStop (auto mode refuses `pkill`).
3. Point Debug builds at it: `xcrun simctl spawn <udid> defaults write de.grekko.depot-ios baseURL http://localhost:<port>`. The Positionen-Widget can't read those defaults: build with `DEPOT_BASE_URL=http://localhost:<port>` (never 127.0.0.1, the fake Access).
4. Pushes: `xcrun simctl push <udid> de.grekko.depot-ios docs/spec/payloads/<name>.apns`.
5. Taps: `MCP_DEVICE=<udid> python3 bin/mcp.py <tool> '<json>'` (mobile-mcp, sandbox off). On a fresh simulator, start with a call that doesn't tap (`mobile_list_elements_on_screen`): it starts mobile-mcp's agent, and until then `bin/simulator port <udid>` always exits 1. After that, run `bin/simulator port <udid>` before each tap and tap nothing unless it exits 0 (another simulator may share the agent's port). Taps on notifications (banner, Lock Screen, Notification Centre) don't reach the app this way; check those on the iPhone.
6. Logs: `xcrun simctl spawn <udid> log show --info --predicate 'subsystem == "de.grekko.depot-ios"'`.
7. Positionen-Widget: long-press the Home Screen › Edit › Add Widget › Depot adds the first one; the gallery can come up empty after that (a reboot doesn't help). Switch families on the placed widget instead: long-press it, then the "Small widget" / "Medium-sized widget" buttons in its menu. Light and dark Home Screen: `xcrun simctl ui <udid> appearance dark|light`.
8. Start `bin/stub-server` in the background without `dangerouslyDisableSandbox`: auto mode refuses that flag with `run_in_background`.
