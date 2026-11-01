class_name VecField
extends EdField
## Three numbers (a position) in compact boxes; each is committed on Enter or when focus leaves.

var edits: Array[LineEdit] = []
var _v: Vector3


func _init(p_key: String, text: String, value: Vector3, _step := 0.01, axes := ["X", "Y", "Z"]) -> void:
	super(p_key, text)
	_v = value
	var cols := [Color("e0574f"), Color("6cbf7d"), Color("5b95e0")]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in axes.size():
		var tag := Label.new()
		tag.text = axes[i]
		tag.add_theme_color_override("font_color", cols[i])
		tag.add_theme_font_override("font", EdTheme.mono_font)
		row.add_child(tag)
		var e := LineEdit.new()
		e.text = "%.2f" % value[i]
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		e.custom_minimum_size.x = 48
		e.select_all_on_focus = true
		var ii := i
		var commit := func(t: String) -> void:
			if t.is_valid_float() and not is_equal_approx(t.to_float(), _v[ii]):
				_v[ii] = t.to_float()
				emit_value(_v)
		e.text_submitted.connect(commit)
		e.focus_exited.connect(func() -> void: commit.call(e.text))
		edits.append(e)
		row.add_child(e)
	add_child(row)
