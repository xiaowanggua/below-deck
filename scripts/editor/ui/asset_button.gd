class_name AssetButton
extends Button
## One entry of the asset or prefab panel: a picture and a name. Click to start placing it, or drag
## it straight into the viewport.

var ed: Node
var what := {}
var thumb: Texture2D
var glyph := ""
var caption := ""
var sub := ""


func _init(editor: Node, p_what: Dictionary, p_caption: String, p_sub := "", p_glyph := "") -> void:
	ed = editor
	what = p_what
	caption = p_caption
	sub = p_sub
	glyph = p_glyph
	custom_minimum_size = Vector2(110, 44)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_type_variation = &"FlatButton"
	focus_mode = Control.FOCUS_NONE
	tooltip_text = p_caption + ("\n" + p_sub if p_sub != "" else "")
	add_theme_stylebox_override("normal", EdTheme.box(EdTheme.PANEL, Color(0, 0, 0, 0), 6, Vector4(6, 4, 6, 4)))
	add_theme_stylebox_override("hover", EdTheme.box(EdTheme.RAISE, Color(0, 0, 0, 0), 6, Vector4(6, 4, 6, 4)))
	add_theme_stylebox_override("pressed", EdTheme.box(EdTheme.RAISE, Color(EdTheme.SAFETY, 0.6), 6, Vector4(6, 4, 6, 4)))
	pressed.connect(func() -> void: ed.start_place(what))


func set_thumb(t: Texture2D) -> void:
	thumb = t
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2(5, 5), Vector2(44, 34))
	draw_rect(r, EdTheme.HULL)
	if thumb:
		draw_texture_rect(thumb, r, false)
	elif glyph != "":
		EdIcons.draw(self, glyph, r.grow(-6), EdTheme.INK2)
	var f := get_theme_default_font()
	draw_string(f, Vector2(56, 20), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 60, 13, EdTheme.INK)
	if sub != "":
		draw_string(EdTheme.mono_font, Vector2(56, 36), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - 60, 11, EdTheme.INK3)


func _get_drag_data(_at: Vector2) -> Variant:
	var l := Label.new()
	l.text = caption
	l.add_theme_color_override("font_color", EdTheme.SAFETY_INK)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", EdTheme.box(EdTheme.SAFETY, Color(0, 0, 0, 0), 5, Vector4(8, 3, 8, 3)))
	pc.add_child(l)
	set_drag_preview(pc)
	return {place = what}
