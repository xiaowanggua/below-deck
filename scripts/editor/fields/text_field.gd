class_name TextField
extends EdField
## A line of text, committed on Enter or when focus leaves.

var edit: LineEdit


func _init(p_key: String, text: String, value: String, placeholder := "") -> void:
	super(p_key, text)
	edit = LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text_submitted.connect(func(t: String) -> void: emit_value(t))
	edit.focus_exited.connect(func() -> void:
		if edit.text != value:
			emit_value(edit.text))
	add_child(edit)
