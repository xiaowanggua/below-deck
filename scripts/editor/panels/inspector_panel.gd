class_name InspectorPanel
extends ScrollContainer
## The right-hand panel: what is selected and everything about it you can change. Item fields come
## from the item type's own `ui` list, so a new item script shows up here without touching this file.

## Readable names for option values item scripts use (unknown values show as they are).
const OPTION_NAMES := {
	"boxes": "箱子", "cans": "罐头", "books": "书", "linen": "布草", "none": "空",
	"galv": "镀锌钢", "wood": "木", "stainless": "不锈钢", "paint_grey": "灰漆", "paint_green": "绿漆", "paint_blue": "蓝漆",
	"paint_black": "黑漆", "metal_rusty": "锈钢", "frame_paint": "结构漆", "pipe_paint": "管道漆", "fabric": "包覆层",
	"mirror": "镜子", "screen": "屏幕", "cardboard": "纸板", "cardboard_frost": "冻纸箱",
	"on": "常亮", "flicker": "闪烁", "buzz": "嗡鸣", "dead": "坏了", "dying": "将熄",
	"red": "红", "blue": "蓝", "grey": "灰", "green": "绿", "white": "白",
	"oilskin": "油布雨衣", "survival_suit": "救生服", "life_jacket": "救生衣",
	"decal_grime": "污渍", "decal_blood": "血迹", "decal_rust_leak": "锈迹", "decal_scratches": "抓痕", "decal_puddle": "水渍",
}

var ed: Node
var box: VBoxContainer
var _focus_key := ""
var _more_open := {}              ## folded section title -> open


func _init(editor: Node) -> void:
	ed = editor
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	custom_minimum_size.x = 300
	add_theme_stylebox_override("panel", EdTheme.box(EdTheme.PANEL, Color(0, 0, 0, 0), 0, Vector4(0, 0, 0, 0)))
	box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	add_child(box)


func refresh() -> void:
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	_focus_key = ""
	if f and box.is_ancestor_of(f):
		var p := f.get_parent()
		while p and not p is EdField and p != box:
			p = p.get_parent()
		if p is EdField:
			_focus_key = (p as EdField).key
	for c in box.get_children():
		c.queue_free()
	var sel: Array = ed.selection
	if sel.is_empty():
		_zone_summary()
	elif sel.size() > 1:
		_multi(sel)
	else:
		var r: Dictionary = sel[0]
		if ed.doc.get_obj(r).is_empty() and r.k != "cell":
			_zone_summary()
			return
		match r.k:
			"item": _item(r)
			"crew": _crew(r)
			"door", "window", "stairs", "console", "entry", "spawn", "exit": _fixture(r)
			"room": _room(r)
			"cell": _cell(r)


# ------------------------------------------------------------------ building blocks

func _section(title := "", note := "") -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", EdTheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, Vector4(14, 12, 14, 12)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	pc.add_child(v)
	if box.get_child_count() > 0:
		box.add_child(HSeparator.new())
	box.add_child(pc)
	if title != "":
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = title
		l.theme_type_variation = &"Section"
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		if note != "":
			var n := Label.new()
			n.text = note
			n.theme_type_variation = &"Muted"
			h.add_child(n)
		v.add_child(h)
	return v


func _header(title: String, sub: String, icon := "") -> void:
	var v := _section()
	var t := Label.new()
	t.text = title
	t.theme_type_variation = &"Title"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var s := Label.new()
	s.text = sub
	s.theme_type_variation = &"Muted"
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(s)


func _note(v: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"Muted"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)


func _actions(v: VBoxContainer, list: Array) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for a: Array in list:
		var b := Button.new()
		b.text = a[0]
		if a.size() > 2:
			b.theme_type_variation = a[2]
		if a.size() > 3:
			b.disabled = a[3]
		b.pressed.connect(a[1])
		flow.add_child(b)
	v.add_child(flow)


func _add(v: VBoxContainer, f: EdField, on_change: Callable) -> void:
	f.changed.connect(on_change)
	v.add_child(f)
	if f.key != "" and f.key == _focus_key:
		var target: Control = f.get_child(f.get_child_count() - 1)
		if target is SpinBox:
			(target as SpinBox).get_line_edit().call_deferred("grab_focus")
		else:
			target.call_deferred("grab_focus")


## Writes one optional field: empty strings, false booleans and empty values are erased so the map
## file keeps only what was set; anything else is stored.
func _set_opt(r: Dictionary, key: String, val: Variant, label: String) -> void:
	_edit(label, {structure = true}, func() -> void:
		var o: Dictionary = ed.doc.get_obj(r)
		var drop: bool = (val is bool and not bool(val)) or (val is String and String(val) == "")
		if drop:
			o.erase(key)
		else:
			o[key] = val)


## Material names for a choice field, from the material library.
func _materials(empty_label := "") -> Array:
	return MatLib.material_options(empty_label)


## A folded section: a toggle button and its fields (remembered while the editor runs).
func _more(title := "更多设置") -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", EdTheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, Vector4(14, 4, 14, 8)))
	if box.get_child_count() > 0:
		box.add_child(HSeparator.new())
	box.add_child(pc)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 7)
	pc.add_child(outer)
	var open: bool = _more_open.get(title, false)
	var b := Button.new()
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.theme_type_variation = &"FlatButton"
	b.text = ("▾ " if open else "▸ ") + title
	outer.add_child(b)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	v.visible = open
	outer.add_child(v)
	b.pressed.connect(func() -> void:
		_more_open[title] = not v.visible
		v.visible = not v.visible
		b.text = ("▾ " if v.visible else "▸ ") + title)
	return v


