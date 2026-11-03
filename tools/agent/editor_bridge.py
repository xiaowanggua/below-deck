#!/usr/bin/env python3
"""Talk to the running Below Deck map editor through its agent bridge.

The editor (scenes/map_editor.tscn) serves its commands on 127.0.0.1; the port and token are in
.godot/agent_bridge.json. Standard library only.

  python3 tools/agent/editor_bridge.py launch                 start the editor (if not running)
  python3 tools/agent/editor_bridge.py commands               list commands
  python3 tools/agent/editor_bridge.py call status            run one command, print JSON
  python3 tools/agent/editor_bridge.py call find '{"type": "barrel"}'
  python3 tools/agent/editor_bridge.py exec script.gd         run a GDScript file (body of run(api, ed))
  python3 tools/agent/editor_bridge.py shot out.png '{"focus": "item:i12"}'
  python3 tools/agent/editor_bridge.py mcp                    MCP server on stdio (see .mcp.json)
"""
import base64
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
INFO = ROOT / ".godot" / "agent_bridge.json"
CACHE = ROOT / ".godot" / "agent_commands.json"
GODOT_CANDIDATES = [
    os.environ.get("GODOT", ""),
    os.environ.get("GODOT_BIN", ""),
    str(Path.home() / "Library/Application Support/Steam/steamapps/common/Godot Engine/Godot.app/Contents/MacOS/Godot"),
    "/Applications/Godot.app/Contents/MacOS/Godot",
    shutil.which("godot") or "",
    shutil.which("godot4") or "",
]


class NotRunning(Exception):
    pass


def _info():
    try:
        info = json.loads(INFO.read_text())
    except (OSError, ValueError):
        raise NotRunning("the map editor is not running (no .godot/agent_bridge.json) — use launch")
    try:
        os.kill(int(info["pid"]), 0)
    except (OSError, KeyError, ValueError):
        raise NotRunning("the map editor is not running (stale bridge file) — use launch")
    return info


def _request(method, path, body=None, timeout=120):
    info = _info()
    data = None if body is None else json.dumps(body).encode("utf-8")
    req = urllib.request.Request(f"http://127.0.0.1:{info['port']}{path}", data=data, method=method)
    req.add_header("Authorization", "Bearer " + info["token"])
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        return json.loads(e.read().decode("utf-8") or "{}")
    except (urllib.error.URLError, ConnectionError, TimeoutError, OSError) as e:
        raise NotRunning(f"cannot reach the map editor bridge (busy or closed): {e}")


def call(command, params=None, timeout=120):
    return _request("POST", "/call", {"command": command, "params": params or {}}, timeout)


def commands():
    try:
        cmds = _request("GET", "/commands", timeout=10)
        return cmds if isinstance(cmds, list) else []
    except NotRunning:
        try:
            return json.loads(CACHE.read_text())
        except (OSError, ValueError):
            return []


def running():
    try:
        _info()
        return True
    except NotRunning:
        return False


