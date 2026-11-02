class_name LiveReload
extends Node
## Watches the item / room / dresser / check / agent-command scripts and maps/*.json. When an agent
## (or an external editor) writes them, the editor picks the change up by itself: registries are
## rescanned, the preview and the assets panel rebuild, and map files reload while nothing is
## unsaved. Saves made in the editor update the baseline so they do not trigger a reload.

## Folders whose scripts can be re-read while the editor runs (registries re-instantiate them).
const HOT_DIRS := ["res://scripts/map/items", "res://scripts/map/rooms", "res://scripts/map/dressers",
	"res://scripts/map/checks", "res://scripts/editor/agent/commands"]
## Everything else worth watching: changing these needs a restart (Godot cannot swap running scripts,
## import new assets or reload the editor's own scene while it runs).
const WATCH_DIRS := ["res://scripts", "res://shaders", "res://scenes", "res://assets/models"]
const MAP_DIR := "res://maps"
const EXTS := [".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres", ".glb", ".json"]
const PERIOD := 1.5

var ed: Node
var enabled := true
var _mtimes := {}           ## path -> modified time
var _t := 0.0
var _warned := false
var _warned_restart := false


func _ready() -> void:
	_mtimes = _scan()
	if ed.doc:
		ed.doc.saved.connect(func(_i: int) -> void: _mtimes = _scan())


func _process(delta: float) -> void:
	if not enabled:
		return
	_t += delta
	if _t < PERIOD:
		return
	_t = 0.0
	check()


## Compares the files with the last look; call it directly from tests. `force` ignores an edit in
## progress.
func check(force := false) -> void:
	if ed == null or ed.doc == null:
		return
	if not force and (ed.doc.is_editing() or ed.rig.is_dragging()):
		return
	var now := _scan()
	var scripts := false
	var maps := false
	var restart := false
	for path: String in now:
		if int(_mtimes.get(path, -1)) == int(now[path]):
			continue
		if path.begins_with(MAP_DIR) and path.ends_with(".json"):
			maps = true
		elif hot(path):
			scripts = true
		else:
			restart = true
	for path2: String in _mtimes:
		if now.has(path2):
			continue
		if path2.begins_with(MAP_DIR) and path2.ends_with(".json"):
			maps = true
		elif hot(path2):
			scripts = true
		else:
			restart = true
	_mtimes = now
	if scripts:
		_reload_scripts()
	if maps:
		_reload_maps()
	if restart:
		_warned_restart = true
		ed.toast("检测到构建 / 编辑器 / 着色器 / 场景 / 模型的外部改动：重启编辑器后生效")


func _scan() -> Dictionary:
	var out := {}
	for dir: String in WATCH_DIRS:
		_walk(dir, out)
	_walk(MAP_DIR, out)
	return out


func _walk(dir: String, out: Dictionary) -> void:
	for f in DirAccess.get_files_at(dir):
		var ext := f.get_extension()
		if ext in ["gd", "gdshader", "gdshaderinc", "tscn", "tres", "glb", "json"]:
			out[dir.path_join(f)] = FileAccess.get_modified_time(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(d), out)


## true when path is one of the scripts that can be re-read live.
static func hot(path: String) -> bool:
	if path.begins_with(MAP_DIR):
		return false
	for dir: String in HOT_DIRS:
		if path.begins_with(dir):
			return true
	return false


func _reload_scripts() -> void:
	ItemTypes.reset()
	RoomTypes.reset()
	DresserTypes.reset()
	MapValidator.reset()
	if ed.agent:
		(ed.agent as AgentBridge).load_commands()
	ed.preview.rebuild_all()
	ed.assets.build()
	ed.redraw()
	ed.toast("脚本已重新载入（%d 种物件）" % ItemTypes.ids().size())


func _reload_maps() -> void:
	var doc: MapDoc = ed.doc
	if not doc.dirty.is_empty():
		if not _warned:
			ed.toast("地图文件被外部修改；你有未保存的改动，未自动载入")
			_warned = true
		return
	_warned = false
	var id: String = doc.ids[doc.zi] if doc.zi < doc.ids.size() else ""
	var layer: int = ed.preview.cur_layer
	doc.load_all()
	var i := doc.ids.find(id)
	if i >= 0:
		doc.zi = i
	ed._open_zone()
	ed.set_layer(layer)
	ed.toast("地图文件已重新载入")
