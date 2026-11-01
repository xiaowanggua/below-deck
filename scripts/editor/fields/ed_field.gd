class_name EdField
extends HBoxContainer
## One row of the inspector: a label and an editor. Emits `changed(key, value)` when edited.
## Subclasses: one per kind of value.

signal changed(key: String, value: Variant)

var key := ""
var name_label: Label


func _init(p_key := "", text := "") -> void:
	key = p_key
	add_theme_constant_override("separation", 10)
	name_label = Label.new()
	name_label.text = text
	name_label.custom_minimum_size.x = 68
	name_label.add_theme_color_override("font_color", EdTheme.INK2)
	name_label.clip_text = true
	add_child(name_label)


func emit_value(v: Variant) -> void:
	changed.emit(key, v)