func _link(v: VBoxContainer, icon: String, title: String, sub: String, btn := "", cb := Callable()) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", EdTheme.box(EdTheme.PANEL2, Color(0, 0, 0, 0), 7, Vector4(10, 8, 10, 8)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(18, 18)
	ic.draw.connect(func() -> void: EdIcons.draw(ic, icon, Rect2(Vector2.ZERO, Vector2(18, 18)), EdTheme.SAFETY))
	h.add_child(ic)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	var a := Label.new()
	a.text = title
	tv.add_child(a)
	if sub != "":
		var b := Label.new()
		b.text = sub
		b.theme_type_variation = &"Muted"
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(b)
	h.add_child(tv)
	if btn != "":
		var bt := Button.new()
		bt.text = btn
		bt.theme_type_variation = &"FlatButton"
		bt.pressed.connect(cb)
		h.add_child(bt)
	pc.add_child(h)
	v.add_child(pc)


## Applies an edit to the selected object's dictionary as one history step.
func _edit(label: String, what: Dictionary, fn: Callable) -> void:
	ed.doc.edit(label, what, fn)


# ------------------------------------------------------------------ nothing selected

func _zone_summary() -> void:
	var doc: MapDoc = ed.doc
	var z := doc.zone()
	var role := "战役第 %d 区" % (ZoneDefs.campaign.find(doc.zi) + 1) if ZoneDefs.campaign.has(doc.zi) else ("训练关" if doc.zi == ZoneDefs.tutorial else "停用")
	_header(z.get("name", ""), "%s · %s · %d 层" % [doc.ids[doc.zi], role, (z.layers as Array).size()])
	var v := _section("概况")
	var rows := [["房间", str((z.rooms as Dictionary).size())], ["物件", str((z.items as Array).size())], ["船员", str((z.crew as Array).size())],
		["门 / 窗 / 楼梯", "%d / %d / %d" % [(z.doors as Array).size(), (z.windows as Array).size(), (z.stairs as Array).size()]],
		["问题", "%d" % (ed.issues as Array).size()]]
	for r: Array in rows:
		var h := HBoxContainer.new()
		var a := Label.new()
		a.text = r[0]
		a.theme_type_variation = &"Muted"
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		var b := Label.new()
		b.text = r[1]
		b.theme_type_variation = &"Mono"
		h.add_child(b)
		v.add_child(h)
	_actions(v, [["区域设置", func() -> void: ed.open_zone_settings()]])
	var v2 := _section("怎么开始")
	for line in ["左边「素材」里拖东西进视口，或点一下再在视口里点", "选中物件后拖黄色手柄改尺寸，贴墙会自动朝外",
		"「画空间」工具拖矩形画房间和走廊（2 m 一格）", "选中房间拖四边手柄拉伸，贴墙的东西跟着墙走",
		"Tab 切换 3D / 2D，PageUp / PageDown 换楼层", "F5 从出生点试玩，Shift+F5 从镜头下方试玩"]:
		_note(v2, "· " + line)


func _multi(sel: Array) -> void:
	_header("选中 %d 个对象" % sel.size(), "拖动一起移动 · 旋转工具一起转")
	var v := _section("操作")
	_actions(v, [["存为预制件", func() -> void: ed.save_prefab_dialog(), &"SoftButton"],
		["复制", func() -> void: ed.duplicate_selection()],
		["随机微调", func() -> void: ed.jitter_selection()],
		["删除", func() -> void: ed.delete_selection(), &"FlatButton"]])
	_note(v, "随机微调：每个物件随机挪几厘米、转几度，打破排得太整齐的感觉")


# ------------------------------------------------------------------ items

