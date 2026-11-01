class_name StatusBar
extends PanelContainer
## Bottom line: what is under the cursor, what the last snap stuck to, the selection, how long the
## last rebuild took; on the right the issue and history buttons that open the drawer.

var ed: Node
var pos_label: Label
var snap_label: Label
var sel_label: Label
var time_label: Label
var hint_label: Label
var issues_btn: Button
var history_btn: Button


func _init(editor: Node) -> void:
	ed = editor
	add_theme_stylebox_override("panel", EdTheme.box(EdTheme.HULL, Color(0, 0, 0, 0), 0, Vector4(12, 3, 6, 3)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	add_child(h)
	pos_label = _mono(h)
	snap_label = _mono(h)
	sel_label = _mono(h)
	time_label = _mono(h)
	hint_label = Label.new()
	hint_label.theme_type_variation = &"Muted"
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.clip_text = true
	h.add_child(hint_label)
	issues_btn = Button.new()
	issues_btn.theme_type_variation = &"FlatButton"
	issues_btn.text = "问题 0"
	issues_btn.pressed.connect(func() -> void: ed.toggle_drawer("issues"))
	h.add_child(issues_btn)
	history_btn = Button.new()
	history_btn.theme_type_variation = &"FlatButton"
	history_btn.text = "历史"
	history_btn.pressed.connect(func() -> void: ed.toggle_drawer("history"))
	h.add_child(history_btn)


func _mono(h: HBoxContainer) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"Mono"
	h.add_child(l)
	return l


func set_issues(n_err: int, n_warn: int) -> void:
	issues_btn.text = "问题 %d" % (n_err + n_warn)
	issues_btn.add_theme_color_override("font_color", EdTheme.ERR if n_err > 0 else (EdTheme.WARN if n_warn > 0 else EdTheme.INK2))
