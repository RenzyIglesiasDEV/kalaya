extends RefCounted

const PANEL = preload("res://Assets/UI/parchment_panel.tres")
const INK := Color(0.23, 0.12, 0.055)
const MUTED_INK := Color(0.40, 0.29, 0.18)

static func panel(control: Control) -> void:
	control.add_theme_stylebox_override("panel", PANEL)

static func label(control: Label, color: Color = INK) -> void:
	control.add_theme_color_override("font_color", color)
	control.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)

static func inset(highlighted: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.38, 0.22, 0.08, 0.16 if highlighted else 0.07)
	style.border_color = Color(0.39, 0.25, 0.12, 0.85 if highlighted else 0.40)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style

static func button(control: Button, paper: bool = true) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style: StyleBox
		if paper:
			var sheet := PANEL.duplicate() as StyleBoxTexture
			sheet.modulate_color = {"normal": Color.WHITE, "hover": Color(1, 0.91, 0.73), "pressed": Color(0.86, 0.71, 0.48), "disabled": Color(0.82, 0.79, 0.71, 0.8)}[state]
			sheet.content_margin_left = 12
			sheet.content_margin_right = 12
			sheet.content_margin_top = 6
			sheet.content_margin_bottom = 6
			style = sheet
		else:
			style = inset(state in ["hover", "pressed"])
		control.add_theme_stylebox_override(state, style)
	var focus := inset(true)
	focus.draw_center = false
	control.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(state, INK)
	control.add_theme_color_override("font_disabled_color", MUTED_INK)
	control.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)

