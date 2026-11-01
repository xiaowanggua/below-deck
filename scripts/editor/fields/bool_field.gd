class_name BoolField
extends EdField
## On / off.

var check: CheckBox


func _init(p_key: String, text: String, value: bool, caption := "") -> void:
	super(p_key, text)
	check = CheckBox.new()
	check.text = caption
	check.button_pressed = value
	check.toggled.connect(func(v: bool) -> void: emit_value(v))
	add_child(check)
