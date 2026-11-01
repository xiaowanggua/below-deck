class_name EdTool
extends RefCounted
## One editor tool. Every script in scripts/editor/tools/ extends this; the editor lists them on the
## toolbar in `order`. Viewport input reaches the active tool after camera navigation.

var ed: Node              ## MapEditor
var id := ""
var name := ""
var icon := ""
var key := KEY_NONE       ## shortcut
var order := 100
var hint := ""            ## status-bar help while active
var on_toolbar := true


func activate() -> void:
	pass


func deactivate() -> void:
	pass


## Viewport input; true when used.
func input(_ev: InputEvent) -> bool:
	return false


## Extra 3D strokes while active.
func draw_gizmo(_g: EditorGizmo) -> void:
	pass


## Extra 2D marks over the viewport while active.
func draw_overlay(_o: Control) -> void:
	pass


## Fills the tool-options strip under the toolbar.
func options(_box: HBoxContainer) -> void:
	pass


# ------------------------------------------------------------------ helpers for tools

func mouse() -> Vector2:
	return ed.vp_mouse()


func label(text: String, muted := true) -> Label:
	var l := Label.new()
	l.text = text
	if muted:
		l.theme_type_variation = &"Muted"
	return l


func spin(value: float, lo: float, hi: float, step: float, cb: Callable, width := 70) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size.x = width
	s.value_changed.connect(cb)
	return s


func choice(items: Array, selected: int, cb: Callable, width := 140) -> OptionButton:
	var o := OptionButton.new()
	for i in items.size():
		o.add_item(str(items[i]), i)
	o.select(selected)
	o.custom_minimum_size.x = width
	o.item_selected.connect(cb)
	return o
