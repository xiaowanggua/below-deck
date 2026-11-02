class_name AgentBridge
extends Node
## Lets an agent work with the running map editor: a small HTTP server on 127.0.0.1 that lists and
## runs the commands in scripts/editor/agent/commands/ (one script each). The port and a random
## token are written to res://.godot/agent_bridge.json (git-ignored); every request except
## GET /health must carry "Authorization: Bearer <token>". tools/agent/editor_bridge.py is the
## client: a command line and an MCP server.
##
##   GET  /health              -> {ok, app, port}
##   GET  /commands            -> [{name, description, params, required}]
##   POST /call {command, params} -> {ok, result, log} | {ok: false, error, log}

const PORT0 := 47810
const COMMANDS_DIR := "res://scripts/editor/agent/commands"
const INFO := "res://.godot/agent_bridge.json"
const COMMANDS_CACHE := "res://.godot/agent_commands.json"

var api: AgentApi
var logger: AgentLogger
var commands := {}               ## id -> AgentCommand
var port := 0
var token := ""
var _server := TCPServer.new()
var _conns: Array = []           ## {peer, buf, busy, t}


func _ready() -> void:
	logger = AgentLogger.new()
	OS.add_logger(logger)
	api = AgentApi.new(get_parent() as MapEditor)
	api.logger = logger
	api.bridge = self
	load_commands()
	for i in 20:
		if _server.listen(PORT0 + i, "127.0.0.1") == OK:
			port = PORT0 + i
			break
	if port == 0:
		push_warning("agent bridge: no free port from %d" % PORT0)
		return
	var bytes := Crypto.new().generate_random_bytes(16)
	token = bytes.hex_encode()
	_write_json(INFO, {port = port, token = token, pid = OS.get_process_id(), project = ProjectSettings.globalize_path("res://"),
		started = Time.get_datetime_string_from_system()})
	_write_json(COMMANDS_CACHE, commands.values().map(func(c: AgentCommand) -> Dictionary: return c.schema()))
	print("agent bridge: http://127.0.0.1:%d  (%d commands)" % [port, commands.size()])


func _exit_tree() -> void:
	_server.stop()
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(INFO)) if FileAccess.file_exists(INFO) else null
	if info is Dictionary and int(info.get("pid", -1)) == OS.get_process_id():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(INFO))
	if logger:
		OS.remove_logger(logger)


## (Re)loads every command script; `reload` calls this after scripts change on disk.
func load_commands() -> void:
	commands.clear()
	var seen := {}
	for f in DirAccess.get_files_at(COMMANDS_DIR):
		var file := f.trim_suffix(".remap")
		if file.ends_with(".gdc"):
			file = file.trim_suffix(".gdc") + ".gd"
		if not file.ends_with(".gd") or seen.has(file):
			continue
		seen[file] = true
		var s: Script = ResourceLoader.load(COMMANDS_DIR.path_join(file), "", ResourceLoader.CACHE_MODE_REPLACE)
		var c: Object = s.new() if s else null
		if c is AgentCommand and (c as AgentCommand).id != "":
			commands[(c as AgentCommand).id] = c


func is_running() -> bool:
	return port != 0


## Runs a command (also used in-process by tests). Returns {ok, result | error, log}.
func call_command(name: String, p: Dictionary) -> Dictionary:
	var c: AgentCommand = commands.get(name)
	if c == null:
		return {ok = false, error = "unknown command '%s' — GET /commands lists them" % name}
	for k: String in c.required:
		if not p.has(k):
			return {ok = false, error = "missing parameter '%s'" % k}
	var mark := logger.mark()
	var result: Variant = await c.run(api, p)
	var errs := logger.errors_since(mark)
	var res := {ok = true, result = AgentApi.js(result)}
	if result is Dictionary and (result as Dictionary).has("error") and (result as Dictionary).size() == 1:
		res = {ok = false, error = result.error}
	if not errs.is_empty():
		res.log = errs.map(func(l: Dictionary) -> String: return l.text)
	return res


func _process(_delta: float) -> void:
	if port == 0:
		return
	while _server.is_connection_available():
		_conns.append({peer = _server.take_connection(), buf = PackedByteArray(), busy = false, t = Time.get_ticks_msec()})
	for c: Dictionary in _conns.duplicate():
		var peer: StreamPeerTCP = c.peer
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_conns.erase(c)
			continue
		if c.busy:
			continue
		var n := peer.get_available_bytes()
		if n > 0:
			var got: Array = peer.get_data(n)
			if got[0] == OK:
				var b: PackedByteArray = c.buf      # packed arrays are values: append, then store back
				b.append_array(got[1])
				c.buf = b
		var req := _parse(c.buf)
		if req.is_empty():
			if Time.get_ticks_msec() - int(c.t) > 30000:
				peer.disconnect_from_host()
				_conns.erase(c)
			continue
		c.busy = true
		_serve(c, req)


func _parse(buf: PackedByteArray) -> Dictionary:
	var text := buf.get_string_from_utf8()
	var he := text.find("\r\n\r\n")
	if he < 0:
		return {}
	var head := text.substr(0, he).split("\r\n")
	var first := head[0].split(" ")
	if first.size() < 2:
		return {method = "BAD", path = "", headers = {}, body = ""}
	var headers := {}
	for i in range(1, head.size()):
		var colon := head[i].find(":")
		if colon > 0:
			headers[head[i].substr(0, colon).strip_edges().to_lower()] = head[i].substr(colon + 1).strip_edges()
	var body_start := text.substr(0, he + 4).to_utf8_buffer().size()
	var need := int(headers.get("content-length", "0"))
	if buf.size() - body_start < need:
		return {}
	return {method = first[0], path = first[1], headers = headers, body = buf.slice(body_start, body_start + need).get_string_from_utf8()}


func _serve(c: Dictionary, req: Dictionary) -> void:
	var res: Dictionary = await _route(req)
	var body := JSON.stringify(res.body)
	var peer: StreamPeerTCP = c.peer
	var head := "HTTP/1.1 %d %s\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [
		res.code, "OK" if res.code == 200 else "Error", body.to_utf8_buffer().size()]
	peer.put_data(head.to_utf8_buffer())
	peer.put_data(body.to_utf8_buffer())
	peer.disconnect_from_host()
	_conns.erase(c)


func _route(req: Dictionary) -> Dictionary:
	if req.path == "/health" or req.path == "/":
		return {code = 200, body = {ok = true, app = "below-deck map editor", port = port}}
	if String(req.headers.get("authorization", "")) != "Bearer " + token:
		return {code = 401, body = {ok = false, error = "missing or wrong token (see .godot/agent_bridge.json)"}}
	if req.method == "GET" and req.path == "/commands":
		return {code = 200, body = commands.values().map(func(cm: AgentCommand) -> Dictionary: return cm.schema())}
	if req.method == "POST" and req.path == "/call":
		var data: Variant = JSON.parse_string(String(req.body))
		if not data is Dictionary or not (data as Dictionary).has("command"):
			return {code = 400, body = {ok = false, error = "body must be {command, params}"}}
		var p: Variant = data.get("params", {})
		var res: Dictionary = await call_command(String(data.command), p if p is Dictionary else {})
		return {code = 200, body = res}
	return {code = 404, body = {ok = false, error = "unknown path %s" % req.path}}


static func _write_json(path: String, v: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(v, "\t"))