func _item(r: Dictionary) -> void:
	var doc: MapDoc = ed.doc
	var it: Dictionary = doc.get_obj(r)
	var t := ItemTypes.get_type(it.type)
	var rel: EditorRelations = ed.rel
	_header(EdObj.label(doc, r), "%s · %s · %s" % [it.type, t.cat if t else "?", EdObj.space_name(doc.zone(), int(it.get("layer", 0)), ed.preview.grid.cell_of(it.pos)) if ed.preview.grid else ""])
	# relations
	var v := _section("挂接")
	var any := false
	var wa := rel.wall_anchor(it.id)
	if not wa.is_empty():
		var sub := "距%s %.2f m" % [wa.corner_name, wa.from_corner] if wa.has("from_corner") else "贴墙放置，朝向房间"
		_link(v, "anchor", "贴%s" % wa.side, sub)
		any = true
	var parent := rel.parent_of(it.id)
	if parent != "":
		var pit := doc.find_item(parent)
		var local := Transform3D(Basis(Vector3.UP, deg_to_rad(float(pit.get("yaw", 0.0)))), pit.pos).affine_inverse() * (it.pos as Vector3)
		_link(v, "top", "放在 %s 顶面" % EdObj.label(doc, EdObj.ref("item", parent)), "相对位置 (%.2f, %.2f)，跟着它移动" % [local.x, local.z], "选中", func() -> void: ed.select([EdObj.ref("item", parent)]))
		any = true
	var kids := rel.children_of(it.id)
	if not kids.is_empty():
		var names := []
		for k in kids:
			names.append(EdObj.label(doc, EdObj.ref("item", k)))
		_link(v, "child", "上面放着 %d 件" % kids.size(), "、".join(names) + "，移动时一起走", "全选", func() -> void:
			var refs := [r]
			for k2 in kids:
				refs.append(EdObj.ref("item", k2))
			ed.select(refs))
		any = true
	if not any:
		_note(v, "没有贴墙，也没放在别的物件上")
	# parameters from the type script
	if t and not t.ui.is_empty():
		var pv := _section("参数", "黄框 = 视口里有手柄" if not t.handles.is_empty() else "")
		var p := ItemTypes.params_of(it)
		var handled := {}
		for h: Array in t.handles:
			handled[h[0]] = true
		for f: Array in t.ui:
			var key: String = f[0]
			var lab: String = f[1]
			var val: Variant = p.get(key)
			var field: EdField
			if f.size() >= 5:
				var integer := typeof(t.params.get(key)) == TYPE_INT
				field = NumField.new(key, lab, float(val), float(f[2]), float(f[3]), float(f[4]), "", handled.has(key), integer)
			elif f.size() == 3 and f[2] is Array:
				var opts := []
				for o in f[2]:
					opts.append([o, OPTION_NAMES.get(str(o), str(o))])
				field = ChoiceField.new(key, lab, val, opts)
			elif f.size() == 3 and f[2] == "color":
				field = ColorField.new(key, lab, ItemType.col(val))
			elif f.size() == 3 and f[2] == "model":
				var models := []
				for fn in DirAccess.get_files_at("res://assets/models"):
					if fn.ends_with(".glb"):
						models.append([fn.get_basename(), fn.get_basename()])
				field = ChoiceField.new(key, lab, val, models)
			else:
				field = BoolField.new(key, lab, bool(val))
			_add(pv, field, func(k: String, value: Variant) -> void:
				_edit("修改 %s %s" % [t.name, lab], {items = [it.id]}, func() -> void:
					var o: Dictionary = doc.get_obj(r)
					var pp: Dictionary = (o.get("p", {}) as Dictionary).duplicate(true)
					pp[k] = value
					o.p = pp))
	# transform
	var tv := _section("位置与朝向", "Y 就是高度；选中后 Shift+拖动可以上下移动")
	_add(tv, VecField.new("pos", "位置", it.pos), func(_k: String, value: Variant) -> void:
		_edit("移动 %s" % EdObj.label(doc, r), {items = [it.id]}, func() -> void: doc.get_obj(r).pos = value))
	_add(tv, NumField.new("yaw", "朝向", float(it.get("yaw", 0.0)), -180.0, 180.0, 1.0, "°"), func(_k: String, value: Variant) -> void:
		_edit("旋转 %s" % EdObj.label(doc, r), {items = [it.id]}, func() -> void: doc.get_obj(r).yaw = value))
	var layers := []
	for i in (doc.zone().layers as Array).size():
		layers.append([i, "L%d · y %.1f" % [i, float(doc.zone().layers[i].y)]])
	_add(tv, ChoiceField.new("layer", "楼层", int(it.get("layer", 0)), layers), func(_k: String, value: Variant) -> void:
		_edit("改楼层", {items = [it.id]}, func() -> void: doc.get_obj(r).layer = int(value)))
	var av := _section("操作")
	_actions(av, [["存为预制件", func() -> void: ed.save_prefab_dialog(), &"SoftButton"],
		["复制", func() -> void: ed.duplicate_selection()],
		["换个样子", func() -> void: _edit("重新随机", {items = [it.id]}, func() -> void: doc.get_obj(r).seed = randi() & 0x7fffffff)],
		["删除", func() -> void: ed.delete_selection(), &"FlatButton"]])


# ------------------------------------------------------------------ crew

