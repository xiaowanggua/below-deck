class_name ToolBar
extends PanelContainer
## Second line: the tools (one button per tool script), the snap settings, 3D / 2D and the view
## options. A third strip below shows the active tool's own options.

var ed: Node
var tool_buttons := {}
var snap_btn: Button
var mode_3d: Button
var mode_2d: Button
var view_btn: Button
var options: HBoxContainer
var _snap_pop: PopupPanel
var _view_pop: PopupPanel


func _init(editor: Node) -> void:
	ed = editor
	add_theme_stylebox_override("panel", EdTheme.box(EdTheme.PANEL, Color(0, 0, 0, 0), 0, Vector4(8, 3, 8, 3)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	v.add_child(h)
	var last_group := -1
	for t: EdTool in ed.tool_list():
		if not t.on_toolbar:
			continue
		var group := t.order / 10
		if last_group >= 0 and group != last_group:
			h.add_child(VSeparator.new())
		last_group = group
		var tip := t.name + ("  " + OS.get_keycode_string(t.key) if t.key != KEY_NONE else "")
		var b := IconButton.new(t.icon, tip)
		var tid := t.id
		b.pressed.connect(func() -> void: ed.set_tool(tid))
		tool_buttons[t.id] = b
		h.add_child(b)
	h.add_child(VSeparator.new())
	snap_btn = Button.new()
	snap_btn.theme_type_variation = &"FlatButton"
	snap_btn.pressed.connect(_open_snap)
	h.add_child(snap_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 0)
	mode_3d = Button.new()
	mode_3d.text = "3D"
	mode_3d.toggle_mode = true
	mode_3d.pressed.connect(func() -> void: ed.set_view_mode("3d"))
	mode_2d = Button.new()
	mode_2d.text = "2D"
	mode_2d.toggle_mode = true
	mode_2d.pressed.connect(func() -> void: ed.set_view_mode("2d"))
	for b2 in [mode_3d, mode_2d]:
		b2.focus_mode = Control.FOCUS_NONE
		b2.tooltip_text = "Tab 切换 3D / 2D"
		seg.add_child(b2)
	h.add_child(seg)
	view_btn = Button.new()
	view_btn.text = "视图"
	view_btn.theme_type_variation = &"FlatButton"
	view_btn.pressed.connect(_open_view)
	h.add_child(view_btn)
	options = HBoxContainer.new()
	options.add_theme_constant_override("separation", 8)
	options.custom_minimum_size.y = 28
	v.add_child(options)


func refresh() -> void:
	for id in tool_buttons:
		(tool_buttons[id] as IconButton).active = ed.tool.id == id
	var s: EditorSnap = ed.snap
	var dots := ""
	for on in [s.grid_on, s.surface_on, s.object_on, s.wall_on]:
		dots += "●" if on else "○"
	snap_btn.text = "吸附 %s m  %s" % [str(s.step) if s.grid_on else "关", dots]
	mode_3d.button_pressed = ed.view_mode == "3d"
	mode_2d.button_pressed = ed.view_mode == "2d"
	for b in [mode_3d, mode_2d]:
		var on: bool = b.button_pressed
		for st in ["normal", "pressed", "hover", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, EdTheme.box(EdTheme.SAFETY if on else (EdTheme.RAISE if st.begins_with("hover") else EdTheme.HULL), Color(0, 0, 0, 0), 5, Vector4(12, 3, 12, 3)))
		b.add_theme_color_override("font_color", EdTheme.SAFETY_INK if on else EdTheme.INK2)
		b.add_theme_color_override("font_pressed_color", EdTheme.SAFETY_INK)
		b.add_theme_color_override("font_hover_color", EdTheme.SAFETY_INK if on else EdTheme.INK)


func fill_options(t: EdTool) -> void:
	for c in options.get_children():
		c.queue_free()
	var name := Label.new()
	name.text = t.name
	name.add_theme_color_override("font_color", EdTheme.SAFETY)
	options.add_child(name)
	t.options(options)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_child(spacer)
	var hint := Label.new()
	hint.text = t.hint
	hint.theme_type_variation = &"Muted"
	hint.clip_text = true
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	options.add_child(hint)


func _popup(btn: Control, build: Callable) -> PopupPanel:
	var p := PopupPanel.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	build.call(v)
	add_child(p)
	var r := btn.get_global_rect()
	p.popup(Rect2i(Vector2i(r.position + Vector2(0, r.size.y + 4)), Vector2i(260, 10)))
	p.popup_hide.connect(func() -> void: p.queue_free())
	return p


func _open_snap() -> void:
	var s: EditorSnap = ed.snap
	_popup(snap_btn, func(v: VBoxContainer) -> void:
		var title := Label.new()
		title.text = "吸附"
		title.theme_type_variation = &"Section"
		v.add_child(title)
		var rows := [["grid_on", "网格", "结构固定 2 m，物件按步长"], ["surface_on", "表面", "放到地面或其他物件顶面"],
			["object_on", "物体", "边缘对齐，放上去即挂接"], ["wall_on", "墙", "贴墙并朝外，记住贴哪面墙"],
			["mount_on", "高度", "灯贴天花板、墙板贴标准高度；关掉后高度自由（Shift+拖动上下调）"]]
		for r: Array in rows:
			var cb := CheckBox.new()
			cb.text = "%s　%s" % [r[1], r[2]]
			cb.button_pressed = s.get(r[0])
			var key: String = r[0]
			cb.toggled.connect(func(on: bool) -> void:
				s.set(key, on)
				refresh())
			v.add_child(cb)
			if key == "grid_on":
				var steps := HBoxContainer.new()
				for st in [0.1, 0.25, 0.5, 1.0, 2.0]:
					var b := Button.new()
					b.text = str(st)
					b.theme_type_variation = &"SoftButton" if is_equal_approx(s.step, st) else &"FlatButton"
					var stv: float = st
					b.pressed.connect(func() -> void:
						s.step = stv
						refresh()
						_open_snap())
					steps.add_child(b)
				v.add_child(steps)
		var ang := HBoxContainer.new()
		var al := Label.new()
		al.text = "旋转步进"
		al.theme_type_variation = &"Muted"
		ang.add_child(al)
		for a in [5.0, 15.0, 45.0, 90.0]:
			var b2 := Button.new()
			b2.text = "%d°" % int(a)
			b2.theme_type_variation = &"SoftButton" if is_equal_approx(s.angle, a) else &"FlatButton"
			var av: float = a
			b2.pressed.connect(func() -> void:
				s.angle = av
				_open_snap())
			ang.add_child(b2)
		v.add_child(ang)
		var foot := Label.new()
		foot.text = "按住 Ctrl 临时关闭吸附"
		foot.theme_type_variation = &"Muted"
		v.add_child(foot))


func _open_view() -> void:
	var pv: EditorPreview = ed.preview
	_popup(view_btn, func(v: VBoxContainer) -> void:
		var rows := [["墙体", [["full", "全高"], ["half", "半高"], ["low", "轮廓"]], pv.cut, func(val: String) -> void: ed.set_cut(val)],
			["光照", [["edit", "编辑"], ["game", "游戏"]], "game" if pv.game_light else "edit", func(val: String) -> void: ed.set_game_light(val == "game")]]
		for r: Array in rows:
			var h := HBoxContainer.new()
			var l := Label.new()
			l.text = r[0]
			l.custom_minimum_size.x = 44
			l.theme_type_variation = &"Muted"
			h.add_child(l)
			for o: Array in r[1]:
				var b := Button.new()
				b.text = o[1]
				b.theme_type_variation = &"SoftButton" if r[2] == o[0] else &"FlatButton"
				var val: String = o[0]
				var cb: Callable = r[3]
				b.pressed.connect(func() -> void:
					cb.call(val)
					_open_view())
				h.add_child(b)
			v.add_child(h)
		# brightness of the game rendering
		var bh := HBoxContainer.new()
		var bl := Label.new()
		bl.text = "亮度"
		bl.custom_minimum_size.x = 44
		bl.theme_type_variation = &"Muted"
		bh.add_child(bl)
		var sl := HSlider.new()
		sl.min_value = 1.0
		sl.max_value = 5.0
		sl.step = 0.25
		sl.value = pv.brightness
		sl.custom_minimum_size.x = 150
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bv := Label.new()
		bv.text = "×%.2f" % pv.brightness
		bv.theme_type_variation = &"Mono"
		sl.value_changed.connect(func(val: float) -> void:
			pv.set_brightness(val)
			bv.text = "×%.2f" % val
			ed.redraw())
		bh.add_child(sl)
		bh.add_child(bv)
		v.add_child(bh)
		var bn := Label.new()
		bn.text = "游戏渲染下提亮暗处（[ ] 键），×1 和游戏一样"
		bn.theme_type_variation = &"Muted"
		v.add_child(bn)
		var shows := [["show_grid", "网格"], ["show_ducts", "爬行管道（透过墙显示，可点选）"], ["show_light_ranges", "所有灯光的照亮范围"],
			["show_cones", "视野锥（选中的船员）"], ["show_all_cones", "所有船员的视野"], ["show_patrols", "巡逻线"], ["show_labels", "房间名"]]
		for s: Array in shows:
			var cb2 := CheckBox.new()
			cb2.text = s[1]
			var key: String = s[0]
			cb2.button_pressed = ed.get(key)
			cb2.toggled.connect(func(on: bool) -> void:
				ed.set(key, on)
				ed.redraw())
			v.add_child(cb2)
		# one checkbox per deck, top deck first, however many decks the zone has
		var lh := Label.new()
		lh.text = "楼层显示"
		lh.theme_type_variation = &"Muted"
		v.add_child(lh)
		for l in range(pv.lay.L.size() - 1, -1, -1):
			var cro := CheckBox.new()
			cro.text = "L%d · y %.1f%s" % [l, float(pv.lay.L[l].y), "  （当前）" if l == pv.cur_layer else ""]
			cro.button_pressed = pv.is_layer_on(l)
			cro.disabled = l == pv.cur_layer
			var ll := l
			cro.toggled.connect(func(on: bool) -> void: ed.set_layer_visible(ll, on))
			v.add_child(cro)
		var lrow := HBoxContainer.new()
		var allb := Button.new()
		allb.text = "全部"
		allb.theme_type_variation = &"SoftButton"
		allb.pressed.connect(func() -> void: ed.show_all_layers())
		var onlyb := Button.new()
		onlyb.text = "只看当前层"
		onlyb.theme_type_variation = &"SoftButton"
		onlyb.pressed.connect(func() -> void: ed.only_current_layer())
		lrow.add_child(allb)
		lrow.add_child(onlyb)
		v.add_child(lrow))
