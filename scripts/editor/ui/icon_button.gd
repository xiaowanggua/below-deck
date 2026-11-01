class_name IconButton
extends Button
## A square tool button showing an EdIcons glyph; `active` underlines it in safety yellow.

var icon_name := ""
var active := false:
	set(v):
		active = v
		queue_redraw()
var tint := Color(0, 0, 0, 0)


func _init(p_icon := "", tip := "", size := 32) -> void:
	icon_name = p_icon
	tooltip_text = tip
	theme_type_variation = &"FlatButton"
	custom_minimum_size = Vector2(size, 30)
	focus_mode = Control.FOCUS_NONE


func _draw() -> void:
	var col := EdTheme.SAFETY if active else (EdTheme.INK if is_hovered() else EdTheme.INK2)
	if tint.a > 0.0:
		col = tint
	if disabled:
		col = EdTheme.INK3
	var r := Rect2(Vector2.ZERO, size)
	if active:
		draw_style_box(EdTheme.box(EdTheme.RAISE), r)
		draw_rect(Rect2(Vector2(8, size.y - 3), Vector2(size.x - 16, 2)), EdTheme.SAFETY)
	var ir := Rect2((size - Vector2(16, 16)) * 0.5, Vector2(16, 16))
	EdIcons.draw(self, icon_name, ir, col)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
		queue_redraw()