func _crew(r: Dictionary) -> void:
	var doc: MapDoc = ed.doc
	var c: Dictionary = doc.get_obj(r)
	var models := EdObj.crew_models()
	_header(models.get(c.model, c.model), "%s · %s" % [c.model, EdObj.space_name(doc.zone(), int(c.l), c.c)])
	var v := _section("角色")
	var ml := []
	for k: String in models:
		ml.append([k, models[k]])
	_add(v, ChoiceField.new("model", "模型", c.model, ml), func(_k: String, val: Variant) -> void:
		_edit("换船员模型", {crew = true}, func() -> void: doc.get_obj(r).model = val))
	var anims := EdObj.crew_anims()
	var al := []
	if not anims.has(c.anim):
		al.append([c.anim, c.anim])
	for a: String in anims:
		al.append([a, anims[a]])
	_add(v, ChoiceField.new("anim", "动作", c.anim, al), func(_k: String, val: Variant) -> void:
		_edit("换动作", {crew = true}, func() -> void: doc.get_obj(r).anim = val))
	_add(v, NumField.new("yaw", "朝向", float(c.yaw), -180.0, 180.0, 1.0, "°"), func(_k: String, val: Variant) -> void:
		_edit("船员朝向", {crew = true}, func() -> void: doc.get_obj(r).yaw = val))
	var layers := _layers()
	_add(v, ChoiceField.new("l", "楼层", int(c.l), layers), func(_k: String, val: Variant) -> void:
		_edit("船员楼层", {crew = true}, func() -> void: doc.get_obj(r).l = int(val)))
	_add(v, BoolField.new("seat", "坐姿", c.get("seat", false), "坐在椅子上（游戏里会摆一把椅子）"), func(_k: String, val: Variant) -> void:
		_edit("坐姿", {crew = true}, func() -> void: doc.get_obj(r).seat = val))
	var pv := _section("巡逻", "%d 个点 · 循环" % (c.get("patrol", []) as Array).size() if not (c.get("patrol", []) as Array).is_empty() else "原地工作")
	_note(pv, "选中船员时视口里显示巡逻点，可以直接拖动")
	var no_patrol := (c.get("patrol", []) as Array).size() < 2
	_actions(pv, [["画巡逻路线", func() -> void: ed.start_patrol(), &"SoftButton"],
		["预览巡逻", func() -> void: ed.preview_patrol(c.id), &"Button", no_patrol],
		["清除巡逻", func() -> void: _edit("清除巡逻", {crew = true}, func() -> void: doc.get_obj(r).patrol = []), &"FlatButton", (c.get("patrol", []) as Array).is_empty()]])
	if not (c.get("patrol", []) as Array).is_empty():
		var pl := int(c.l)
		for q: Variant in c.patrol:
			if q is Vector3i:
				pl = q.z
				break
		_add(pv, ChoiceField.new("patrol_layer", "巡逻所在层", pl, layers), func(_k: String, val: Variant) -> void:
			_edit("巡逻楼层", {crew = true}, func() -> void:
				var o: Dictionary = doc.get_obj(r)
				var pts := []
				for q: Variant in o.patrol:
					pts.append(Vector3i(q.x, q.y, int(val)) if int(val) != int(o.l) else Vector2i(q.x, q.y))
				o.patrol = pts))
		_note(pv, "所有巡逻点在同一层；要跨层就用多条巡逻路线")
	# less-used settings, folded away
	var mv := _more("更多设置")
	_add(mv, TextField.new("role", "角色 / 标记", c.get("role", ""), "自由文字，如 gate、guard、sniper；游戏按标记处理"), func(_k: String, val: Variant) -> void:
		_edit("船员角色", {crew = true}, func() -> void:
			var o: Dictionary = doc.get_obj(r)
			if String(val).strip_edges() == "":
				o.erase("role")
			else:
				o.role = String(val).strip_edges()))
	_note(mv, "位置偏移（拖动会同时改格子和偏移；这里只微调格子内位置）")
	_add(mv, NumField.new("off_x", "X 偏移", float((c.get("off", Vector2.ZERO) as Vector2).x), -0.95, 0.95, 0.05, " m"), func(_k: String, val: Variant) -> void:
		_edit("船员位置", {crew = true}, func() -> void:
			var o: Dictionary = doc.get_obj(r)
			o.off = Vector2(float(val), (o.get("off", Vector2.ZERO) as Vector2).y)))
	_add(mv, NumField.new("off_z", "Z 偏移", float((c.get("off", Vector2.ZERO) as Vector2).y), -0.95, 0.95, 0.05, " m"), func(_k: String, val: Variant) -> void:
		_edit("船员位置", {crew = true}, func() -> void:
			var o: Dictionary = doc.get_obj(r)
			o.off = Vector2((o.get("off", Vector2.ZERO) as Vector2).x, float(val))))
	# per-crew numbers over the model profile
	var eff: Dictionary = (Crew.PROFILES.get(c.model, Crew.PROFILES["engineer"]) as Dictionary).duplicate(true)
	var overrides := c.get("stats", {}) is Dictionary and not (c.get("stats", {}) as Dictionary).is_empty()
	if overrides:
		eff.merge(c.get("stats", {}), true)
	_add(mv, BoolField.new("stats", "覆盖数值", overrides, "单独调这个人的数值（默认用模型档案）"), func(_k: String, on: Variant) -> void:
		_edit("船员数值", {crew = true}, func() -> void:
			var o: Dictionary = doc.get_obj(r)
			if on:
				o.stats = {}
			else:
				o.erase("stats")))
	if overrides:
		_stat_num(mv, r, eff, "hp", "血量", 10.0, 999.0, 5.0)
		_stat_num(mv, r, eff, "speed", "移速", 0.5, 8.0, 0.1, " m/s")
		_stat_pair(mv, r, eff, "burst", "连发", 1.0, 12.0, 1.0, true)
		_stat_num(mv, r, eff, "gap", "射击间隔", 0.03, 1.5, 0.01, " s")
		_stat_pair(mv, r, eff, "aim", "瞄准", 0.05, 3.0, 0.05, false, " s")
		_stat_num(mv, r, eff, "dmg", "伤害", 0.2, 5.0, 0.1)
		_stat_pair(mv, r, eff, "keep", "保持距离", 0.5, 20.0, 0.5, false, " m")
		_note(mv, "取消“覆盖数值”就回到模型档案")
	var av := _section("操作")
	_actions(av, [["复制", func() -> void: ed.duplicate_selection()], ["删除", func() -> void: ed.delete_selection(), &"FlatButton"]])


## Layer choices for the open zone.
func _layers() -> Array:
	var out := []
	for i in (ed.doc.zone().layers as Array).size():
		out.append([i, "L%d · y %.1f" % [i, float(ed.doc.zone().layers[i].y)]])
	return out


func _stat_num(v: VBoxContainer, r: Dictionary, eff: Dictionary, key: String, label: String, lo: float, hi: float, step: float, unit := "") -> void:
	_add(v, NumField.new("stat_" + key, label, float(eff.get(key, 0.0)), lo, hi, step, unit), func(_k: String, val: Variant) -> void:
		_set_stat(r, key, val))


