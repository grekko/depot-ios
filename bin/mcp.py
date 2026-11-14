#!/usr/bin/env python3
MOBILE_MCP = "@mobilenext/mobile-mcp@1.0.17"
MOBILECLI = "mobilecli@1.0.23"  # the version MOBILE_MCP bundles (devices.md, "mobile-mcp on a simulator")
__doc__ = """Call mobile-mcp tools from the shell, in order, in one server process.

    MCP_DEVICE=<udid> python3 mcp.py TOOL '{"arg": 1}' [TOOL '{"arg": 2}' ...]
    python3 mcp.py --self-test

Prints each tool's text result. `device` defaults to $MCP_DEVICE (a simulator or iPhone UDID). $MCP_SERVER overrides
the server command (default: npx -y MOBILE_MCP). Bump the version only when every session on this Mac moves to it,
or give the odd one its own `MOBILECLI_HOME` (G-SIM-8).
Port guard: on a simulator, it checks `simulator port <udid>` (the script next to this one, the App's bin/;
$SIMULATOR_BIN overrides it) before every tool, and stops on a shared port. When no agent runs yet, it sends
mobile_list_elements_on_screen as a warm-up (retried once on a failure, which is usually a timeout: G-SIM-1), runs no
tool and exits 4: the warm-up leaves the App behind the Home Screen, so relaunch it (`xcrun simctl launch <udid>
<bundle id>`) and run the same command again. A real iPhone skips the guard.
Timeouts: every answer from the server waits at most $MCP_TIMEOUT seconds (default 60; the warm-up's two tries share
one budget), so no outer `timeout` is needed. When the warm-up fails or times out, it runs `npx -y {mobilecli}
agent install --device <udid>` (capped at 60 s or $MCP_TIMEOUT, the lower) and prints its answer. Then the agent
is up: exit 4 as above; or it isn't: exit 1, follow devices.md, "Agent won't start". Each port check is capped at
$MCP_TIMEOUT too. When everything hangs, the first tool takes up to 5 x $MCP_TIMEOUT + 10 s and each further one
2 x $MCP_TIMEOUT: give the Bash call a timeout of 600000 ms (5.5 minutes with the default and one tool). SIGTERM
or SIGINT (a Bash timeout, Ctrl-C) stops the server and the install too.
Exits: 0 ok; 1 a tool returned an error or gave no answer in time, the server died (usually the Bash sandbox: npx
needs the network, the device its sockets), a bad argument, the agent won't start, or the guard stopped (its message
says what to do); 4 the agent just started (above); 130/143 stopped by SIGINT/SIGTERM.
Needs the Bash sandbox off. Commit it to the App repo's bin/: the scratchpad is wiped on reboot.
Tools: mobile_list_elements_on_screen, mobile_click_on_screen_at_coordinates, mobile_type_keys,
mobile_swipe_on_screen, mobile_launch_app, mobile_take_screenshot. On a simulator, screenshots are more reliable
with `xcrun simctl io <udid> screenshot f.png`.
""".replace("MOBILE_MCP", MOBILE_MCP).replace("{mobilecli}", MOBILECLI)
import json, os, queue, shlex, signal, subprocess, sys, tempfile, threading, time

WARM_UP = "mobile_list_elements_on_screen"
INSTALL_TIMEOUT = 60  # a first install took 25-45 s on an idle Mac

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
        if os.environ.get("FAKE_INIT_HANG"):
            open(os.environ["FAKE_DIR"] + "/pids", "a").write(f"{os.getpid()}\n")
            import time; time.sleep(600)
        reply = {"result": {}}
    else:
        name, args = msg["params"]["name"], msg["params"]["arguments"]
        open(os.environ["FAKE_DIR"] + "/tools", "a").write(name + "\n")
        if name == "hang" or (name == "mobile_list_elements_on_screen" and os.environ.get("FAKE_WARMUP_HANG")):
            open(os.environ["FAKE_DIR"] + "/pids", "a").write(f"{os.getpid()}\n")
            import time; time.sleep(600)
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

