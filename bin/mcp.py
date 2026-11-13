#!/usr/bin/env python3
MOBILE_MCP = "@mobilenext/mobile-mcp@1.0.17"
__doc__ = """Call mobile-mcp tools from the shell, in order, in one server process.

    MCP_DEVICE=<udid> python3 mcp.py TOOL '{"arg": 1}' [TOOL '{"arg": 2}' ...]
    python3 mcp.py --self-test

Prints each tool's text result. `device` defaults to $MCP_DEVICE (a simulator or iPhone UDID). $MCP_SERVER overrides
the server command (default: npx -y MOBILE_MCP). Bump the version only when every session on this Mac moves to it,
or give the odd one its own `MOBILECLI_HOME` (G-SIM-8).
Port guard: on a simulator, it checks `simulator port <udid>` (the script next to this one, the App's bin/;
$SIMULATOR_BIN overrides it) before every tool, and stops on a shared port. When no agent runs yet, it sends mobile_list_elements_on_screen as a warm-up (retried once on a failure, which
is usually a timeout: G-SIM-1), runs no tool and exits 4: the warm-up leaves the App behind the Home Screen, so
relaunch it (`xcrun simctl launch <udid> <bundle id>`) and run the same command again. A real iPhone skips the guard.
Exits: 0 ok; 1 a tool returned an error, the server died (usually the Bash sandbox: npx needs the network, the device
its sockets), a bad argument, or the guard stopped (its message says what to do); 4 the agent just started (above).
Needs the Bash sandbox off. Commit it to the App repo's bin/: the scratchpad is wiped on reboot.
Tools: mobile_list_elements_on_screen, mobile_click_on_screen_at_coordinates, mobile_type_keys,
mobile_swipe_on_screen, mobile_launch_app, mobile_take_screenshot. On a simulator, screenshots are more reliable
with `xcrun simctl io <udid> screenshot f.png`.
""".replace("MOBILE_MCP", MOBILE_MCP)
import json, os, shlex, subprocess, sys, tempfile

WARM_UP = "mobile_list_elements_on_screen"

FAKE_SERVER = r'''
import json, os, sys
open(os.environ["FAKE_DIR"] + "/started", "w").close()
print("noise: not JSON", flush=True)
warmups = 0
for line in sys.stdin:
    msg = json.loads(line)
    if "id" not in msg:
        continue
    if msg["method"] == "initialize":
        reply = {"result": {}}
    else:
        name, args = msg["params"]["name"], msg["params"]["arguments"]
        open(os.environ["FAKE_DIR"] + "/tools", "a").write(name + "\n")
        if name == "die":
            sys.stderr.write("boom\n")
            sys.exit(3)
        if name == "bad":
            reply = {"error": {"code": -1, "message": "nope"}}
        elif name == "iserr" or (name == "mobile_list_elements_on_screen" and warmups < int(os.environ.get("FAKE_WARMUP_FAILS", "0"))):
            warmups += 1
            reply = {"result": {"isError": True, "content": [{"type": "text", "text": "timed out waiting for WebDriverAgent"}]}}
        else:
            reply = {"result": {"content": [{"type": "text", "text": json.dumps(args, sort_keys=True)}]}}
    print(json.dumps({"jsonrpc": "2.0", "id": msg["id"], **reply}), flush=True)
'''

# answers `port` with the next code of $FAKE_PORT (comma separated; the last one repeats)
FAKE_SIMULATOR = r'''#!%s
import os, sys
d = os.environ["FAKE_DIR"]
n = len(open(d + "/ports").read().splitlines()) if os.path.exists(d + "/ports") else 0
open(d + "/ports", "a").write(" ".join(sys.argv[1:]) + "\n")
codes = os.environ["FAKE_PORT"].split(",")
code = int(codes[min(n, len(codes) - 1)])
print({0: "port 13005, not shared", 1: "Port 13005 is shared: tap nothing. Terminate your own agent", 3: "No simulator",
       4: "No devicekit agent runs"}[code], file=sys.stdout if code == 0 else sys.stderr)
sys.exit(code)
'''