func _stat_pair(v: VBoxContainer, r: Dictionary, eff: Dictionary, key: String, label: String, lo: float, hi: float, step: float, integer := false, unit := "") -> void:
	var pair: Array = eff.get(key, [lo, hi])
	_add(v, NumField.new("stat_" + key + "0", label + " 低", float(pair[0]), lo, hi, step, unit, false, integer), func(_k: String, val: Variant) -> void:
		_set_stat(r, key, [val, ((ed.doc.get_obj(r).get("stats", {}) as Dictionary).get(key, eff.get(key, [lo, hi])) as Array)[1]]))
	_add(v, NumField.new("stat_" + key + "1", label + " 高", float(pair[1]), lo, hi, step, unit, false, integer), func(_k: String, val: Variant) -> void:
		_set_stat(r, key, [((ed.doc.get_obj(r).get("stats", {}) as Dictionary).get(key, eff.get(key, [lo, hi])) as Array)[0], val]))


## Writes one override into the crew's `stats` (merged over the model profile by crew.gd).
func _set_stat(r: Dictionary, key: String, val: Variant) -> void:
	_edit("船员数值", {crew = true}, func() -> void:
		var o: Dictionary = ed.doc.get_obj(r)
		var s: Dictionary = (o.get("stats", {}) as Dictionary).duplicate(true)
		s[key] = val
		o.stats = s)


# ------------------------------------------------------------------ fixtures

