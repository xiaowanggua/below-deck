class_name NumField
extends EdField
## Number with a spin box; `handle` marks values that also have a drag handle in the viewport.

var spin: SpinBox


func _init(p_key: String, text: String, value: float, lo: float, hi: float, step: float, unit := "", handle := false, integer := false) -> void:
	super(p_key, text)
	spin = SpinBox.new()
	spin.min_value = lo
	spin.max_value = hi
	spin.step = 1.0 if integer else step
	spin.rounded = integer
	spin.allow_greater = not integer
	spin.allow_lesser = not integer
	spin.value = value
	spin.suffix = unit
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.select_all_on_focus = true
	if handle:
		spin.get_line_edit().add_theme_stylebox_override("normal", EdTheme.box(EdTheme.HULL, Color(EdTheme.SAFETY, 0.55), 5, Vector4(7, 3, 7, 3)))
		spin.tooltip_text = "视口里有黄色手柄可以拖"
	spin.value_changed.connect(func(v: float) -> void: emit_value(int(v) if integer else v))
	add_child(spin)