def self_test():
    with tempfile.TemporaryDirectory() as tmp:
        fake = os.path.join(tmp, "fake.py")
        with open(fake, "w") as f:
            f.write(FAKE_SERVER)
        sim = os.path.join(tmp, "simulator")
        with open(sim, "w") as f:
            f.write(FAKE_SIMULATOR % sys.executable)
        os.chmod(sim, 0o755)
        fake_cmd = f"{shlex.quote(sys.executable)} {shlex.quote(fake)}"

        def read(name):
            path = os.path.join(tmp, name)
            return open(path).read().splitlines() if os.path.exists(path) else []

        def run(*args, server=fake_cmd, **env):
            for name in ("started", "tools", "ports"):
                if os.path.exists(os.path.join(tmp, name)):
                    os.remove(os.path.join(tmp, name))
            env = {**os.environ, "MCP_SERVER": server, "MCP_DEVICE": "SIM", "FAKE_DIR": tmp, "SIMULATOR_BIN": sim,
                   "FAKE_PORT": "0", **env}
            env = {k: v for k, v in env.items() if v is not None}
            r = subprocess.run([sys.executable, __file__, *args], env=env, capture_output=True, text=True, timeout=30)
            assert "Traceback" not in r.stderr + r.stdout, r
            return r

        click = "mobile_click_on_screen_at_coordinates"
        r = run("ok", '{"x": 1}')
        assert r.returncode == 0 and r.stdout == '[ok] {"device": "SIM", "x": 1}\n' and read("ports") == ["port SIM"], r
        r = run("ok", "{}", FAKE_PORT="4")  # a read-only first call starts the agent too
        assert r.returncode == 4 and read("tools") == [WARM_UP] and "[warm-up]" in r.stdout, r
        r = run("ok", "{}", "bad", "{}")
        assert r.returncode == 1 and "[ok] " in r.stdout and "[bad] ERROR" in r.stdout, r
        r = run("ok", "{}", "iserr", "{}")
        assert r.returncode == 1 and "[iserr] timed out" in r.stdout, r
        r = run("ok", "{}", "die", "{}")
        assert r.returncode == 1 and "server exited (code 3) before answering die" in r.stderr and "boom" in r.stderr, r
        r = run("ok", "{}", server="false")
        assert r.returncode == 1 and "server exited (code 1) before answering initialize" in r.stderr, r
        assert "Exception" not in r.stderr, r
        # arguments: all parsed before the server starts
        for bad in ('{"x": ', "[1]"):
            r = run("ok", "{}", click, bad)
            assert r.returncode == 1 and "argument 2" in r.stderr and read("started") == [], r
        r = run("ok", "{}", MCP_DEVICE=None)
        assert r.returncode == 1 and "Port guard" in r.stderr and read("started") == [], r
        r = run("ok", "{}", "dangling")
        assert r.returncode == 1 and "Port guard" in r.stderr and read("started") == [], r
        # port guard: checked before every tool
        r = run("ok", "{}", click, '{"x": 1}', "ok", "{}", click, "{}")
        assert r.returncode == 0 and read("tools") == ["ok", click, "ok", click], r
        assert read("ports") == ["port SIM"] * 4, read("ports")
        r = run("ok", "{}", "ok", "{}", FAKE_PORT="0,1")  # a tool mobile-mcp may add later is guarded too
        assert r.returncode == 1 and read("tools") == ["ok"] and "copy both blueprint scripts again" in r.stderr, r
        r = run(click, "{}", FAKE_PORT="1")
        assert r.returncode == 1 and "shared" in r.stderr and read("tools") == [], r
        r = run("ok", "{}", click, "{}", "ok", "{}", FAKE_PORT="0,1")
        assert r.returncode == 1 and "Terminate your own agent" in r.stderr and read("tools") == ["ok"], r
        r = run(click, "{}", FAKE_PORT="4")
        assert r.returncode == 4 and read("tools") == [WARM_UP] and "[warm-up]" in r.stdout, r
        assert "xcrun simctl launch SIM" in r.stderr, r
        r = run(click, "{}", FAKE_PORT="4", FAKE_WARMUP_FAILS="1")
        assert r.returncode == 4 and read("tools") == [WARM_UP, WARM_UP], r
        r = run(click, "{}", FAKE_PORT="4", FAKE_WARMUP_FAILS="2")
        assert r.returncode == 1 and read("tools") == [WARM_UP, WARM_UP] and "Rotate with the helper" in r.stderr, r
        r = run(click, "{}", click, "{}", FAKE_PORT="3")
        assert r.returncode == 0 and read("tools") == [click, click] and read("ports") == ["port SIM"], r
        plain = os.path.join(tmp, "simulator-644")  # a copy that lost its executable bit
        with open(plain, "w") as f:
            f.write(FAKE_SIMULATOR % sys.executable)
        r = run(click, "{}", SIMULATOR_BIN=plain)
        assert r.returncode == 0 and read("tools") == [click] and read("ports") == ["port SIM"], r
        r = run(click, "{}", SIMULATOR_BIN=os.path.join(tmp, "missing"))
        assert r.returncode == 1 and "missing" in r.stderr and read("tools") == [], r
    print("self-test OK")


