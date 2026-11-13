#!/usr/bin/env python3
"""Call mobile-mcp tools from the shell, in order, in one server process.

    python3 mcp.py TOOL '{"arg": 1}' [TOOL '{"arg": 2}' ...]
    python3 mcp.py --self-test

Prints each tool's text result; exits 1 if a tool returned an error. `device` defaults to $MCP_DEVICE (a simulator
or iPhone UDID). $MCP_SERVER overrides the server command (default: npx -y @mobilenext/mobile-mcp@1.0.17).
Bump it only when every session on this Mac moves to the same version, or give the odd one its own
`MOBILECLI_HOME` (G-SIM-8).
If the server dies (usually the Bash sandbox: npx needs the network, the device needs its sockets), prints its exit
code and the end of its stderr, exits 1. Needs the Bash sandbox off. Commit it to the App repo's bin/: the
scratchpad is wiped on reboot.
Tools: mobile_list_elements_on_screen, mobile_click_on_screen_at_coordinates, mobile_type_keys,
mobile_swipe_on_screen, mobile_launch_app, mobile_take_screenshot. On a simulator, screenshots are more reliable
with `xcrun simctl io <udid> screenshot f.png`.
"""
import json, os, shlex, subprocess, sys, tempfile

FAKE_SERVER = r'''
import json, sys
print("noise: not JSON", flush=True)
for line in sys.stdin:
    msg = json.loads(line)
    if "id" not in msg:
        continue
    if msg["method"] == "initialize":
        reply = {"result": {}}
    else:
        name, args = msg["params"]["name"], msg["params"]["arguments"]
        if name == "die":
            sys.stderr.write("boom\n")
            sys.exit(3)
        if name == "bad":
            reply = {"error": {"code": -1, "message": "nope"}}
        else:
            reply = {"result": {"content": [{"type": "text", "text": json.dumps(args, sort_keys=True)}]}}
    print(json.dumps({"jsonrpc": "2.0", "id": msg["id"], **reply}), flush=True)
'''


def self_test():
    with tempfile.TemporaryDirectory() as tmp:
        fake = os.path.join(tmp, "fake.py")
        with open(fake, "w") as f:
            f.write(FAKE_SERVER)

        def run(server, *args):
            env = {**os.environ, "MCP_SERVER": server, "MCP_DEVICE": "SIM"}
            return subprocess.run([sys.executable, __file__, *args], env=env, capture_output=True, text=True, timeout=30)

        fake_cmd = f"{shlex.quote(sys.executable)} {shlex.quote(fake)}"
        r = run(fake_cmd, "ok", '{"x": 1}')
        assert r.returncode == 0 and r.stdout == '[ok] {"device": "SIM", "x": 1}\n', r
        r = run(fake_cmd, "ok", "{}", "bad", "{}")
        assert r.returncode == 1 and "[ok] " in r.stdout and "[bad] ERROR" in r.stdout, r
        r = run(fake_cmd, "ok", "{}", "die", "{}")
        assert r.returncode == 1 and "server exited (code 3) before answering die" in r.stderr, r
        assert "boom" in r.stderr and "Traceback" not in r.stderr + r.stdout, r
        r = run("false", "ok", "{}")
        assert r.returncode == 1 and "server exited (code 1) before answering initialize" in r.stderr, r
        assert "Traceback" not in r.stderr and "Exception" not in r.stderr, r
    print("self-test OK")


def main():
    device = os.environ.get("MCP_DEVICE", "")
    calls = list(zip(sys.argv[1::2], sys.argv[2::2]))
    if not calls or not device:
        sys.exit(__doc__)
    server = shlex.split(os.environ.get("MCP_SERVER", "npx -y @mobilenext/mobile-mcp@1.0.17"))
    log = tempfile.TemporaryFile("w+")
    proc = subprocess.Popen(server, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=log, text=True)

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

    call(0, "initialize", {"protocolVersion": "2025-06-18", "capabilities": {},
                           "clientInfo": {"name": "mcp.py", "version": "0"}}, "initialize")
    try:
        proc.stdin.write(json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}) + "\n")
    except BrokenPipeError:
        died("notifications/initialized")

    failed = False
    for n, (tool, args) in enumerate(calls, 1):
        msg = call(n, "tools/call", {"name": tool, "arguments": {"device": device, **json.loads(args)}}, tool)
        if "error" in msg:
            print(f"[{tool}] ERROR {msg['error']}")
            failed = True
            continue
        failed |= bool(msg["result"].get("isError"))
        for part in msg["result"].get("content", []):
            print(f"[{tool}] " + (part.get("text") or f"<{part.get('type')}>"))

    proc.terminate()
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    self_test() if sys.argv[1:] == ["--self-test"] else main()
