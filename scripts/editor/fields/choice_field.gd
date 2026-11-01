class_name ChoiceField
extends EdField
## One of a list. options: [[value, label], ...].

var opt: OptionButton
var _values := []


func _init(p_key: String, text: String, value: Variant, options: Array) -> void:
	super(p_key, text)
	opt = OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.fit_to_longest_item = false
	var sel := 0
	for i in options.size():
		var o: Variant = options[i]
		var v: Variant = o[0] if o is Array else o
		var lab: String = str(o[1]) if o is Array else str(o)
		opt.add_item(lab, i)
		_values.append(v)
		if str(v) == str(value):
			sel = i
	opt.select(sel)
	opt.item_selected.connect(func(i: int) -> void: emit_value(_values[i]))
	add_child(opt)
