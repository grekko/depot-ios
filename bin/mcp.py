#!/usr/bin/env python3
"""Call mobile-mcp tools from the shell, in order, in one server process.

    python3 mcp.py TOOL '{"arg": 1}' [TOOL '{"arg": 2}' ...]

Prints each tool's text result. `device` defaults to $MCP_DEVICE (a simulator or iPhone UDID).
Needs the Bash sandbox off (npx, device sockets). Commit it to the App repo's bin/: the scratchpad is wiped on reboot.
Tools: mobile_list_elements_on_screen, mobile_click_on_screen_at_coordinates, mobile_type_keys,
mobile_swipe_on_screen, mobile_launch_app, mobile_take_screenshot. On a simulator, screenshots are more reliable
with `xcrun simctl io <udid> screenshot f.png`.
"""
import json, os, subprocess, sys

DEVICE = os.environ.get("MCP_DEVICE", "")
calls = list(zip(sys.argv[1::2], sys.argv[2::2]))
if not calls or not DEVICE:
    sys.exit(__doc__)

proc = subprocess.Popen(["npx", "-y", "@mobilenext/mobile-mcp@1.0.12"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                        stderr=subprocess.DEVNULL, text=True)


def send(msg):
    proc.stdin.write(json.dumps(msg) + "\n")
    proc.stdin.flush()


def wait(id):
    for line in proc.stdout:
        try:
            msg = json.loads(line)
        except ValueError:
            continue
        if msg.get("id") == id:
            return msg


send({"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {},
      "clientInfo": {"name": "mcp.py", "version": "0"}}})
wait(0)
send({"jsonrpc": "2.0", "method": "notifications/initialized"})

for n, (tool, args) in enumerate(calls, 1):
    arguments = {"device": DEVICE, **json.loads(args)}
    send({"jsonrpc": "2.0", "id": n, "method": "tools/call", "params": {"name": tool, "arguments": arguments}})
    msg = wait(n)
    if "error" in msg:
        print(f"[{tool}] ERROR {msg['error']}")
        continue
    for part in msg["result"].get("content", []):
        print(f"[{tool}] " + (part.get("text") or f"<{part.get('type')}>"))

proc.terminate()
