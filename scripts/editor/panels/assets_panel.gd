class_name AssetsPanel
extends VBoxContainer
## Everything you can place: fittings (doors, windows, stairs, console, spawn, exit), crew, every
## item type grouped by category, and every model under assets/models. New item scripts appear
## here by themselves.

const CAT_ORDER := ["交互", "家具", "设施", "机械", "货物", "灯光", "贴花", "装饰", "特效", "管线"]

var ed: Node
var search: LineEdit
var list: VBoxContainer
var _buttons := {}           ## thumb key -> AssetButton


func _init(editor: Node) -> void:
	ed = editor
	add_theme_constant_override("separation", 0)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	search = LineEdit.new()
	search.placeholder_text = "搜索素材"
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t: String) -> void: build())
	pad.add_child(search)
	add_child(pad)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	sc.add_child(list)
	add_child(sc)


func build() -> void:
	for c in list.get_children():
		c.queue_free()
	_buttons.clear()
	var q := search.text.strip_edges().to_lower()
	var groups := []
	groups.append(["门窗与玩法", [
		[{kind = "door", style = "plain"}, "普通门", "door", "door"],
		[{kind = "door", style = "watertight"}, "水密门", "door:watertight", "door"],
		[{kind = "door", style = "watertight", needs_hands = true}, "水密门（需宿主）", "door:hands", "door"],
		[{kind = "door", style = "watertight", state = "open"}, "水密门（常开）", "door:open", "door"],
		[{kind = "door", style = "frame"}, "门框", "door:frame", "door"],
		[{kind = "door", style = "planks", w = 1.4}, "木板墙（宿主可打破）", "door:planks", "door"],
		[{kind = "door", style = "watertight", state = "locked", lamp = "dying"}, "水密门（锁着）", "door:locked", "door"],
		[{kind = "window", window_kind = "rect"}, "方窗", "window", "window"],
		[{kind = "window", window_kind = "porthole"}, "舷窗", "window:porthole", "window"],
		[{kind = "stairs"}, "楼梯", "stairs", "stairs"],
		[{kind = "console"}, "控制台", "console", "console"],
		[{kind = "entry"}, "区域入口门", "entry", "door"],
		[{kind = "spawn"}, "出生点", "spawn", "spawn"],
		[{kind = "exit"}, "关卡终点（切换区域）", "exit", "exit"]]])
	var crew := []
	var crew_models := EdObj.crew_models()
	for m: String in crew_models:
		crew.append([{kind = "crew", model = m, anim = "Idle_Loop"}, crew_models[m], "crew:" + m, "person"])
	groups.append(["船员", crew])
	var by_cat := {}
	for id in ItemTypes.ids():
		var t := ItemTypes.get_type(id)
		if id == "model":
			continue
		if not by_cat.has(t.cat):
			by_cat[t.cat] = []
		(by_cat[t.cat] as Array).append([{kind = "item", type = id}, t.name, id, ""])
	var cats := CAT_ORDER.duplicate()
	for c in by_cat:
		if not cats.has(c):
			cats.append(c)
	for c2 in cats:
		if by_cat.has(c2):
			groups.append([c2, by_cat[c2]])
	var models := []
	for fn in DirAccess.get_files_at("res://assets/models"):
		if fn.ends_with(".glb"):
			var nm := fn.get_basename()
			models.append([{kind = "item", type = "model", p = {model = nm, size = 1.0}}, nm, "model:" + nm, ""])
	groups.append(["模型 glb", models])
	for g: Array in groups:
		var entries: Array = (g[1] as Array).filter(func(e: Array) -> bool: return q == "" or str(e[1]).to_lower().contains(q) or str(e[2]).to_lower().contains(q))
		if entries.is_empty():
			continue
		var head := Label.new()
		head.text = "  " + g[0]
		head.theme_type_variation = &"Section"
		list.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		var m2 := MarginContainer.new()
		m2.add_theme_constant_override("margin_left", 8)
		m2.add_theme_constant_override("margin_right", 8)
		m2.add_theme_constant_override("margin_bottom", 8)
		m2.add_child(grid)
		list.add_child(m2)
		for e: Array in entries:
			var what: Dictionary = e[0]
			var btn := AssetButton.new(ed, what, e[1], e[2] if what.kind == "item" else "", e[3])
			grid.add_child(btn)
			if what.kind == "item":
				var key: String = e[2]
				_buttons[key] = btn
				var tex: Texture2D = ed.thumbs.request(key, {type = what.type, p = what.get("p", {})})
				if tex:
					btn.set_thumb(tex)


func on_thumb(key: String, tex: Texture2D) -> void:
	if _buttons.has(key) and is_instance_valid(_buttons[key]):
		(_buttons[key] as AssetButton).set_thumb(tex)