func _fixture(r: Dictionary) -> void:
	var doc: MapDoc = ed.doc
	var o: Dictionary = doc.get_obj(r)
	_header(EdObj.label(doc, r), "%s · L%d · 格 (%d, %d)" % [EdObj.KIND_NAMES[r.k], int(o.get("l", 0)), (o.get("cell", o.get("c", Vector2i.ZERO)) as Vector2i).x, (o.get("cell", o.get("c", Vector2i.ZERO)) as Vector2i).y + int(doc.zone().row0)])
	var v := _section("设置")
	match r.k:
		"door":
			var styles := []
			for k in EdObj.DOOR_STYLES:
				styles.append([k, EdObj.DOOR_STYLES[k]])
			var style := String(o.get("style", "plain"))
			_add(v, ChoiceField.new("style", "类型", style, styles), func(_k: String, val: Variant) -> void:
				_set_opt(r, "style", val, "门的类型"))
			_add(v, ChoiceField.new("state", "状态", String(o.get("state", "")), [["", "按房间类型"], ["open", "开着"], ["closed", "关着"], ["ajar", "半开"], ["locked", "锁着（只能由控制台打开）"]]), func(_k: String, val: Variant) -> void:
				_set_opt(r, "state", val, "门的状态"))
			_add(v, NumField.new("w", "宽", float(o.get("w", 1.0)), 0.7, 1.7, 0.05, " m"), func(_k: String, val: Variant) -> void:
				_set_opt(r, "w", val, "门宽"))
			_add(v, ChoiceField.new("leaf", "门叶材质", String(o.get("leaf", "")), _materials("按房间类型")), func(_k: String, val: Variant) -> void:
				_set_opt(r, "leaf", val, "门叶材质"))
			_note(v, "拖动门会吸到最近的墙段上；锁着的水密门要由控制台联动打开")
			_door_link(o)
			var mv := _more("更多设置")
			_add(mv, NumField.new("h", "高", float(o.get("h", 2.0)), 1.2, 3.2, 0.05, " m"), func(_k: String, val: Variant) -> void:
				_set_opt(r, "h", val, "门高"))
			_add(mv, NumField.new("sill", "门槛", float(o.get("sill", 0.0)), 0.0, 0.4, 0.01, " m"), func(_k: String, val: Variant) -> void:
				_set_opt(r, "sill", val, "门槛高度"))
			_add(mv, ChoiceField.new("frame", "门框材质", String(o.get("frame", "")), _materials("默认")), func(_k: String, val: Variant) -> void:
				_set_opt(r, "frame", val, "门框材质"))
			_add(mv, BoolField.new("window", "门叶有窗", bool(o.get("window", false))), func(_k: String, val: Variant) -> void:
				_set_opt(r, "window", val, "门叶窗"))
			_add(mv, NumField.new("open_angle", "开门角度", float(o.get("open_angle", 95.0)), 30.0, 130.0, 5.0, "°"), func(_k: String, val: Variant) -> void:
				_set_opt(r, "open_angle", val, "开门角度"))
			_add(mv, ChoiceField.new("hinge", "铰链", String(o.get("hinge", "left")), [["left", "左"], ["right", "右"]]), func(_k: String, val: Variant) -> void:
				_set_opt(r, "hinge", val, "铰链方向"))
			_add(mv, BoolField.new("auto_close", "自动回关", bool(o.get("auto_close", false)), "开 3 秒后自己关上"), func(_k: String, val: Variant) -> void:
				_set_opt(r, "auto_close", val, "自动回关"))
			_add(mv, BoolField.new("needs_hands", "需宿主双手打开", bool(o.get("needs_hands", false)), "本体打不开（HUD 会指向它）"), func(_k: String, val: Variant) -> void:
				_set_opt(r, "needs_hands", val, "需宿主打开"))
			_add(mv, ChoiceField.new("lamp", "门顶灯", String(o.get("lamp", "on" if style == "watertight" else "")), [["", "没有"], ["on", "常亮"], ["dying", "将熄"]]), func(_k: String, val: Variant) -> void:
				_set_opt(r, "lamp", val, "门顶灯"))
		"window":
			var kind := String(o.get("kind", "rect"))
			_add(v, ChoiceField.new("kind", "类型", kind, [["rect", "方窗"], ["porthole", "舷窗"]]), func(_k: String, val: Variant) -> void:
				_set_opt(r, "kind", val, "窗的类型"))
			if kind == "porthole":
				_add(v, NumField.new("r", "半径", float(o.get("r", 0.2)), 0.1, 0.5, 0.01, " m"), func(_k: String, val: Variant) -> void:
					_set_opt(r, "r", val, "舷窗半径"))
			else:
				_add(v, NumField.new("w", "宽", float(o.get("w", 1.2)), 0.4, 2.4, 0.05, " m"), func(_k: String, val: Variant) -> void:
					_set_opt(r, "w", val, "窗宽"))
				_add(v, NumField.new("h", "高", float(o.get("h", 0.7)), 0.3, 1.8, 0.05, " m"), func(_k: String, val: Variant) -> void:
					_set_opt(r, "h", val, "窗高"))
			_add(v, NumField.new("sill", "窗台高度", float(o.get("sill", 1.5 if kind == "porthole" else 1.45)), 0.4, 2.4, 0.05, " m"), func(_k: String, val: Variant) -> void:
				_set_opt(r, "sill", val, "窗台高度"))
		"stairs":
			_add(v, NumField.new("len", "长度", int(o.get("len", 3)), 1, 8, 1, " 格", true, true), func(_k: String, val: Variant) -> void:
				_edit("楼梯长度", {structure = true}, func() -> void: doc.get_obj(r).len = int(val)))
			_add(v, NumField.new("w", "宽", float(o.get("w", 1.2)), 0.6, 1.8, 0.1, " m", true), func(_k: String, val: Variant) -> void:
				_edit("楼梯宽", {structure = true}, func() -> void: doc.get_obj(r).w = val))
			_note(v, "旋转工具每拖四分之一圈换一个方向；顶端要落在上一层的地板上")
			var mvs := _more("更多设置")
			_add(mvs, NumField.new("step", "台阶高", float(o.get("step", 0.22)), 0.12, 0.35, 0.01, " m"), func(_k: String, val: Variant) -> void:
				_set_opt(r, "step", val, "台阶高度"))
			_add(mvs, ChoiceField.new("rails", "栏杆", String(o.get("rails", "both")), [["both", "两侧"], ["left", "左侧"], ["right", "右侧"], ["none", "没有"]]), func(_k: String, val: Variant) -> void:
				_set_opt(r, "rails", val, "楼梯栏杆"))
		"spawn":
			_add(v, NumField.new("yaw", "朝向", float(o.yaw), -180.0, 180.0, 1.0, "°"), func(_k: String, val: Variant) -> void:
				_edit("出生朝向", {markers = true}, func() -> void: doc.get_obj(r).yaw = val))
		"console":
			_note(v, "宿主按住 E 操作它；操作完成后打开下面勾选的门，HUD 指向第一扇")
			_console_links(o)
		"entry":
			_note(v, "从上一区进来的水密门；进来后存档，身后的门封死")
		"exit":
			_note(v, "走到这里（1.6 m 内）黑场切换区域；目标、到达形态和重置都可以设置")
			var targets := [["", "下一区（按战役顺序）"]]
			for i in doc.zones.size():
				if i != doc.zi:
					targets.append([doc.ids[i], "%s（%s）" % [doc.zones[i].get("name", doc.ids[i]), doc.ids[i]]])
			_add(v, ChoiceField.new("to", "通往", String(o.get("to", "")), targets), func(_k: String, val: Variant) -> void:
				_set_opt(r, "to", val, "终点通往"))
			_add(v, ChoiceField.new("form", "到达形态", String(o.get("form", "keep")), [["keep", "保持当前形态"], ["monster", "本体（寄生）"]]), func(_k: String, val: Variant) -> void:
				_set_opt(r, "form", val, "到达形态"))
			_add(v, BoolField.new("reset", "重置击杀数", bool(o.get("reset", false)), "进入目标区域时击杀数清零"), func(_k: String, val: Variant) -> void:
				_set_opt(r, "reset", val, "重置击杀数"))
			_add(v, BoolField.new("after_unlock", "需要先解锁本区控制台", bool(o.get("after_unlock", doc.zone().get("console") is Dictionary))), func(_k: String, val: Variant) -> void:
				_set_opt(r, "after_unlock", val, "终点解锁条件"))
	var av := _section("操作")
	_actions(av, [["删除", func() -> void: ed.delete_selection(), &"FlatButton", r.k == "spawn"]])


