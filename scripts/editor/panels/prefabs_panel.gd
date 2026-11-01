class_name PrefabsPanel
extends VBoxContainer
## Saved prefabs: click or drag one into the viewport to place it; a room prefab dropped into a
## selected room lays out against that room's walls. Save the selection as a new prefab below.

var ed: Node
var list: VBoxContainer


func _init(editor: Node) -> void:
	ed = editor
	add_theme_constant_override("separation", 0)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 8)
	m.add_child(list)
	sc.add_child(m)
	add_child(sc)
	var foot := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		foot.add_theme_constant_override("margin_" + side, 10)
	var save := Button.new()
	save.text = "把选中的存为预制件"
	save.theme_type_variation = &"SoftButton"
	save.pressed.connect(func() -> void: ed.save_prefab_dialog())
	foot.add_child(save)
	add_child(foot)


func build() -> void:
	for c in list.get_children():
		c.queue_free()
	var all: Array = ed.prefabs.list()
	if all.is_empty():
		var l := Label.new()
		l.text = "还没有预制件。选中一组物件或一个房间，点下面的按钮保存。"
		l.theme_type_variation = &"Muted"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(l)
		return
	for d: Dictionary in all:
		var row := HBoxContainer.new()
		var kind := "整间房间 · %s" % RoomTypes.get_type(d.get("room_type", "")).name if d.get("kind", "") == "room" else "组合"
		var sub := "%s · %d 件%s" % [kind, (d.get("items", []) as Array).size(), " · %d 人" % (d.get("crew", []) as Array).size() if not (d.get("crew", []) as Array).is_empty() else ""]
		var btn := AssetButton.new(ed, {kind = "prefab", data = d}, d.get("name", d._file), sub, "layers")
		btn.custom_minimum_size.x = 180
		row.add_child(btn)
		if d.get("kind", "") == "room":
			var fit := Button.new()
			fit.text = "摆进选中房间"
			fit.theme_type_variation = &"FlatButton"
			fit.tooltip_text = "按墙对齐摆进当前选中的房间"
			fit.pressed.connect(func() -> void: ed.fit_prefab(d))
			row.add_child(fit)
		var del := IconButton.new("close", "删除这个预制件", 28)
		del.pressed.connect(func() -> void:
			ed.prefabs.delete(d)
			build())
		row.add_child(del)
		list.add_child(row)
