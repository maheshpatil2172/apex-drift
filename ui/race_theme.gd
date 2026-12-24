class_name RaceTheme
extends RefCounted

## Programmatic high-contrast motorsport UI theme shared by all menus and HUD.

const COL_BG := Color(0.05, 0.08, 0.13, 0.86)
const COL_BG_SOLID := Color(0.07, 0.11, 0.17, 0.96)
const COL_BORDER := Color(0.24, 0.56, 0.72, 0.58)
const COL_CYAN := Color(0.0, 0.88, 1.0)
const COL_AMBER := Color(1.0, 0.48, 0.16)
const COL_GREEN := Color(0.16, 0.88, 0.54)
const COL_RED := Color(1.0, 0.24, 0.26)
const COL_TEXT := Color(0.96, 0.98, 1.0)
const COL_MUTED := Color(0.68, 0.77, 0.86)


static func make_stylebox(
	bg: Color,
	border: Color = COL_BORDER,
	radius: int = 12,
	border_w: int = 1,
	pad_x: int = 16,
	pad_y: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border_w)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18

	t.set_stylebox("panel", "PanelContainer", make_stylebox(COL_BG, COL_BORDER, 14, 1, 18, 14))
	t.set_color("font_color", "Label", COL_TEXT)

	# Standard sleek dark glass button
	var btn_norm := make_stylebox(Color(0.1, 0.16, 0.24, 0.9), Color(0.26, 0.58, 0.76, 0.65), 10, 2, 20, 11)
	var btn_hov := make_stylebox(Color(0.15, 0.26, 0.38, 0.95), COL_CYAN, 10, 2, 20, 11)
	var btn_press := make_stylebox(Color(0.0, 0.6, 0.76, 0.95), Color(0.85, 0.98, 1.0), 10, 2, 20, 11)
	var btn_focus := make_stylebox(Color(0.14, 0.25, 0.38, 0.95), COL_CYAN, 10, 3, 20, 11)
	var btn_dis := make_stylebox(Color(0.08, 0.1, 0.14, 0.5), Color(0.2, 0.25, 0.3, 0.4), 10, 1, 20, 11)

	t.set_stylebox("normal", "Button", btn_norm)
	t.set_stylebox("hover", "Button", btn_hov)
	t.set_stylebox("pressed", "Button", btn_press)
	t.set_stylebox("focus", "Button", btn_focus)
	t.set_stylebox("disabled", "Button", btn_dis)
	t.set_color("font_color", "Button", COL_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)

	# Progress bar styling
	t.set_stylebox("background", "ProgressBar", make_stylebox(Color(0.06, 0.1, 0.16, 0.9), Color(0.2, 0.32, 0.44, 0.7), 6, 1, 0, 0))
	t.set_stylebox("fill", "ProgressBar", make_stylebox(COL_CYAN, COL_CYAN, 6, 0, 0, 0))

	# Sliders
	t.set_stylebox("slider", "HSlider", make_stylebox(Color(0.12, 0.18, 0.26, 0.95), COL_BORDER, 5, 1, 0, 4))
	t.set_stylebox("grabber_area", "HSlider", make_stylebox(COL_CYAN, COL_CYAN, 5, 0, 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", make_stylebox(Color(0.35, 0.94, 1.0), COL_CYAN, 5, 0, 0, 4))

	return t


static func style_primary_button(btn: Button, accent: Color = COL_AMBER) -> void:
	var norm := make_stylebox(accent.darkened(0.08), accent.lightened(0.28), 12, 2, 26, 14)
	var hov := make_stylebox(accent.lightened(0.06), Color.WHITE, 12, 2, 26, 14)
	var prs := make_stylebox(accent.darkened(0.28), Color.WHITE, 12, 2, 26, 14)
	var foc := make_stylebox(accent.lightened(0.04), Color.WHITE, 12, 3, 26, 14)
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("focus", foc)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
