class_name EdTheme
extends RefCounted
## Look of the map editor: dark steel panels, the game's cold-white ink, deck safety yellow for the
## active tool, selection and handles. Built in code so it needs no theme resource.

const HULL := Color("0b1114")
const PANEL := Color("11191d")
const PANEL2 := Color("162026")
const RAISE := Color("1d2930")
const LINE := Color("243238")
const INK := Color("d7e6e2")
const INK2 := Color("8fa3a1")
const INK3 := Color("5c706f")
const SAFETY := Color("e8b52e")
const SAFETY_INK := Color("1b1504")
const COLD := Color("93d3c9")
const ERR := Color("e5584f")
const WARN := Color("e3913d")

static var ui_font: Font
static var mono_font: Font


static func fonts() -> void:
	if ui_font:
		return
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Source Han Sans SC", "Microsoft YaHei", "sans-serif"])
	sf.fallbacks = [CjkFont.simplified()]
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	ui_font = sf
	var mono := FontFile.new()
	mono.load_dynamic_font("res://assets/fonts/ShareTechMono-Regular.ttf")
	mono.fallbacks = [sf]
	mono_font = mono


static func box(bg: Color, border := Color(0, 0, 0, 0), radius := 6, pad := Vector4(8, 4, 8, 4), bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(bw)
	return s


static func make() -> Theme:
	fonts()
	var t := Theme.new()
	t.default_font = ui_font
	t.default_font_size = 13
	var clear := StyleBoxEmpty.new()
	# panels
	t.set_stylebox("panel", "Panel", box(PANEL, Color(0, 0, 0, 0), 0))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Color(0, 0, 0, 0), 0, Vector4(0, 0, 0, 0)))
	for n in ["Label", "Button", "CheckBox", "CheckButton", "MenuButton", "OptionButton", "LinkButton"]:
		t.set_color("font_color", n, INK)
	t.set_color("font_color", "Label", INK)
	# buttons
	t.set_stylebox("normal", "Button", box(RAISE, Color(0, 0, 0, 0), 6, Vector4(10, 5, 10, 5)))
	t.set_stylebox("hover", "Button", box(RAISE.lightened(0.08), Color(0, 0, 0, 0), 6, Vector4(10, 5, 10, 5)))
	t.set_stylebox("pressed", "Button", box(RAISE.darkened(0.1), Color(0, 0, 0, 0), 6, Vector4(10, 5, 10, 5)))
	t.set_stylebox("disabled", "Button", box(PANEL2, Color(0, 0, 0, 0), 6, Vector4(10, 5, 10, 5)))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), SAFETY, 6, Vector4(10, 5, 10, 5)))
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", SAFETY)
	t.set_color("font_disabled_color", "Button", INK3)
	t.set_color("font_focus_color", "Button", INK)
	# flat variations
	t.set_type_variation("FlatButton", "Button")
	t.set_stylebox("normal", "FlatButton", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 6, Vector4(8, 4, 8, 4)))
	t.set_stylebox("hover", "FlatButton", box(RAISE, Color(0, 0, 0, 0), 6, Vector4(8, 4, 8, 4)))
	t.set_stylebox("pressed", "FlatButton", box(RAISE, Color(0, 0, 0, 0), 6, Vector4(8, 4, 8, 4)))
	t.set_color("font_color", "FlatButton", INK2)
	t.set_color("font_hover_color", "FlatButton", INK)
	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", box(SAFETY, Color(0, 0, 0, 0), 6, Vector4(12, 5, 12, 5)))
	t.set_stylebox("hover", "PrimaryButton", box(SAFETY.lightened(0.1), Color(0, 0, 0, 0), 6, Vector4(12, 5, 12, 5)))
	t.set_stylebox("pressed", "PrimaryButton", box(SAFETY.darkened(0.1), Color(0, 0, 0, 0), 6, Vector4(12, 5, 12, 5)))
	t.set_color("font_color", "PrimaryButton", SAFETY_INK)
	t.set_color("font_hover_color", "PrimaryButton", SAFETY_INK)
	t.set_color("font_pressed_color", "PrimaryButton", SAFETY_INK)
	t.set_type_variation("SoftButton", "Button")
	t.set_stylebox("normal", "SoftButton", box(Color(SAFETY, 0.14), Color(0, 0, 0, 0), 6, Vector4(10, 5, 10, 5)))
	t.set_stylebox("hover", "SoftButton", box(Color(SAFETY, 0.22), Color(0, 0, 0, 0), 6, Vector4(10, 5, 10, 5)))
	t.set_stylebox("pressed", "SoftButton", box(Color(SAFETY, 0.3), Color(0, 0, 0, 0), 6, Vector4(10, 5, 10, 5)))
	t.set_color("font_color", "SoftButton", SAFETY)
	t.set_color("font_hover_color", "SoftButton", SAFETY)
	# inputs
	for n2 in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", n2, box(HULL, Color(0, 0, 0, 0), 5, Vector4(7, 3, 7, 3)))
		t.set_stylebox("focus", n2, box(HULL, Color(SAFETY, 0.7), 5, Vector4(7, 3, 7, 3)))
		t.set_stylebox("read_only", n2, box(PANEL2, Color(0, 0, 0, 0), 5, Vector4(7, 3, 7, 3)))
		t.set_color("font_color", n2, INK)
		t.set_color("font_placeholder_color", n2, INK3)
		t.set_color("caret_color", n2, SAFETY)
		t.set_color("selection_color", n2, Color(SAFETY, 0.35))
		t.set_font("font", n2, mono_font)
	t.set_stylebox("normal", "OptionButton", box(HULL, Color(0, 0, 0, 0), 5, Vector4(8, 3, 8, 3)))
	t.set_stylebox("hover", "OptionButton", box(PANEL2, Color(0, 0, 0, 0), 5, Vector4(8, 3, 8, 3)))
	t.set_stylebox("pressed", "OptionButton", box(PANEL2, Color(0, 0, 0, 0), 5, Vector4(8, 3, 8, 3)))
	t.set_stylebox("focus", "OptionButton", box(Color(0, 0, 0, 0), Color(SAFETY, 0.6), 5, Vector4(8, 3, 8, 3)))
	t.set_color("font_hover_color", "OptionButton", INK)
	# popups and menus
	t.set_stylebox("panel", "PopupMenu", box(Color("1a252b"), LINE, 8, Vector4(4, 4, 4, 4)))
	t.set_stylebox("hover", "PopupMenu", box(RAISE, Color(0, 0, 0, 0), 5, Vector4(8, 3, 8, 3)))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_color("font_accelerator_color", "PopupMenu", INK3)
	t.set_color("font_disabled_color", "PopupMenu", INK3)
	t.set_color("font_separator_color", "PopupMenu", INK3)
	t.set_stylebox("panel", "PopupPanel", box(Color("1a252b"), LINE, 8, Vector4(10, 10, 10, 10)))
	t.set_stylebox("panel", "TooltipPanel", box(Color("26343b"), LINE, 5, Vector4(8, 4, 8, 4)))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_stylebox("panel", "AcceptDialog", box(PANEL, LINE, 8, Vector4(14, 12, 14, 12)))
	# tree
	t.set_stylebox("panel", "Tree", box(PANEL2, Color(0, 0, 0, 0), 0, Vector4(4, 4, 4, 4)))
	t.set_stylebox("focus", "Tree", clear)
	t.set_stylebox("selected", "Tree", box(Color(SAFETY, 0.15), Color(0, 0, 0, 0), 4))
	t.set_stylebox("selected_focus", "Tree", box(Color(SAFETY, 0.18), Color(0, 0, 0, 0), 4))
	t.set_stylebox("hovered", "Tree", box(RAISE, Color(0, 0, 0, 0), 4))
	t.set_stylebox("cursor", "Tree", clear)
	t.set_stylebox("cursor_unfocused", "Tree", clear)
	t.set_color("font_color", "Tree", INK2)
	t.set_color("font_selected_color", "Tree", INK)
	t.set_color("guide_color", "Tree", Color(0, 0, 0, 0))
	t.set_color("relationship_line_color", "Tree", LINE)
	t.set_constant("v_separation", "Tree", 3)
	t.set_constant("item_margin", "Tree", 14)
	t.set_constant("draw_guides", "Tree", 0)
	# tabs
	t.set_stylebox("tab_selected", "TabBar", box(PANEL2, Color(0, 0, 0, 0), 6, Vector4(12, 6, 12, 6)))
	t.set_stylebox("tab_unselected", "TabBar", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 6, Vector4(12, 6, 12, 6)))
	t.set_stylebox("tab_hovered", "TabBar", box(RAISE, Color(0, 0, 0, 0), 6, Vector4(12, 6, 12, 6)))
	t.set_color("font_selected_color", "TabBar", INK)
	t.set_color("font_unselected_color", "TabBar", INK3)
	t.set_color("font_hovered_color", "TabBar", INK2)
	# split containers and scroll bars
	t.set_constant("separation", "HSplitContainer", 1)
	t.set_constant("separation", "VSplitContainer", 1)
	t.set_stylebox("split_bar_background", "HSplitContainer", box(LINE, Color(0, 0, 0, 0), 0, Vector4(0, 0, 0, 0)))
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 4, Vector4(3, 0, 3, 0)))
	t.set_stylebox("grabber", "VScrollBar", box(RAISE, Color(0, 0, 0, 0), 4))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(LINE.lightened(0.1), Color(0, 0, 0, 0), 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(INK3, Color(0, 0, 0, 0), 4))
	t.set_stylebox("scroll", "HScrollBar", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 4, Vector4(0, 3, 0, 3)))
	t.set_stylebox("grabber", "HScrollBar", box(RAISE, Color(0, 0, 0, 0), 4))
	# separators
	t.set_constant("separation", "HSeparator", 1)
	t.set_stylebox("separator", "HSeparator", box(LINE, Color(0, 0, 0, 0), 0, Vector4(0, 0, 0, 0)))
	t.set_stylebox("separator", "VSeparator", box(LINE, Color(0, 0, 0, 0), 0, Vector4(0, 0, 0, 0)))
	# label variations
	t.set_type_variation("Muted", "Label")
	t.set_color("font_color", "Muted", INK3)
	t.set_font_size("font_size", "Muted", 12)
	t.set_type_variation("Mono", "Label")
	t.set_font("font", "Mono", mono_font)
	t.set_color("font_color", "Mono", INK2)
	t.set_font_size("font_size", "Mono", 12)
	t.set_type_variation("Title", "Label")
	t.set_font_size("font_size", "Title", 16)
	t.set_type_variation("Section", "Label")
	t.set_color("font_color", "Section", INK3)
	t.set_font_size("font_size", "Section", 12)
	t.set_type_variation("Warn", "Label")
	t.set_color("font_color", "Warn", WARN)
	return t
