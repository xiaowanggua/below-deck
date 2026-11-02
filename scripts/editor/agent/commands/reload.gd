extends AgentCommand
## Re-reads item / room / dresser / check / command scripts from disk and rebuilds the view, so a
## script an agent just wrote shows up without restarting the editor.


func _init() -> void:
	id = "reload"
	description = "从磁盘重新读取物件、房间、一次性布置、检查和 agent 命令脚本，并重建视图（新建/修改了 scripts/map/** 后调用，不用重启编辑器）。基类（item_type.gd 等）改动需要重启。"


func run(api: AgentApi, _p: Dictionary) -> Variant:
	var mark := api.logger.mark()
	var n := 0
	for dir in [ItemTypes.DIR, RoomTypes.DIR, DresserTypes.DIR, MapValidator.DIR]:
		n += _reload_dir(dir)
	ItemTypes.reset()
	RoomTypes.reset()
	DresserTypes.reset()
	MapValidator.reset()
	api.bridge.call(&"load_commands")
	api.ed.preview.rebuild_all()
	api.ed.assets.build()
	api.ed.redraw()
	return {scripts = n, item_types = ItemTypes.ids().size(), room_types = RoomTypes.ids().size(),
		errors = api.logger.errors_since(mark).map(func(l: Dictionary) -> String: return l.text)}


func _reload_dir(dir: String) -> int:
	var n := 0
	for sub in DirAccess.get_directories_at(dir):
		n += _reload_dir(dir.path_join(sub))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			ResourceLoader.load(dir.path_join(f), "", ResourceLoader.CACHE_MODE_REPLACE)
			n += 1
	return n