## The console's links: which doors open when it has been worked.
func _console_links(con: Dictionary) -> void:
	var doc: MapDoc = ed.doc
	var z := doc.zone()
	var targets := ZoneDefs.console_targets(z)
	var custom := con.has("opens")
	var lv := _section("联动：操作完成后打开", "自定义" if custom else "默认")
	var nz := ZoneDefs.next_zone(doc.zi)
	var opts := []
	if nz >= 0:
		opts.append(["next_entry", "下一区（%s）的入口水密门" % ZoneDefs.zone(nz).get("name", ZoneDefs.id_of(nz))])
	for d: Dictionary in z.get("doors", []):
		var room := EdObj.space_name(z, int(d.l), d.cell)
		opts.append([String(d.id), "%s %s · %s" % [EdObj.door_label(d), d.id, room]])
	for op: Array in opts:
		var id: String = op[0]
		_add(lv, BoolField.new("link_" + id, "", targets.has(id), op[1]), func(_k: String, on: Variant) -> void:
			_edit("控制台联动", {meta = true}, func() -> void:
				var cur := ZoneDefs.console_targets(doc.zone())
				if on and not cur.has(id):
					cur.append(id)
				elif not on:
					cur.erase(id)
				doc.zone().console.opens = cur))
	if targets.is_empty():
		_note(lv, "⚠ 什么都不打开：操作完控制台不会有任何反应")
	if custom:
		_actions(lv, [["恢复默认（下一区入口 + 所有出口门）", func() -> void:
			_edit("控制台联动", {meta = true}, func() -> void: (doc.zone().console as Dictionary).erase("opens"))]])
	_note(lv, "选中控制台时，视口里用黄色虚线连到它打开的门")


## A door's side of the link: whether the zone's console opens it.
func _door_link(d: Dictionary) -> void:
	var doc: MapDoc = ed.doc
	var z := doc.zone()
	var lv := _section("联动")
	if not z.get("console") is Dictionary:
		_note(lv, "这个区没有控制台；锁着的门永远打不开")
		return
	var id := String(d.get("id", ""))
	var linked := ZoneDefs.console_targets(z).has(id)
	_add(lv, BoolField.new("linked", "", linked, "由本区控制台打开"), func(_k: String, on: Variant) -> void:
		_edit("控制台联动", {meta = true}, func() -> void:
			var cur := ZoneDefs.console_targets(doc.zone())
			if on and not cur.has(id):
				cur.append(id)
			elif not on:
				cur.erase(id)
			doc.zone().console.opens = cur))
	_actions(lv, [["选中控制台", func() -> void: ed.select([EdObj.ref("console", "console")]), &"Button"]])
	if String(d.get("state", "")) == "locked" and not linked:
		_note(lv, "⚠ 门锁着，但没有控制台打开它")


# ------------------------------------------------------------------ rooms and cells

func _room(r: Dictionary) -> void:
	var doc: MapDoc = ed.doc
	var room: Dictionary = doc.get_obj(r)
	var rt := RoomTypes.get_type(room.get("type", ""))
	var bb := EdObj.room_bounds(doc, r.id)
	var cells := EdObj.room_cells(doc, r.id)
	_header(EdObj.label(doc, r), "房间 · %d 格（%.0f × %.0f m）· %.1f ㎡" % [cells.size(), bb.size.x + 0.24, bb.size.z + 0.24, bb.size.x * bb.size.z])
	var v := _section("类型与默认值")
	var types := []
	for id in RoomTypes.ids():
		types.append([id, RoomTypes.get_type(id).name])
	_add(v, ChoiceField.new("type", "类型", room.get("type", "store"), types), func(_k: String, val: Variant) -> void:
		_edit("房间类型", {structure = true}, func() -> void: doc.get_obj(r).type = val))
	_note(v, "地板 %s · 墙 %s · 门默认%s%s" % [String(room.get("floor", rt.floor)), String(room.get("wall", rt.wall)),
		{"open": "开", "closed": "关", "ajar": "半开", "locked": "锁着"}.get(String(room.get("door", rt.door)), rt.door), " · 靠船壳开舷窗" if rt.portholes else ""])
	var mo := _more("覆盖类型的材质与门")
	_add(mo, ChoiceField.new("floor", "地板", String(room.get("floor", "")), _materials("按类型")), func(_k: String, val: Variant) -> void:
		_set_opt(r, "floor", val, "房间地板"))
	_add(mo, ChoiceField.new("wall", "墙面", String(room.get("wall", "")), _materials("按类型")), func(_k: String, val: Variant) -> void:
		_set_opt(r, "wall", val, "房间墙面"))
	_add(mo, ChoiceField.new("leaf", "门叶", String(room.get("leaf", "")), _materials("按类型")), func(_k: String, val: Variant) -> void:
		_set_opt(r, "leaf", val, "房间门叶"))
	_add(mo, ChoiceField.new("door", "门默认状态", String(room.get("door", "")), [["", "按类型"], ["open", "开着"], ["closed", "关着"], ["ajar", "半开"], ["locked", "锁着"]]), func(_k: String, val: Variant) -> void:
		_set_opt(r, "door", val, "房间门状态"))
	_note(v, "拖四边的黄色手柄拉伸，2 m 一格；贴墙的东西跟着各自的墙走")
	var n := _items_in_room(r.id).size()
	var cv := _section("内容", "%d 件" % n)
	_actions(cv, [["存为预制件", func() -> void: ed.save_prefab_dialog(), &"SoftButton"],
		["按类型自动摆一次", func() -> void: ed.auto_furnish(r.id), &"Button", n > 0],
		["清空物件", func() -> void: ed.clear_room(r.id), &"FlatButton", n == 0],
		["删除房间", func() -> void: ed.delete_selection(), &"FlatButton"]])
	if n > 0:
		_note(cv, "“自动摆一次”只用于空房间；想重摆先清空")
	if doc.zi == ZoneDefs.tutorial:
		var tv := _section("进入提示")
		var letter: String = r.id.get_slice(":", 1)
		var tips: Array = (doc.zone().get("tips", {}) as Dictionary).get(letter, [])
		_add(tv, TextField.new("tip", "提示", " / ".join(tips), "多条用 / 分开"), func(_k: String, val: Variant) -> void:
			_edit("进入提示", {meta = true}, func() -> void:
				var t: Dictionary = doc.zone().get("tips", {})
				var lines := []
				for s in String(val).split("/"):
					if s.strip_edges() != "":
						lines.append(s.strip_edges())
				t[letter] = lines
				doc.zone().tips = t))


