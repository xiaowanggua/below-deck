class_name DrawerPanel
extends PanelContainer
## Pops up from the status bar over the viewport: the zone's issues (click one to select and frame
## it) and the edit history (click a step to go back to it).

var ed: Node
var tabs: TabBar
var list: VBoxContainer
var page := "issues"


func _init(editor: Node) -> void:
	ed = editor
	visible = false
	add_theme_stylebox_override("panel", EdTheme.box(EdTheme.PANEL2, EdTheme.LINE, 10, Vector4(6, 6, 6, 6)))
	custom_minimum_size = Vector2(420, 220)
	var v := VBoxContainer.new()
	add_child(v)
	var head := HBoxContainer.new()
	tabs = TabBar.new()
	tabs.add_tab("问题")
	tabs.add_tab("历史")
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.tab_changed.connect(func(i: int) -> void:
		page = "issues" if i == 0 else "history"
		refresh())
	head.add_child(tabs)
	var close := IconButton.new("close", "关闭", 28)
	close.pressed.connect(func() -> void: visible = false)
	head.add_child(close)
	v.add_child(head)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	v.add_child(sc)


func show_page(p: String) -> void:
	if visible and page == p:
		visible = false
		return
	page = p
	tabs.current_tab = 0 if p == "issues" else 1
	visible = true
	refresh()


func refresh() -> void:
	if not visible:
		return
	for c in list.get_children():
		c.queue_free()
	if page == "issues":
		var issues: Array = ed.issues
		if issues.is_empty():
			_row("没有发现问题", "", "", Callable())
		for i: Dictionary in issues:
			var sev := "错误" if i.sev == "err" else "警告"
			var at: Vector3 = i.at
			_row(i.msg, sev, "L%d · %.1f, %.1f" % [int(i.get("layer", 0)), at.x, at.z], func() -> void: ed.goto_issue(i))
	else:
		var doc: MapDoc = ed.doc
		for j in range(doc.redo_stack.size() - 1, -1, -1):
			var e: Dictionary = doc.redo_stack[j]
			_row(e.label, "", "可重做", func() -> void:
				for k in doc.redo_stack.size() - j:
					doc.redo(), true)
		for j2 in range(doc.undo_stack.size() - 1, -1, -1):
			var e2: Dictionary = doc.undo_stack[j2]
			var steps := doc.undo_stack.size() - 1 - j2
			_row(e2.label, "", e2.get("time", ""), func() -> void:
				for k in steps:
					doc.undo())
		if doc.undo_stack.is_empty() and doc.redo_stack.is_empty():
			_row("还没有改动", "", "", Callable())


func _row(text: String, sev: String, where: String, cb: Callable, dim := false) -> void:
	var b := Button.new()
	b.theme_type_variation = &"FlatButton"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = ("［%s］ " % sev if sev != "" else "") + text + ("　　" + where if where != "" else "")
	b.clip_text = true
	if sev == "错误":
		b.add_theme_color_override("font_color", EdTheme.ERR)
	elif sev == "警告":
		b.add_theme_color_override("font_color", EdTheme.WARN)
	elif dim:
		b.add_theme_color_override("font_color", EdTheme.INK3)
	if cb.is_valid():
		b.pressed.connect(cb)
	else:
		b.disabled = true
	list.add_child(b)
