extends CanvasLayer

const NOISE_METER = preload("res://Scenes/Island/bakunawa_noise_meter.gd")
const GOLD := Color(0.94, 0.74, 0.4)
var health_panel: PanelContainer
var community_panel: PanelContainer
var noise_panel: PanelContainer
var hint_panel: PanelContainer
var health_bar: ProgressBar
var health_value: Label
var noise_meter: Control
var hint: Label
var phase_label: Label
var restoration_label: Label
var noise_label: Label
var rally_button: Button
var _main: Node
var _enabled := false
var _community := false
var _stagger := false
var _community_heading: Label

func setup(main: Node) -> void:
	_main = main
	layer = 30
	health_panel = _panel("BakunawaHealth", Color(0.64, 0.25, 0.31))
	var health := _column(health_panel)
	var heading := HBoxContainer.new()
	health.add_child(heading)
	var title := _label("◆  BAKUNAWA", 20, Color(1, 0.86, 0.83))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	health_value = _label("100%", 14, Color(1, 0.67, 0.66))
	heading.add_child(health_value)
	health_bar = _bar(health, Color(0.83, 0.16, 0.27), 14)
	phase_label = _label("", 12, Color(0.83, 0.76, 0.8))
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health.add_child(phase_label)
	community_panel = _panel("SavedCommunity", Color(0.48, 0.43, 0.3))
	var community := _column(community_panel)
	_community_heading = _label("", 11, GOLD)
	community.add_child(_community_heading)
	restoration_label = _label("", 12, Color(0.88, 0.89, 0.82))
	restoration_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	community.add_child(restoration_label)
	noise_panel = _panel("GongNoise", Color(0.67, 0.48, 0.2))
	var noise := _column(noise_panel)
	noise_label = _label("", 13, GOLD)
	noise.add_child(noise_label)
	noise_meter = NOISE_METER.new()
	noise_meter.custom_minimum_size = Vector2(180, 64)
	noise.add_child(noise_meter)
	rally_button = Button.new()
	rally_button.text = _main.localize("Strike Gong [R]")
	rally_button.add_theme_font_size_override("font_size", 13)
	rally_button.custom_minimum_size.y = 28
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := _style(Color(0.26, 0.18, 0.09) if state != "disabled" else Color(0.11, 0.11, 0.13), Color(0.65, 0.47, 0.2))
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		rally_button.add_theme_stylebox_override(state, style)
	rally_button.add_theme_color_override("font_color", GOLD)
	rally_button.add_theme_color_override("font_disabled_color", Color(0.54, 0.5, 0.43))
	noise.add_child(rally_button)
	hint_panel = _panel("EncounterHint", Color(0.36, 0.32, 0.44))
	var instructions := _column(hint_panel)
	hint = _label("", 14, Color(0.94, 0.92, 0.88))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instructions.add_child(hint)
	get_viewport().size_changed.connect(layout)
	layout()
	_refresh_visibility()

func set_fight_visible(active: bool) -> void:
	_enabled = active
	_refresh_visibility()

func set_phase(community: bool, stagger: bool) -> void:
	_community = community
	_stagger = stagger
	_community_heading.text = _main.localize("The Community").to_upper()
	rally_button.text = _main.localize("Strike Gong [R]")
	_refresh_visibility()

func _refresh_visibility() -> void:
	health_panel.visible = _enabled
	community_panel.visible = _enabled
	noise_panel.visible = _enabled and _community
	hint_panel.visible = _enabled
	rally_button.visible = not _stagger
	layout()

func layout() -> void:
	var view := get_viewport().get_visible_rect().size
	# Keep touch targets and text at their intended pixel size under canvas stretch.
	var window_size := Vector2(get_window().size)
	var ui_scale := minf(view.x / maxf(window_size.x, 1.0), view.y / maxf(window_size.y, 1.0))
	scale = Vector2.ONE * ui_scale
	view /= ui_scale
	if view.x >= 900:
		var width := minf(520.0, view.x - 560.0)
		_place(health_panel, Rect2((view.x - width) * 0.5, 20, width, 88))
		_place(community_panel, Rect2(view.x - 216, 20, 200, 68))
		_place(noise_panel, Rect2(16, view.y - 186, 280, 170))
		var hint_width := minf(400.0, view.x - 620.0)
		_place(hint_panel, Rect2(316, view.y - 84, hint_width, 68))
	elif view.x >= 600:
		if view.y < 500:
			_place(health_panel, Rect2(286, 16, view.x - 302, 88))
			_place(community_panel, Rect2(view.x - 216, 116, 200, 66))
		else:
			_place(health_panel, Rect2((view.x - 420) * 0.5, 152, 420, 88))
			_place(community_panel, Rect2(view.x - 216, 20, 200, 68))
		_place(noise_panel, Rect2(16, view.y - 178, 236, 162))
		_place(hint_panel, Rect2(268, view.y - 116, view.x - 284, 100))
	else:
		_place(health_panel, Rect2(16, 116, view.x - 32, 88))
		_place(community_panel, Rect2(16, 216, view.x - 32, 54))
		_place(noise_panel, Rect2(16, 302, view.x - 32, 128))
		_place(hint_panel, Rect2(16, 442, view.x - 32, 98))
	noise_meter.custom_minimum_size.y = 48 if view.x < 600 else 64
	hint.add_theme_font_size_override("font_size", 12 if view.x < 900 else 14)

func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size

func _panel(node_name: String, border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(Color(0.045, 0.038, 0.063, 0.92), border))
	add_child(panel)
	return panel

func _style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _column(parent: Node) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 5)
	parent.add_child(column)
	return column

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _bar(parent: Node, color: Color, height: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = height
	bar.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.015, 0.013, 0.025)
	track.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	return bar
