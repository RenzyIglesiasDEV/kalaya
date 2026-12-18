extends Control
## One target at a time, with an editable deadline and optional strict beat window.
signal completed
signal missed
signal target_hit(beat: int)
const HIT_RIPPLE = preload("res://Scenes/UI/gong_ripple.gd")
const DEFAULT_GONG = preload("res://Assets/Audio/play.mp3")

const TARGET_COUNT := 5
var target_seconds := 10.0
var require_on_beat := false
var hit_window := 0.22
var active := false
var beat_index := 0
var elapsed := 0.0
var _gap := 0.0
var _target_visible := false
var _positions: Array[Vector2] = []
var _target: Button
var _instruction: Label
var _status: Label
var _main: Node
var _hit_audio: AudioStreamPlayer
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

func setup(main: Node, gong_sound: AudioStream = null) -> void:
	_main = main
	_hit_audio = AudioStreamPlayer.new()
	_hit_audio.name = "RhythmGongAudio"
	_hit_audio.stream = gong_sound if gong_sound != null else DEFAULT_GONG
	_hit_audio.max_polyphony = TARGET_COUNT
	_hit_audio.volume_db = -8.0
	add_child(_hit_audio)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_instruction = Label.new()
	_instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_instruction.add_theme_font_size_override("font_size", 18)
	_instruction.add_theme_color_override("font_color", Color(1, 0.87, 0.5))
	_instruction.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_instruction)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)
	_target = Button.new()
	_target.name = "BeatTarget"
	_target.focus_mode = Control.FOCUS_NONE
	_target.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_target.add_theme_font_size_override("font_size", 24)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.1, 0.08, 0.16, 0.96)
		style.border_color = Color(0.95, 0.73, 0.32)
		style.set_border_width_all(3)
		style.set_corner_radius_all(40)
		_target.add_theme_stylebox_override(state, style)
	_target.pressed.connect(press_target)
	_target.gui_input.connect(_target_input)
	add_child(_target)
	get_viewport().size_changed.connect(_layout)
	cancel()

func start_round(seconds: float = 10.0, strict: bool = false, window: float = 0.22) -> void:
	target_seconds = maxf(0.25, seconds)
	require_on_beat = strict
	hit_window = maxf(0.05, window)
	if not active:
		_previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	beat_index = 0
	active = true
	_positions.assign([Vector2(0.28, 0.43), Vector2(0.7, 0.5), Vector2(0.45, 0.64), Vector2(0.68, 0.35), Vector2(0.34, 0.56)])
	_positions.shuffle()
	_instruction.text = _main.localize("Follow the gong! Tap when the ring meets the rim." if require_on_beat else "Tap each target before its timer runs out!")
	visible = true
	_spawn_target()

func cancel() -> void:
	if active:
		Input.mouse_mode = _previous_mouse_mode
	active = false
	_target_visible = false
	visible = false
	if is_instance_valid(_target):
		_target.hide()
	queue_redraw()

func _target_input(event: InputEvent) -> void:
	# Direct touch works even on devices with mouse emulation disabled.
	if event is InputEventScreenTouch and event.pressed:
		_target.accept_event()
		press_target()

func _exit_tree() -> void:
	if active:
		Input.mouse_mode = _previous_mouse_mode

func _spawn_target() -> void:
	elapsed = 0.0
	_gap = 0.0
	_target_visible = true
	_target.text = str(beat_index + 1)
	_target.show()
	_target.modulate = Color.WHITE
	_update_status()
	_layout()

func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	view /= get_parent().scale.x
	_instruction.position = Vector2(16, 206 if view.x < 600 else 132)
	_instruction.size = Vector2(view.x - 32, 48)
	_instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_instruction.add_theme_font_size_override("font_size", 14 if view.x < 600 else 18)
	_status.position = _instruction.position + Vector2(0, 50)
	_status.size = Vector2(view.x - 32, 24)
	if _positions.is_empty() or beat_index >= _positions.size():
		return
	var diameter := 64.0 if view.x < 600 else 76.0
	var center := _positions[beat_index] * view
	center.y = clampf(center.y, 320 if view.x < 600 else 220, view.y - 160)
	center.x = clampf(center.x, diameter, view.x - diameter)
	_target.position = center - Vector2.ONE * diameter * 0.5
	_target.size = Vector2.ONE * diameter
	queue_redraw()

func _process(delta: float) -> void:
	if not active:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not _target_visible:
		_gap -= delta
		if _gap <= 0.0:
			_spawn_target()
		return
	elapsed += delta
	var on_beat := require_on_beat and absf(elapsed - target_seconds) <= hit_window
	_target.modulate = Color(0.55, 1, 0.9) if on_beat else Color.WHITE
	_update_status()
	if elapsed > target_seconds + (hit_window if require_on_beat else 0.0):
		_fail()
	queue_redraw()

func press_target() -> void:
	if not active or not _target_visible:
		return
	if (require_on_beat and absf(elapsed - target_seconds) > hit_window) or (not require_on_beat and elapsed > target_seconds):
		_fail()
		return
	var ripple := HIT_RIPPLE.new()
	get_parent().add_child(ripple)
	ripple.setup(_target.position + _target.size * 0.5, _target.size.x * 0.5)
	_hit_audio.play()
	target_hit.emit(beat_index + 1)
	beat_index += 1
	_target.hide()
	_target_visible = false
	if beat_index == TARGET_COUNT:
		cancel()
		completed.emit()
	else:
		_gap = 0.18 + (beat_index % 3) * 0.08
		_status.text = "%d / %d" % [beat_index, TARGET_COUNT]

func _update_status() -> void:
	_status.text = "%d / %d   ·   %.1f s" % [beat_index, TARGET_COUNT, maxf(0.0, target_seconds - elapsed)]

func _fail() -> void:
	cancel()
	missed.emit()

func _draw() -> void:
	if not active or not _target_visible:
		return
	var progress := clampf(elapsed / target_seconds, 0.0, 1.0)
	var center := _target.position + _target.size * 0.5
	var radius := _target.size.x * 0.5 + (1.0 - progress) * 42.0
	var on_beat := require_on_beat and absf(elapsed - target_seconds) <= hit_window
	draw_arc(center, radius, 0, TAU, 64, Color(0.5, 1, 0.85) if on_beat else Color(1, 0.8, 0.4), 3.0, true)