def launch(wait=60, extra=()):
    if running():
        return {"ok": True, "already_running": True, "pid": _info()["pid"]}
    godot = next((g for g in GODOT_CANDIDATES if g and Path(g).exists()), None)
    if not godot:
        return {"ok": False, "error": "Godot not found; set GODOT=/path/to/godot"}
    log = open(ROOT / ".godot" / "agent_editor.log", "w")
    proc = subprocess.Popen([godot, "--path", str(ROOT), "res://scenes/map_editor.tscn", "--", *extra],
                            stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
    t0 = time.time()
    while time.time() - t0 < wait:
        if proc.poll() is not None:
            return {"ok": False, "error": "the editor exited early, see .godot/agent_editor.log"}
        if running():
            try:
                if _request("GET", "/health", timeout=10).get("ok"):
                    return {"ok": True, "pid": proc.pid, "seconds": round(time.time() - t0, 1)}
            except NotRunning:
                pass
        time.sleep(0.5)
    return {"ok": False, "error": "timed out waiting for the bridge (see .godot/agent_editor.log)"}


# ------------------------------------------------------------------ MCP (stdio, JSON-RPC 2.0)

INSTRUCTIONS = """Tools for the Below Deck map editor running on this machine (Godot 4, Chinese UI).
Start with editor_status (or editor_launch if it is not running). Edits are live in the open editor and
each command is one undo step; nothing is written to maps/ until editor_save. When the user says
"here", "this corner", "this room" or "around this", call editor_context first: it returns the camera
pose, the point under the middle of the view (focus), the selection and a screenshot. Then place
things there with editor_add_item (focus.pos) or editor_scatter (type, around="view"). Editor changes
from commands are immediate, and the editor also picks up item / room / dresser / check / command
scripts and maps/*.json written on disk by itself within about 1.5 s. If a change touches the builders
(scripts/build), the editor's own UI / tools, shaders, scenes, new models or project settings, RESTART
is required: tell the user first, wait for approval and for them to save, then quit and launch.
Use editor_exec to run GDScript inside the editor (body of func run(api, ed)), editor_validate to run
the map checks, editor_reload after writing item / room scripts under scripts/map/. The project guide AGENTS.md
(game overview, map format, editor commands, restart rules) is the reference."""


def _tool_list():
    tools = [{
        "name": "editor_launch",
        "description": "启动地图编辑器（已经在运行就什么都不做），等它的 agent 接口就绪。",
        "inputSchema": {"type": "object", "properties": {}},
    }]
    for c in commands():
        tools.append({
            "name": "editor_" + c["name"],
            "description": c.get("description", ""),
            "inputSchema": {"type": "object", "properties": c.get("params") or {}, "required": c.get("required") or []},
        })
    return tools


def _tool_call(name, args):
    if name == "editor_launch":
        res = launch()
        return [{"type": "text", "text": json.dumps(res, ensure_ascii=False)}], not res.get("ok")
    if not name.startswith("editor_"):
        return [{"type": "text", "text": f"unknown tool {name}"}], True
    cmd = name[len("editor_"):]
    if cmd == "screenshot":
        args = {"inline": True, "max_width": 1280, **args}
    try:
        res = call(cmd, args, timeout=300)
    except NotRunning as e:
        return [{"type": "text", "text": str(e)}], True
    content = []
    result = res.get("result")
    if isinstance(result, dict) and "png_base64" in result:
        content.append({"type": "image", "data": result.pop("png_base64"), "mimeType": "image/png"})
    elif isinstance(result, dict) and isinstance(result.get("shot"), dict) and "png_base64" in result["shot"]:
        content.append({"type": "image", "data": result["shot"].pop("png_base64"), "mimeType": "image/png"})
    content.insert(0, {"type": "text", "text": json.dumps(res, ensure_ascii=False, indent=1)})
    return content, not res.get("ok", False)


def mcp():
    def send(msg):
        sys.stdout.write(json.dumps(msg, ensure_ascii=False) + "\n")
        sys.stdout.flush()

    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except ValueError:
            continue
        mid = msg.get("id")
        method = msg.get("method", "")
        params = msg.get("params") or {}
        try:
            if method == "initialize":
                result = {
                    "protocolVersion": params.get("protocolVersion", "2025-06-18"),
                    "capabilities": {"tools": {"listChanged": True}},
                    "serverInfo": {"name": "below-deck-editor", "version": "1.0"},
                    "instructions": INSTRUCTIONS,
                }
            elif method == "ping":
                result = {}
            elif method == "tools/list":
                result = {"tools": _tool_list()}
            elif method == "tools/call":
                content, is_error = _tool_call(params.get("name", ""), params.get("arguments") or {})
                result = {"content": content, "isError": is_error}
                if params.get("name") == "editor_launch" and not is_error:
                    send({"jsonrpc": "2.0", "method": "notifications/tools/list_changed"})
            elif mid is None:
                continue                      # a notification
            else:
                send({"jsonrpc": "2.0", "id": mid, "error": {"code": -32601, "message": f"unknown method {method}"}})
                continue
        except Exception as e:                # keep the server alive whatever happens
            if mid is not None:
                send({"jsonrpc": "2.0", "id": mid, "error": {"code": -32000, "message": str(e)}})
            continue
        if mid is not None:
            send({"jsonrpc": "2.0", "id": mid, "result": result})


# ------------------------------------------------------------------ command line

def main(argv):
    if len(argv) < 2 or argv[1] in ("-h", "--help", "help"):
        print(__doc__)
        return 0
    cmd = argv[1]
    try:
        if cmd == "mcp":
            mcp()
            return 0
        if cmd == "launch":
            res = launch(extra=argv[2:])
        elif cmd == "commands":
            res = commands()
        elif cmd == "call":
            res = call(argv[2], json.loads(argv[3]) if len(argv) > 3 else {})
        elif cmd == "exec":
            code = Path(argv[2]).read_text() if Path(argv[2]).exists() else argv[2]
            res = call("exec", {"code": code, **(json.loads(argv[3]) if len(argv) > 3 else {})})
        elif cmd == "shot":
            out = argv[2] if len(argv) > 2 else "editor_shot.png"
            p = json.loads(argv[3]) if len(argv) > 3 else {}
            res = call("screenshot", {**p, "path": str(Path(out).resolve())})
        else:
            print(f"unknown command {cmd}\n" + __doc__)
            return 2
    except NotRunning as e:
        print(json.dumps({"ok": False, "error": str(e)}, ensure_ascii=False))
        return 1
    print(json.dumps(res, ensure_ascii=False, indent=1))
    return 0 if (not isinstance(res, dict) or res.get("ok", True)) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
