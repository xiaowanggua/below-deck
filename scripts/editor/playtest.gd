class_name Playtest
extends RefCounted
## Runs the game in its own window from the map as it is in the editor (unsaved edits included):
## every zone is written to a scratch folder and the game starts in the open zone, at its spawn
## point or at a chosen spot. The game's output is collected (reader threads on its pipes) so the
## agent bridge's `log source=playtest` can show what it printed and any errors.

const SCRATCH := "user://editor_play/maps"
const KEEP := 800

static var _lines: Array = []          ## {n, kind: "out" | "err", text}
static var _seq := 0
static var _mutex := Mutex.new()
static var _threads: Array = []
static var _pid := -1


static func run(doc: MapDoc, at := Vector4.INF) -> int:
	DirAccess.make_dir_recursive_absolute(SCRATCH + "/zones")
	doc.export_to(SCRATCH)
	var args := PackedStringArray(["--path", ProjectSettings.globalize_path("res://"), "--",
		"--maps=" + ProjectSettings.globalize_path(SCRATCH), "--zone=" + doc.ids[doc.zi]])
	if at != Vector4.INF:
		args.append("--at=%.2f,%.2f,%.2f,%.1f" % [at.x, at.y, at.z, at.w])
	var p := OS.execute_with_pipe(OS.get_executable_path(), args)   # blocking pipes: read on threads
	if p.is_empty():
		return OS.create_process(OS.get_executable_path(), args)
	_join_finished()
	_mutex.lock()
	_lines.clear()
	_mutex.unlock()
	_pid = int(p.pid)
	for pipe: Array in [[p.stdio, "out"], [p.stderr, "err"]]:
		var t := Thread.new()
		t.start(_read.bind(pipe[0], pipe[1]))
		_threads.append(t)
	_add("out", "playtest started, pid %d" % _pid)
	return _pid


static func _read(f: FileAccess, kind: String) -> void:
	while f.is_open() and f.get_error() == OK:
		var line := f.get_line()
		if f.get_error() != OK and line == "":
			break
		_add(kind if not (line.begins_with("ERROR") or line.begins_with("SCRIPT ERROR")) else "err", line)


static func _add(kind: String, text: String) -> void:
	_mutex.lock()
	_seq += 1
	_lines.append({n = _seq, kind = kind, text = text})
	if _lines.size() > KEEP:
		_lines = _lines.slice(_lines.size() - KEEP)
	_mutex.unlock()


static func _join_finished() -> void:
	for t: Thread in _threads.duplicate():
		if not t.is_alive():
			t.wait_to_finish()
			_threads.erase(t)


## The editor is closing: a game it started goes with it (its pipes close and the readers end).
static func shutdown() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	for t: Thread in _threads:
		t.wait_to_finish()
	_threads.clear()


## Lines of the last playtest newer than `since`.
static func output(since := 0) -> Array:
	_mutex.lock()
	var out := _lines.filter(func(l: Dictionary) -> bool: return int(l.n) > since).map(func(l: Dictionary) -> Dictionary: return l.duplicate())
	_mutex.unlock()
	if _pid > 0 and not OS.is_process_running(_pid):
		out.append({n = _seq + 1, kind = "out", text = "(playtest pid %d has exited)" % _pid})
	return out
