extends CanvasLayer
## A portrait-friendly vertical roll; the encounter owns music across this canvas.
signal finished

const FONT = preload("res://Assets/Fonts/Montserrat-Regular.ttf")
const TITLE_FONT = preload("res://Assets/Fonts/Montserrat-SemiBold.ttf")
const SCROLL_PIXELS_PER_SECOND := 42.0
const SECTIONS := [
	["KALAYA", "TAGAPAGBANTAY NG PITONG BUWAN"],
	["A GAME BY", "Renzy Iglesias\nKen Balase\nAllain Christopher Ferrer\nYori Singson"],
	["GAME DESIGN & DEVELOPMENT", "Lead Developer & Programmer\nRenzy A. Iglesias\n\nGame Engine\nGodot Engine\n\nPlatform\nMobile"],
	["PUBLISHING & DISTRIBUTION", "Official Release Platform\nPublished on itch.io"],
	["ART & CREATIVE DIRECTION", "Environment & Visual Design\nRenzy A. Iglesias\n\n3D Art & Assets\nCustom & Open-Source Low-Poly Community Assets\n\nUI / UX Design\nRenzy A. Iglesias"],
	["STORY & LORE", "Script & Dialogue\nRenzy A. Iglesias\n\nLore & Cultural Inspiration\nBased on Philippine Mythology\nThe Legend of Bakunawa and the Seven Moons\n\nLocalization (English & Tagalog)\nRenzy A. Iglesias"],
	["SPECIAL THANKS", "Alpha & Beta Testers\n\nYori Singson\nKen Balase\nAllain Christopher Ferrer\nJohn Mark Goite\nMc Dave Sullera\nRod Anthony Uy\nGlenn Ildefonso\nCarl Artajo\nDan Tapic\nBen Alfred Vergara\nAndrew Gonzales\nJeth Bucayan\nDon Charlie Quintana\nMel Joseph Ander\nJoshua Jomaoas\nMark Consellado\nTheodore Paraz"],
	["COMMUNITY SUPPORT", "itch.io Developer Community\nGodot Engine Community\nLocal Folklore & Cultural References"],
	["THANK YOU FOR PLAYING!", "Mabuhay ang Sining at Kultura ng Pilipinas!"],
]

var background: ColorRect
var column: VBoxContainer
var continue_button: Button
var elapsed := 0.0
var duration := 0.0
var _roll_seconds := 0.0
var _scale_factor := 1.0
var _done := false
var _headings: Array[Label] = []
var _bodies: Array[Label] = []
var _main: Node


func setup(main: Node) -> void:
	_main = main
	name = "EndingCredits"
	layer = 2000
	background = ColorRect.new()
	background.color = Color.BLACK
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	background.clip_contents = true
	add_child(background)
	column = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_child(column)
	for section in SECTIONS:
		var heading := _label(main.localize(section[0]), true)
		_headings.append(heading)
		var body := _label(_localize_lines(section[1]), false)
		_bodies.append(body)
		var spacer := Control.new()
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(spacer)
	continue_button = Button.new()
	continue_button.name = "Continue"
	continue_button.text = main.localize("Continue")
	continue_button.add_theme_font_override("font", FONT)
	continue_button.pressed.connect(_finish)
	background.add_child(continue_button)
	if main.has_signal("language_changed"):
		main.connect("language_changed", _refresh_language)
	get_viewport().size_changed.connect(_layout)
	column.minimum_size_changed.connect(_reflow)
	_layout()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _localize_lines(text: String) -> String:
	var lines := PackedStringArray()
	for line in text.split("\n"):
		lines.append(_main.localize(line))
	return "\n".join(lines)


func _refresh_language(_language: String = "") -> void:
	for index in range(SECTIONS.size()):
		_headings[index].text = _main.localize(SECTIONS[index][0])
		_bodies[index].text = _localize_lines(SECTIONS[index][1])
	continue_button.text = _main.localize("Continue")


func _label(text: String, heading: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", TITLE_FONT if heading else FONT)
	label.add_theme_color_override("font_color", Color(0.94, 0.78, 0.48) if heading else Color(0.88, 0.88, 0.9))
	column.add_child(label)
	return label


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var window := Vector2(get_window().size)
	_scale_factor = minf(view.x / maxf(window.x, 1.0), view.y / maxf(window.y, 1.0))
	background.size = view
	column.size.x = minf(580.0, window.x - 48.0) * _scale_factor
	column.position.x = (view.x - column.size.x) * 0.5
	column.add_theme_constant_override("separation", roundi(18.0 * _scale_factor))
	for label in _headings:
		label.add_theme_font_size_override("font_size", roundi((17.0 if window.x < 600 else 22.0) * _scale_factor))
	for label in _bodies:
		label.add_theme_font_size_override("font_size", roundi(16.0 * _scale_factor))
	for spacer in column.get_children():
		if spacer is not Label:
			spacer.custom_minimum_size.y = 56.0 * _scale_factor
	continue_button.position = Vector2(view.x - 144.0 * _scale_factor, 12.0 * _scale_factor)
	continue_button.size = Vector2(132, 46) * _scale_factor
	continue_button.add_theme_font_size_override("font_size", roundi(12.0 * _scale_factor))
	_reflow.call_deferred()


func _reflow() -> void:
	column.size.y = column.get_combined_minimum_size().y
	var view := get_viewport().get_visible_rect().size
	var last_heading := _headings[-1]
	var final_center := last_heading.position.y + (_bodies[-1].get_rect().end.y - last_heading.position.y) * 0.5
	_roll_seconds = (view.y * 0.5 + final_center) / (SCROLL_PIXELS_PER_SECOND * _scale_factor)
	duration = _roll_seconds + 4.0
	_position_roll()


func advance(real_delta: float) -> void:
	if _done:
		return
	elapsed += real_delta
	_position_roll()
	continue_button.disabled = elapsed < 1.5
	continue_button.modulate.a = smoothstep(1.5, 2.5, elapsed)
	if duration > 0.0 and elapsed >= duration:
		_finish()


func _position_roll() -> void:
	var view := get_viewport().get_visible_rect().size
	# End with the thank-you card centered, then hold it before the results.
	var last_heading := _headings[-1]
	var final_center := last_heading.position.y + (_bodies[-1].get_rect().end.y - last_heading.position.y) * 0.5
	var destination := view.y * 0.5 - final_center
	column.position.y = maxf(destination, view.y - elapsed * SCROLL_PIXELS_PER_SECOND * _scale_factor)


func _unhandled_input(event: InputEvent) -> void:
	if elapsed >= 1.5 and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done or elapsed < 1.5:
		return
	_done = true
	finished.emit()
