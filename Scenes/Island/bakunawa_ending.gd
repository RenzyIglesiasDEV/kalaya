extends CanvasLayer
## A separate canvas keeps the ending independent of gameplay HUD scaling.
signal return_to_lobby

const TITLE_FONT = preload("res://Assets/Fonts/Montserrat-SemiBold.ttf")
const BODY_FONT = preload("res://Assets/Fonts/Montserrat-Regular.ttf")
var background: ColorRect
var lobby_button: Button
var _column: VBoxContainer
var _seal: MoonSeal
var _eyebrow: Label
var _title: Label
var _summary: Label
var _restored: Label
var _accent: Color
var _return_requested := false
var _main: Node
var _result: String
var _totals: Dictionary

class MoonSeal extends Control:
	var accent := Color(0.92, 0.73, 0.4)
	var restored := true
	func _draw() -> void:
		var spacing := size.x / 8.0
		var radius := minf(spacing * 0.22, size.y * 0.2)
		for index in range(7):
			var center := Vector2(spacing * (index + 1), size.y * 0.4)
			var color := accent if restored else Color(0.24, 0.21, 0.29)
			draw_circle(center, radius, Color(color, 0.13), true, -1.0, true)
			draw_arc(center, radius, 0.0, TAU, 40, color, maxf(1.0, radius * 0.1), true)
			if restored:
				draw_circle(center, radius * 0.45, Color(accent, 0.75), true, -1.0, true)
		var y := size.y * 0.86
		draw_line(Vector2(size.x * 0.13, y), Vector2(size.x * 0.43, y), Color(accent, 0.45), 1.0, true)
		draw_line(Vector2(size.x * 0.57, y), Vector2(size.x * 0.87, y), Color(accent, 0.45), 1.0, true)
		var center := Vector2(size.x * 0.5, y)
		var diamond := PackedVector2Array([center + Vector2(0, -4), center + Vector2(4, 0), center + Vector2(0, 4), center + Vector2(-4, 0)])
		draw_colored_polygon(diamond, accent)

func setup(main: Node, result: String, totals: Dictionary) -> void:
	_main = main
	_result = result
	_totals = totals
	name = "EndingScreen"
	layer = 2000
	process_mode = Node.PROCESS_MODE_ALWAYS
	_accent = Color(0.93, 0.76, 0.45) if result == "good" else Color(0.7, 0.62, 0.87)
	background = ColorRect.new()
	background.name = "EndingBackground"
	background.color = Color.BLACK
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background)
	_column = VBoxContainer.new()
	_column.name = "EndingContent"
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	background.add_child(_column)
	_seal = MoonSeal.new()
	_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal.accent = _accent
	_seal.restored = result == "good"
	_column.add_child(_seal)
	_eyebrow = _label(main.localize("Journey Complete").to_upper(), _accent)
	_title = _label(main.localize("The Sevenfold Dawn" if result == "good" else "The Eternal Eclipse"), Color(1, 0.93, 0.78) if result == "good" else Color(0.87, 0.83, 0.97))
	_title.add_theme_font_override("font", TITLE_FONT)
	_summary = _label(main.localize("Together, you restored the balance of the seven moons." if result == "good" else "The last moon is gone. The Moonblade's light fades into darkness."), Color(0.7, 0.7, 0.73))
	_restored = _label(main.localize("Villagers restored: %d/%d") % [totals.saved, totals.total], _accent)
	lobby_button = Button.new()
	lobby_button.name = "BackToLobby"
	lobby_button.text = main.localize("BACK TO LOBBY")
	lobby_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lobby_button.add_theme_font_override("font", TITLE_FONT)
	lobby_button.pressed.connect(_request_lobby)
	lobby_button.gui_input.connect(func(event: InputEvent):
		if event is InputEventScreenTouch and event.pressed:
			lobby_button.accept_event()
			_request_lobby())
	_column.add_child(lobby_button)
	if main.has_signal("language_changed"):
		main.connect("language_changed", _refresh_language)
	get_viewport().size_changed.connect(_layout)
	_column.resized.connect(_center_content)
	_column.minimum_size_changed.connect(_center_content)
	_layout()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	lobby_button.grab_focus()
	_column.modulate.a = 0.0
	create_tween().tween_property(_column, "modulate:a", 1.0, 0.6)

func _refresh_language(_language: String = "") -> void:
	_eyebrow.text = _main.localize("Journey Complete").to_upper()
	_title.text = _main.localize("The Sevenfold Dawn" if _result == "good" else "The Eternal Eclipse")
	_summary.text = _main.localize("Together, you restored the balance of the seven moons." if _result == "good" else "The last moon is gone. The Moonblade's light fades into darkness.")
	_restored.text = _main.localize("Villagers restored: %d/%d") % [_totals.saved, _totals.total]
	lobby_button.text = _main.localize("BACK TO LOBBY")

func _label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", BODY_FONT)
	label.add_theme_color_override("font_color", color)
	_column.add_child(label)
	return label

func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var window := Vector2(get_window().size)
	var pixel_scale := minf(view.x / maxf(window.x, 1.0), view.y / maxf(window.y, 1.0))
	var compact := window.y < 500
	background.position = Vector2.ZERO
	background.size = view
	_column.add_theme_constant_override("separation", roundi((12.0 if compact else 20.0) * pixel_scale))
	_column.size.x = minf(660.0, window.x - 48.0) * pixel_scale
	_seal.custom_minimum_size.y = (44.0 if compact else 74.0) * pixel_scale
	_seal.queue_redraw()
	_eyebrow.add_theme_font_size_override("font_size", roundi(11.0 * pixel_scale))
	var title_size := 28.0 if window.x < 600 or compact else 40.0
	_title.add_theme_font_size_override("font_size", roundi(title_size * pixel_scale))
	_summary.add_theme_font_size_override("font_size", roundi((14.0 if compact else 16.0) * pixel_scale))
	_restored.add_theme_font_size_override("font_size", roundi(13.0 * pixel_scale))
	lobby_button.add_theme_font_size_override("font_size", roundi(13.0 * pixel_scale))
	lobby_button.custom_minimum_size.y = (46.0 if compact else 54.0) * pixel_scale
	lobby_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lobby_button.custom_minimum_size.x = minf(272.0, window.x - 64.0) * pixel_scale
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(_accent, 0.18 if state in ["hover", "pressed"] else 0.06)
		style.border_color = Color(_accent, 1.0 if state in ["hover", "focus"] else 0.65)
		style.set_border_width_all(maxi(1, roundi(pixel_scale)))
		style.set_corner_radius_all(roundi(4.0 * pixel_scale))
		style.content_margin_left = 20.0 * pixel_scale
		style.content_margin_right = 20.0 * pixel_scale
		if state == "focus":
			style.draw_center = false
		lobby_button.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		lobby_button.add_theme_color_override(state, _accent)
	_center_content.call_deferred()

func _center_content() -> void:
	var view := get_viewport().get_visible_rect().size
	_column.size.y = _column.get_combined_minimum_size().y
	_column.position = (view - _column.size) * 0.5

func _request_lobby() -> void:
	if _return_requested:
		return
	_return_requested = true
	lobby_button.disabled = true
	return_to_lobby.emit()