# `agent install`: prints $FAKE_INSTALL and exits $FAKE_INSTALL_CODE; "hang" waits until SIGTERM, then prints
# what mobilecli prints then
FAKE_MOBILECLI = r'''
import os, signal, sys, time
d = os.environ["FAKE_DIR"]
open(d + "/mobilecli", "a").write(" ".join(sys.argv[1:]) + "\n")
out = os.environ.get("FAKE_INSTALL", '{"status":"ok"}')
if out == "hang":
    open(d + "/pids", "a").write(f"{os.getpid()}\n")
    signal.signal(signal.SIGTERM, lambda *_: (print('{"status":"error","error":"context canceled"}', flush=True), sys.exit(1)))
    time.sleep(600)
print(out)
sys.exit(int(os.environ.get("FAKE_INSTALL_CODE", "0")))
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
        cli = os.path.join(tmp, "mobilecli.py")
        with open(cli, "w") as f:
            f.write(FAKE_MOBILECLI)
        fake_cmd = f"{shlex.quote(sys.executable)} {shlex.quote(fake)}"
        wrapped = f"sh -c {shlex.quote(fake_cmd + '; exit $?')}"  # like npx: the server is a grandchild

        def read(name):
            path = os.path.join(tmp, name)
            return open(path).read().splitlines() if os.path.exists(path) else []

        def run(*args, server=fake_cmd, **env):
            for name in ("started", "tools", "ports", "mobilecli", "pids"):
                if os.path.exists(os.path.join(tmp, name)):
                    os.remove(os.path.join(tmp, name))
            env = {**os.environ, "MCP_SERVER": server, "MCP_DEVICE": "SIM", "FAKE_DIR": tmp, "SIMULATOR_BIN": sim,
                   "FAKE_PORT": "0",
                   "MCP_MOBILECLI": f"{shlex.quote(sys.executable)} {shlex.quote(cli)}", **env}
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
        r = run(click, "{}", FAKE_PORT="4", FAKE_WARMUP_FAILS="2")  # the agent won't start: mobilecli says why
        assert r.returncode == 1 and read("tools") == [WARM_UP, WARM_UP] and "Agent won't start" in r.stderr, r
        assert read("mobilecli") == ["agent install --device SIM"] and '{"status":"ok"}' in r.stderr, r
        assert read("ports") == ["port SIM", "port SIM"], r  # still no agent after the install
        r = run(click, "{}", FAKE_PORT="4,0", FAKE_WARMUP_FAILS="2")  # the install brought it up
        assert r.returncode == 4 and "xcrun simctl launch SIM" in r.stderr and read("mobilecli"), r
        r = run(click, "{}", FAKE_PORT="4,1", FAKE_WARMUP_FAILS="2")  # up after the install, but on a shared port
        assert r.returncode == 1 and "Terminate your own agent" in r.stderr and "won't start" not in r.stderr, r
        r = run(click, "{}", MCP_TIMEOUT="soon")
        assert r.returncode == 1 and "MCP_TIMEOUT" in r.stderr and read("started") == [], r

        def alive(pid):
            try:
                os.kill(pid, 0)
                return True
            except ProcessLookupError:
                return False

        def timed(*args, cap, **env):
            start = time.monotonic()
            r = run(*args, **env)
            assert time.monotonic() - start < cap, (time.monotonic() - start, r)
            assert read("pids") and not any(alive(int(pid)) for pid in read("pids")), read("pids")  # no orphans
            return r

        # timeouts: a hang ends in time, and kills the server's whole process group
        r = timed("ok", "{}", "hang", "{}", "ok", "{}", MCP_TIMEOUT="1", cap=8, server=wrapped)
        assert r.returncode == 1 and "[hang] no answer within 1 s" in r.stdout and read("tools") == ["ok", "hang"], r
        r = timed(click, "{}", FAKE_PORT="4", FAKE_WARMUP_HANG="1", MCP_TIMEOUT="1", cap=8, server=wrapped)
        assert r.returncode == 1 and read("tools") == [WARM_UP] and read("mobilecli"), r  # no retry after a timeout
        assert "[warm-up] no answer within 1 s" in r.stdout and "Agent won't start" in r.stderr, r
        r = run(click, "{}", FAKE_PORT="4", FAKE_WARMUP_FAILS="2", FAKE_INSTALL='{"status":"error"}',
                FAKE_INSTALL_CODE="1")
        assert r.returncode == 1 and 'exited 1:\n  {"status":"error"}' in r.stderr, r
        r = timed(click, "{}", FAKE_PORT="4", FAKE_WARMUP_HANG="1", FAKE_INSTALL="hang", MCP_TIMEOUT="1",
                  cap=12)  # SIGTERM lets mobilecli print its error
        assert r.returncode == 1 and "no answer within 1 s, so mcp.py stopped it" in r.stderr, r
        assert '"error":"context canceled"' in r.stderr and "mcp.py stopped it" in r.stderr, r
        r = timed("ok", "{}", FAKE_INIT_HANG="1", MCP_TIMEOUT="1", cap=8, server=wrapped)
        assert r.returncode == 1 and "didn't answer initialize within 1 s" in r.stderr and read("tools") == [], r
        # a signal to mcp.py (a Bash timeout, Ctrl-C) stops the server's process group too
        for sig, code in ((signal.SIGTERM, 143), (signal.SIGINT, 130)):
            run(click, "{}")  # clears the files
            env = {**os.environ, "MCP_SERVER": wrapped, "MCP_DEVICE": "SIM", "FAKE_DIR": tmp, "SIMULATOR_BIN": sim,
                   "FAKE_PORT": "0"}
            p = subprocess.Popen([sys.executable, __file__, "hang", "{}"], env=env, stdout=subprocess.PIPE,
                                 stderr=subprocess.PIPE, text=True)
            deadline = time.monotonic() + 10
            while not read("pids") and time.monotonic() < deadline:
                time.sleep(0.05)
            p.send_signal(sig)
            out, err = p.communicate(timeout=10)
            assert p.returncode == code and "Traceback" not in err and read("pids"), (sig, p.returncode, err)
            assert not any(alive(int(pid)) for pid in read("pids")), (sig, read("pids"))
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
    try:
        limit = float(os.environ.get("MCP_TIMEOUT") or 60)
    except ValueError:
        sys.exit(f"mcp.py: $MCP_TIMEOUT must be a number of seconds, not {os.environ['MCP_TIMEOUT']!r}. Nothing was run.")

    server = shlex.split(os.environ.get("MCP_SERVER", f"npx -y {MOBILE_MCP}"))
    log = tempfile.TemporaryFile("w+")
    # own process group: npx leaves mobile-mcp (node) behind otherwise, its agent start still in flight
    # (mobilecli's shared daemon runs in a session of its own, so it survives)
    proc = subprocess.Popen(server, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=log, text=True,
                            start_new_session=True)
    lines = queue.Queue()  # the server's stdout, read on a thread so every wait can time out; None at EOF

    def pump():
        for l in proc.stdout:
            lines.put(l)
        lines.put(None)

    threading.Thread(target=pump, daemon=True).start()
    installing = []  # the mobilecli install, while it runs: a signal stops it too

    def on_signal(sig, _):
        for p in installing:
            kill(p, 2)
        stop(128 + sig, f"mcp.py: stopped by {signal.Signals(sig).name}: stopped the server too.")

    signal.signal(signal.SIGTERM, on_signal)
    signal.signal(signal.SIGINT, on_signal)

    def kill(p, grace):
        """SIGTERM to p's process group, SIGKILL after grace seconds."""
        try:
            os.killpg(p.pid, signal.SIGTERM)
        except (ProcessLookupError, PermissionError):  # the group is gone: p may still need reaping
            pass
        try:
            p.wait(timeout=grace)
        except subprocess.TimeoutExpired:
            try:
                os.killpg(p.pid, signal.SIGKILL)
            except (ProcessLookupError, PermissionError):
                p.kill()
            p.wait()

    def shutdown():
        try:
            proc.stdin.close()
        except OSError:  # BrokenPipeError from flushing what a dead server never read
            pass
        kill(proc, 2)

    def stop(code, *lines):
        shutdown()
        sys.stdout.flush()  # the results so far come before the reason for stopping
        print(*lines, sep="\n", file=sys.stderr)
        sys.exit(code)

    def died(what):
        try:
            proc.stdin.close()
        except OSError:
            pass
        try:
            proc.wait(timeout=5)  # sets the exit code this message names
        except subprocess.TimeoutExpired:
            pass
        kill(proc, 2)  # npx may have exited and left mobile-mcp behind
        log.seek(0)
        tail = log.read().splitlines()[-20:]
        print(f"mcp.py: server exited (code {proc.returncode}) before answering {what}", *tail, sep="\n",
              file=sys.stderr)
        sys.exit(1)

    def call(id, method, params, what, deadline):
        """Returns the answer, or None when none came before deadline (time.monotonic())."""
        try:
            proc.stdin.write(json.dumps({"jsonrpc": "2.0", "id": id, "method": method, "params": params}) + "\n")
            proc.stdin.flush()
        except BrokenPipeError:
            died(what)
        while True:
            try:
                line = lines.get(timeout=max(0, deadline - time.monotonic()))
            except queue.Empty:
                return None
            if line is None:
                died(what)
            try:
                msg = json.loads(line)
            except ValueError:
                continue
            if isinstance(msg, dict) and msg.get("id") == id:
                return msg

    ids = iter(range(1, 1 << 30))

    def tool_call(tool, args, label, deadline):
        """Prints the result under [label]; returns whether it failed, or None when it timed out."""
        msg = call(next(ids), "tools/call", {"name": tool, "arguments": {"device": device, **args}}, tool, deadline)
        if msg is None:
            print(f"[{label}] no answer within {limit:g} s")
            return None
        if "error" in msg:
            print(f"[{label}] ERROR {msg['error']}")
            return True
        for part in msg["result"].get("content", []):
            print(f"[{label}] " + (part.get("text") or f"<{part.get('type')}>"))
        return bool(msg["result"].get("isError"))

    def agent_wont_start():
        """Stops the server, asks mobilecli itself to install the agent, and stops with its answer."""
        shutdown()
        cli = shlex.split(os.environ.get("MCP_MOBILECLI", f"npx -y {MOBILECLI}")) + ["agent", "install", "--device", device]
        out = tempfile.TemporaryFile("w+")
        install_limit = min(INSTALL_TIMEOUT, limit)
        p = subprocess.Popen(cli, stdout=out, stderr=subprocess.STDOUT, text=True, start_new_session=True)
        installing.append(p)
        try:
            p.wait(timeout=install_limit)
            result = f"exited {p.returncode}"
        except subprocess.TimeoutExpired:  # SIGTERM first: mobilecli then prints its error
            kill(p, 5)
            result = (f"gave no answer within {install_limit:g} s, so mcp.py stopped it (a \"context canceled\" "
                      f"below is that stop, not the cause)")
        installing.remove(p)
        out.seek(0)
        answer = out.read().strip().splitlines()[-10:]
        sys.stdout.flush()
        print(f"mcp.py: the warm-up failed: tapped nothing. `{shlex.join(cli)}` {result}:",
              *(f"  {l}" for l in answer or ["(no output)"]), sep="\n", file=sys.stderr)
        if p.returncode == 0:
            q = port()
            if q.returncode == 0:
                agent_started()
            if q.returncode != 4:
                port_failed(q)
        stop(1, "mcp.py: the agent won't start. Next: devices.md, \"Agent won't start\" (skill ios-app-pipeline).")

    def agent_started():
        stop(4, f"mcp.py: the agent is up now, and its start left the App behind the Home Screen (G-SIM-1): "
                f"tapped nothing. Relaunch the App, then run this command again:",
             f"  xcrun simctl launch {device} <bundle id>")

    def port():
        try:  # through the interpreter: a copy that lost its executable bit still runs
            return subprocess.run([sys.executable, simulator, "port", device], capture_output=True, text=True,
                                  timeout=limit)
        except subprocess.TimeoutExpired:
            stop(1, f"mcp.py: `{simulator} port {device}` took over {limit:g} s: tapped nothing, ran no further tool.")

    def port_failed(p):
        stop(1, p.stderr.strip() or p.stdout.strip(), f"mcp.py: `{simulator} port {device}` exited {p.returncode}: "
                                                      f"tapped nothing, ran no further tool. If your bin/simulator predates "
                                                      f"exit 4, copy both blueprint scripts again (devices.md, Simulators).")

    def check_port():
        """Returns False on a real device (no more checks needed); stops on anything but a clear port."""
        if not os.path.exists(simulator):
            stop(1, f"mcp.py: {simulator} is missing, so the port can't be checked: tapped nothing. Copy the "
                    f"blueprint's files/bin/simulator next to mcp.py (skill ios-app-pipeline, devices.md).")
        p = port()
        if p.returncode == 0:
            return True
        if p.returncode == 3:
            return False
        if p.returncode == 4:
            deadline = time.monotonic() + limit  # both tries share it
            result = tool_call(WARM_UP, {}, "warm-up", deadline)
            if result is True:  # an error answer gets one retry; a timeout (None) does not
                result = tool_call(WARM_UP, {}, "warm-up", deadline)
            if result is not False:  # still failing, or no answer in time
                agent_wont_start()
            agent_started()
        port_failed(p)

    if call(0, "initialize", {"protocolVersion": "2025-06-18", "capabilities": {},
                              "clientInfo": {"name": "mcp.py", "version": "0"}}, "initialize",
            time.monotonic() + limit) is None:
        stop(1, f"mcp.py: the server didn't answer initialize within {limit:g} s: ran no tool.")
    try:
        proc.stdin.write(json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}) + "\n")
    except BrokenPipeError:
        died("notifications/initialized")

    failed = False
    for tool, args in calls:
        # before every tool: whatever call starts the agent hides the App (G-SIM-1), and any tool may tap
        if guard:
            guard = check_port()
        result = tool_call(tool, args, tool, time.monotonic() + limit)
        if result is None:
            stop(1, f"mcp.py: {tool} gave no answer within {limit:g} s: ran no further tool. Raise $MCP_TIMEOUT "
                    f"only for a tool that is slow by nature.")
        failed |= result

    shutdown()
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    self_test() if sys.argv[1:] == ["--self-test"] else main()
