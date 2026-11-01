class_name ColorField
extends EdField
## Colour, stored in the map as [r, g, b].

var pick: ColorPickerButton


func _init(p_key: String, text: String, value: Color) -> void:
	super(p_key, text)
	pick = ColorPickerButton.new()
	pick.color = value
	pick.edit_alpha = false
	pick.custom_minimum_size = Vector2(60, 24)
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.popup_closed.connect(func() -> void: emit_value([snappedf(pick.color.r, 0.001), snappedf(pick.color.g, 0.001), snappedf(pick.color.b, 0.001)]))
	add_child(pick)
