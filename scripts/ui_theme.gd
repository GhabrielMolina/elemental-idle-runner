extends RefCounted

# Tema comum da HUD. As cores elementais continuam vindo dos SVGs originais.
const INK := Color("#102637")
const PANEL := Color("#142e40", 0.97)
const TEXT := Color("#ecf4ee")
const MUTED := Color("#b5ccce")
const GOLD := Color("#f3c969")
const CYAN := Color("#65d3dc")

static func panel_style(background := PANEL, border := Color("#385c6b"), padding := 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	style.shadow_color = Color(0.02, 0.07, 0.1, 0.22)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 3)
	return style

static func create_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 14
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", GOLD)
	theme.set_color("font_pressed_color", "Button", GOLD)
	theme.set_color("font_disabled_color", "Button", Color("#7d969e"))
	theme.set_constant("h_separation", "Button", 8)
	theme.set_constant("icon_max_width", "Button", 26)
	theme.set_stylebox("normal", "Button", panel_style(Color("#213e50"), Color("#527886"), 8))
	theme.set_stylebox("hover", "Button", panel_style(Color("#2b4e60"), GOLD, 8))
	theme.set_stylebox("pressed", "Button", panel_style(Color("#34545b"), GOLD, 8))
	theme.set_stylebox("disabled", "Button", panel_style(Color("#192e3c"), Color("#304955"), 8))
	var focus := panel_style(Color(0, 0, 0, 0), GOLD, 8)
	focus.set_border_width_all(2)
	focus.shadow_size = 0
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("panel", "PanelContainer", panel_style())
	return theme

static func style_bar(bar: ProgressBar, color: Color, height := 8) -> void:
	bar.custom_minimum_size.y = height
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := panel_style(Color("#0a1c29"), Color("#294856"), 0)
	background.shadow_size = 0
	bar.add_theme_stylebox_override("background", background)
	var fill := panel_style(color, color, 0)
	fill.shadow_size = 0
	bar.add_theme_stylebox_override("fill", fill)