func _items_in_room(key: String) -> Array:
	var doc: MapDoc = ed.doc
	var l := int(key.get_slice(":", 0))
	var t := key.get_slice(":", 1)
	var out := []
	for it: Dictionary in doc.zone().get("items", []):
		if int(it.get("layer", 0)) == l and ed.preview.grid and ed.preview.grid.ch(l, ed.preview.grid.cell_of(it.pos)) == t:
			out.append(it.id)
	return out


## Crawl duct cell: its network, which way a mouth opens, and quick conversions.
## The grid character at l / c, or "" outside the zone (cells can be picked just past the edge).
func _grid_char(z: Dictionary, l: int, c: Vector2i) -> String:
	if l < 0 or l >= (z.layers as Array).size():
		return ""
	var m: Array = z.layers[l].map
	if c.y < 0 or c.y >= m.size() or c.x < 0 or c.x >= (m[c.y] as String).length():
		return ""
	return (m[c.y] as String)[c.x]


func _duct(l: int, c: Vector2i, ch: String) -> void:
	var doc: MapDoc = ed.doc
	var net: Array = ed.duct_network(l, c)
	var mouths := net.filter(func(q: Vector2i) -> bool: return (doc.zone().layers[l].map[q.y] as String)[q.x] == "@")
	var v := _section("爬行管道", "%d 格 · %d 个管道口" % [net.size(), mouths.size()])
	_note(v, "本体从管道口钻进，同一网络内任意管道口都能钻出。视口里管道透过墙显示，点墙脚就能选到")
	if mouths.size() < 2:
		_note(v, "⚠ 这段管道只有 %d 个管道口，进去就只能原路返回" % mouths.size())
	var key := "%d,%d,%d" % [l, c.x, c.y]
	if ch == "@":
		# which floor cells it could open onto
		var names := {Vector2i(0, -1): "北（船首）", Vector2i(0, 1): "南（船尾）", Vector2i(1, 0): "东（右舷）", Vector2i(-1, 0): "西（左舷）"}
		var opts := [["auto", "自动（正好一格地板时）"]]
		for d: Vector2i in ShipLayout.DIRS:
			var u: String = ed.preview.lay.ch(l, c + d)
			if ZoneDefs.walkable(u) and u != "O":
				opts.append(["%d,%d" % [d.x, d.y], "朝" + String(names[d])])
		var md: Dictionary = doc.zone().get("mouths", {})
		var cur := "auto"
		if md.has(key):
			cur = "%d,%d" % [(md[key] as Vector2i).x, (md[key] as Vector2i).y]
		_add(v, ChoiceField.new("dir", "开口朝向", cur, opts), func(_k: String, val: Variant) -> void:
			_edit("管道口朝向", {structure = true}, func() -> void:
				var mm: Dictionary = doc.zone().get("mouths", {})
				if String(val) == "auto":
					mm.erase(key)
				else:
					var parts := String(val).split(",")
					mm[key] = Vector2i(int(parts[0]), int(parts[1]))
				doc.zone().mouths = mm))
		if ed.preview.lay._mouth_dir(l, c) == Vector2i.ZERO:
			_note(v, "⚠ 打不开：四周没有地板，或者有好几格地板——选一个朝向")
	var acts := []
	if ch == "v":
		acts.append(["改成管道口", func() -> void: _set_cell(l, c, "@", "改成管道口"), &"SoftButton"])
	else:
		acts.append(["改成普通管道", func() -> void: _set_cell(l, c, "v", "改成管道"), &"SoftButton"])
	acts.append(["填成实心", func() -> void: _set_cell(l, c, "#", "删除管道"), &"FlatButton"])
	_actions(v, acts)


func _set_cell(l: int, c: Vector2i, t: String, label: String) -> void:
	_edit(label, {structure = true}, func() -> void:
		ed.ops.set_cell(l, c, t)
		if t != "@":
			(ed.doc.zone().get("mouths", {}) as Dictionary).erase("%d,%d,%d" % [l, c.x, c.y]))


func _cell(r: Dictionary) -> void:
	var doc: MapDoc = ed.doc
	var parts: PackedStringArray = (r.id as String).split(",")
	var l := int(parts[0])
	var c := Vector2i(int(parts[1]), int(parts[2]))
	_header(EdObj.label(doc, r), "L%d · 列 %d · 行 %d" % [l, c.x, c.y + int(doc.zone().row0)])
	var v := _section("一次性布置")
	_note(v, "结果都是普通物件，可以再挪动或删掉")
	var acts := []
	for d: Dresser in DresserTypes.all().values():
		var dd := d
		acts.append([dd.name, func() -> void: ed.run_dresser(dd, [[l, c]]), &"SoftButton"])
	acts.append(["整个区域都布置", func() -> void: ed.run_dresser_menu()])
	_actions(v, acts)
	var ch := _grid_char(doc.zone(), l, c)
	if ch == "v" or ch == "@":
		_duct(l, c, ch)
	var v2 := _section("格子")
	_note(v2, "用「画空间」工具（B）改格子类型；画笔选「爬行管道」「管道口」时沿拖动路径画")
