class_name TitleBar
extends PanelContainer
## Top line: menus, which zone and deck you are on, undo / redo, save state and play.

var ed: Node
var zone_opt: OptionButton
var layer_opt: OptionButton
var saved_label: Label
var undo_btn: IconButton
var redo_btn: IconButton


func _init(editor: Node) -> void:
	ed = editor
	add_theme_stylebox_override("panel", EdTheme.box(EdTheme.HULL, Color(0, 0, 0, 0), 0, Vector4(12, 4, 8, 4)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	add_child(h)
	var brand := Label.new()
	brand.text = "深舱"
	brand.add_theme_font_size_override("font_size", 14)
	h.add_child(brand)
	var sub := Label.new()
	sub.text = "地图编辑器"
	sub.theme_type_variation = &"Muted"
	h.add_child(sub)
	for m: Array in ed.menus():
		var mb := MenuButton.new()
		mb.text = m[0]
		mb.flat = true
		mb.add_theme_color_override("font_color", EdTheme.INK2)
		var pop := mb.get_popup()
		var actions: Array = m[1]
		for i in actions.size():
			var a: Array = actions[i]
			if a.is_empty():
				pop.add_separator()
				continue
			pop.add_item(a[0], i)
			if a.size() > 2 and a[2] != "":
				pop.set_item_accelerator(pop.get_item_index(i), 0)
				pop.set_item_text(pop.get_item_index(i), a[0] + "　　" + a[2])
		pop.id_pressed.connect(func(id: int) -> void: (actions[id][1] as Callable).call())
		h.add_child(mb)
	var crumb := HBoxContainer.new()
	crumb.add_theme_constant_override("separation", 6)
	zone_opt = OptionButton.new()
	zone_opt.custom_minimum_size.x = 150
	zone_opt.item_selected.connect(func(i: int) -> void: ed.switch_zone(i))
	crumb.add_child(zone_opt)
	var sl := Label.new()
	sl.text = "/"
	sl.theme_type_variation = &"Muted"
	crumb.add_child(sl)
	layer_opt = OptionButton.new()
	layer_opt.custom_minimum_size.x = 120
	layer_opt.item_selected.connect(func(i: int) -> void: ed.set_layer(i))
	crumb.add_child(layer_opt)
	h.add_child(crumb)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)
	undo_btn = IconButton.new("undo", "撤销  Ctrl+Z")
	undo_btn.pressed.connect(func() -> void: ed.doc.undo())
	h.add_child(undo_btn)
	redo_btn = IconButton.new("redo", "重做  Ctrl+Shift+Z")
	redo_btn.pressed.connect(func() -> void: ed.doc.redo())
	h.add_child(redo_btn)
	saved_label = Label.new()
	saved_label.theme_type_variation = &"Muted"
	h.add_child(saved_label)
	var play := Button.new()
	play.text = "▶  试玩"
	play.theme_type_variation = &"PrimaryButton"
	play.tooltip_text = "F5 从出生点试玩 · Shift+F5 从镜头下方试玩"
	play.pressed.connect(func() -> void: ed.play())
	h.add_child(play)


func refresh() -> void:
	var doc: MapDoc = ed.doc
	zone_opt.clear()
	for i in doc.zones.size():
		var z: Dictionary = doc.zones[i]
		var tag := ""
		if i == ZoneDefs.tutorial:
			tag = "　教学"
		elif not ZoneDefs.campaign.has(i):
			tag = "　停用"
		zone_opt.add_item("%s%s%s" % [z.get("name", doc.ids[i]), tag, " ●" if doc.dirty.has(i) else ""], i)
	zone_opt.select(doc.zi)
	layer_opt.clear()
	var z2 := doc.zone()
	for l in (z2.layers as Array).size():
		layer_opt.add_item("L%d · y %.1f" % [l, float(z2.layers[l].y)], l)
	layer_opt.select(ed.preview.cur_layer)
	var n := doc.dirty.size()
	saved_label.text = "● %d 个区未保存" % n if n > 0 else "已保存"
	saved_label.add_theme_color_override("font_color", EdTheme.WARN if n > 0 else EdTheme.INK3)
	undo_btn.disabled = doc.undo_stack.is_empty()
	redo_btn.disabled = doc.redo_stack.is_empty()
