class_name AgentLogger
extends Logger
## Keeps the editor's recent output (prints, warnings, errors) for the agent bridge: the `log`
## command reads it, and `exec` reports what its script printed and any errors it hit. Godot may
## log from any thread, so everything goes through a mutex.

const KEEP := 600

var _mutex := Mutex.new()
var _lines: Array = []          ## {n, t, kind: "out" | "warn" | "err", text}
var _seq := 0


func _log_message(message: String, error: bool) -> void:
	_add("err" if error else "out", message.strip_edges(false, true))


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	var kind := "warn" if error_type == ERROR_TYPE_WARNING else "err"
	var what := rationale if rationale != "" else code
	_add(kind, "%s  (%s:%d %s)" % [what, file.get_file(), line, function])


func _add(kind: String, text: String) -> void:
	if text == "":
		return
	_mutex.lock()
	_seq += 1
	_lines.append({n = _seq, t = Time.get_ticks_msec(), kind = kind, text = text})
	if _lines.size() > KEEP:
		_lines = _lines.slice(_lines.size() - KEEP)
	_mutex.unlock()


## Sequence number of the newest line (mark before an action, read the lines after it).
func mark() -> int:
	_mutex.lock()
	var n := _seq
	_mutex.unlock()
	return n


## Lines newer than `since`, optionally only warnings and errors.
func since(n: int, problems_only := false) -> Array:
	_mutex.lock()
	var out := []
	for l: Dictionary in _lines:
		if int(l.n) > n and (not problems_only or l.kind != "out"):
			out.append(l.duplicate())
	_mutex.unlock()
	return out


func errors_since(n: int) -> Array:
	return since(n, true).filter(func(l: Dictionary) -> bool: return l.kind == "err")