def main():
    device = os.environ.get("MCP_DEVICE", "")
    argv = sys.argv[1:]
    if not argv or len(argv) % 2 or not device:
        sys.exit(__doc__)
    calls = []
    for n, (tool, raw) in enumerate(zip(argv[::2], argv[1::2]), 1):
        try:
            args = json.loads(raw)
        except ValueError as e:
            sys.exit(f"mcp.py: argument {n} ({tool}) is not JSON: {e}. Nothing was run.")
        if not isinstance(args, dict):
            sys.exit(f"mcp.py: argument {n} ({tool}) must be a JSON object, like '{{}}'. Nothing was run.")
        calls.append((tool, args))
    simulator = os.environ.get("SIMULATOR_BIN") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "simulator")
    guard = True  # until `port` says this is no simulator

    server = shlex.split(os.environ.get("MCP_SERVER", f"npx -y {MOBILE_MCP}"))
    log = tempfile.TemporaryFile("w+")
    proc = subprocess.Popen(server, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=log, text=True)

    def stop(code, *lines):
        try:
            proc.stdin.close()
        except OSError:  # BrokenPipeError from flushing what a dead server never read
            pass
        proc.terminate()
        sys.stdout.flush()  # the results so far come before the reason for stopping
        print(*lines, sep="\n", file=sys.stderr)
        sys.exit(code)

    def died(what):
        try:
            proc.stdin.close()
        except OSError:  # BrokenPipeError from flushing what the dead server never read
            pass
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
        log.seek(0)
        tail = log.read().splitlines()[-20:]
        print(f"mcp.py: server exited (code {proc.returncode}) before answering {what}", *tail, sep="\n",
              file=sys.stderr)
        sys.exit(1)

    def call(id, method, params, what):
        try:
            proc.stdin.write(json.dumps({"jsonrpc": "2.0", "id": id, "method": method, "params": params}) + "\n")
            proc.stdin.flush()
        except BrokenPipeError:
            died(what)
        for line in proc.stdout:
            try:
                msg = json.loads(line)
            except ValueError:
                continue
            if isinstance(msg, dict) and msg.get("id") == id:
                return msg
        died(what)

    ids = iter(range(1, 1 << 30))

    def tool_call(tool, args, label):
        """Prints the result under [label]; returns whether it failed."""
        msg = call(next(ids), "tools/call", {"name": tool, "arguments": {"device": device, **args}}, tool)
        if "error" in msg:
            print(f"[{label}] ERROR {msg['error']}")
            return True
        for part in msg["result"].get("content", []):
            print(f"[{label}] " + (part.get("text") or f"<{part.get('type')}>"))
        return bool(msg["result"].get("isError"))

    def check_port():
        """Returns False on a real device (no more checks needed); stops on anything but a clear port."""
        if not os.path.exists(simulator):
            stop(1, f"mcp.py: {simulator} is missing, so the port can't be checked: tapped nothing. Copy the "
                    f"blueprint's files/bin/simulator next to mcp.py (skill ios-app-pipeline, devices.md).")
        try:  # through the interpreter: a copy that lost its executable bit still runs
            p = subprocess.run([sys.executable, simulator, "port", device], capture_output=True, text=True, timeout=60)
        except subprocess.TimeoutExpired:
            stop(1, f"mcp.py: `{simulator} port {device}` took over 60 s: tapped nothing, ran no tool.")
        if p.returncode == 0:
            return True
        if p.returncode == 3:
            return False
        if p.returncode == 4:
            if tool_call(WARM_UP, {}, "warm-up") and tool_call(WARM_UP, {}, "warm-up"):
                stop(1, "mcp.py: the warm-up failed twice: tapped nothing. See devices.md, "
                        "\"Rotate with the helper installed\" (skill ios-app-pipeline).")
            stop(4, f"mcp.py: the agent is up now, and its start left the App behind the Home Screen (G-SIM-1): "
                    f"tapped nothing. Relaunch the App, then run this command again:",
                 f"  xcrun simctl launch {device} <bundle id>")
        stop(1, p.stderr.strip() or p.stdout.strip(), f"mcp.py: `{simulator} port {device}` exited {p.returncode}: "
                                                      f"tapped nothing, ran no further tool. If your bin/simulator predates "
                                                      f"exit 4, copy both blueprint scripts again (devices.md, Simulators).")

    call(0, "initialize", {"protocolVersion": "2025-06-18", "capabilities": {},
                           "clientInfo": {"name": "mcp.py", "version": "0"}}, "initialize")
    try:
        proc.stdin.write(json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}) + "\n")
    except BrokenPipeError:
        died("notifications/initialized")

    failed = False
    for tool, args in calls:
        # before every tool: whatever call starts the agent hides the App (G-SIM-1), and any tool may tap
        if guard:
            guard = check_port()
        failed |= tool_call(tool, args, tool)

    proc.terminate()
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    self_test() if sys.argv[1:] == ["--self-test"] else main()
