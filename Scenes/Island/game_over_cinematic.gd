extends Node3D
## Runs while the campaign is paused; death remains a checkpoint event, not a save outcome.
signal finished

const DURATION := 29.0
const STAGE_ORIGIN := Vector3(0, -600, 0)
const MUSIC = preload("res://Assets/Audio/ending_over.mp3")
const DIALOGUE_FONT = preload("res://Assets/Fonts/Montserrat-SemiBold.ttf")
const UI_FONT = preload("res://Assets/Fonts/Montserrat-Regular.ttf")
const YELLOW := Color(1.0, 0.9, 0.18)

var elapsed := 0.0
var camera: Camera3D
var audio: AudioStreamPlayer
var blade_light: OmniLight3D
var blade_material: StandardMaterial3D
var isolated := false
var complete := false
var overlay: CanvasLayer
var _main: Node3D
var _player: CharacterBody3D
var _world_environment: WorldEnvironment
var _original_environment: Environment
var _environment: Environment
var _sky: ShaderMaterial
var _ambient_energy := 0.0
var _fog_color := Color.BLACK
var _lights: Array[Dictionary] = []
var _moons: Array[Dictionary] = []
var _previous_camera: Camera3D
var _camera_from := Transform3D.IDENTITY
var _player_from := Transform3D.IDENTITY
var _animation_mode: Node.ProcessMode
var _animation_player_mode: Node.ProcessMode
var _blade: MeshInstance3D
var _blade_override: Material
var _weapon_visible := false
var _back_visible := false
var _vfx_visible := false
var _rim: OmniLight3D
var _black: ColorRect
var _top: ColorRect
var _bottom: ColorRect
var _title: Label
var _caption: Label
var _skip: Button
var _caption_start := 0.0
var _caption_end := 7.0
var _caption_id := -1
var _layout_queued := false
var _stopped := false


func setup(main: Node3D) -> void:
	name = "GameOverCinematic"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_main = main
	_player = main.Player
	_previous_camera = get_viewport().get_camera_3d()
	_camera_from = _previous_camera.global_transform
	_player_from = _player.global_transform
	_animation_mode = _player.AnimTree.process_mode
	_animation_player_mode = _player.AnimPlayer.process_mode
	Engine.time_scale = 1.0
	for canvas in main.find_children("*", "CanvasLayer", true, false):
		canvas.hide()
	for sound in main.find_children("*", "AudioStreamPlayer", true, false):
		sound.stop()
	for sound in main.find_children("*", "AudioStreamPlayer3D", true, false):
		sound.stop()
	for light in main.find_children("*", "Light3D", true, false):
		_lights.append({"node": light, "energy": light.light_energy})
	for moon in main.get_node("MOONS").get_children():
		_moons.append({"node": moon, "transform": moon.transform, "visible": moon.visible})
	_world_environment = main.get_node("WorldEnvironment")
	_original_environment = _world_environment.environment
	_environment = _original_environment.duplicate()
	if _environment.sky != null:
		_environment.sky = _environment.sky.duplicate()
		_environment.sky.sky_material = _environment.sky.sky_material.duplicate()
		_sky = _environment.sky.sky_material as ShaderMaterial
	_world_environment.environment = _environment
	_ambient_energy = _environment.ambient_light_energy
	_fog_color = _environment.fog_light_color
	camera = Camera3D.new()
	camera.name = "DeathCamera"
	camera.near = 0.05
	camera.far = 1000.0
	add_child(camera)
	camera.global_transform = _camera_from
	camera.make_current()
	_prepare_kalaya()
	_build_overlay()
	audio = AudioStreamPlayer.new()
	audio.name = "EndingOverMusic"
	audio.stream = MUSIC.duplicate()
	audio.stream.loop = true
	audio.volume_db = -9.0
	add_child(audio)
	audio.play()
	advance(0.0)


func _prepare_kalaya() -> void:
	_player.GAME_STARTED = false
	_player.encounter_input_locked = true
	_player.velocity = Vector3.ZERO
	_player._reset_combo()
	_player.unSwim()
	_player.is_jumping = false
	_player.AnimTree.process_mode = Node.PROCESS_MODE_ALWAYS
	_player.AnimPlayer.process_mode = Node.PROCESS_MODE_ALWAYS
	for condition in ["isJump", "isRun", "isSwim", "isSwimming", "attack_1", "attack_2", "attack_3"]:
		_player.AnimTree.set("parameters/conditions/" + condition, false)
	_player.AnimTree.set("parameters/conditions/isIdle", true)
	var playback := _player.AnimTree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	playback.start("Player_Idle")
	_weapon_visible = _player.weapon_node.visible
	_back_visible = _player.weapon_back_node.visible
	_player.set_weapon_mode(true)
	_vfx_visible = _player.get_node("VFx").visible
	_player.get_node("VFx").hide()
	_blade = _player.weapon_node.get_node("Keris") as MeshInstance3D
	_blade_override = _blade.material_override
	blade_material = StandardMaterial3D.new()
	blade_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blade_material.emission_enabled = true
	blade_material.emission = Color(0.25, 0.8, 1.0)
	blade_material.emission_energy_multiplier = 4.0
	blade_material.albedo_color = Color(0.25, 0.8, 1.0)
	_blade.material_override = blade_material
	blade_light = OmniLight3D.new()
	blade_light.name = "LastMoonbladeLight"
	blade_light.light_color = Color(0.3, 0.7, 1.0)
	blade_light.omni_range = 5.0
	_blade.add_child(blade_light)
	blade_light.position = _blade.get_aabb().get_center()
	blade_light.scale = Vector3.ONE / _blade.global_basis.get_scale()
	_rim = OmniLight3D.new()
	_rim.light_color = Color(0.2, 0.3, 0.6)
	_rim.omni_range = 5.0
	_rim.light_energy = 0.0
	add_child(_rim)
	_rim.global_position = STAGE_ORIGIN + Vector3(0, 1.4, -1.5)


func _process(delta: float) -> void:
	advance(delta / maxf(Engine.time_scale, 0.001))


func advance(real_delta: float) -> void:
	if complete or _stopped:
		return
	elapsed = minf(DURATION, elapsed + maxf(real_delta, 0.0))
	_darken_world(smoothstep(0.0, 7.0, elapsed))
	if elapsed >= 9.0 and not isolated:
		_enter_blackness()
	_update_camera()
	var glow := 1.0 - smoothstep(22.0, 27.5, elapsed)
	var flicker := 1.0 + sin(elapsed * 19.0) * sin(elapsed * 7.0) * 0.06 * glow
	blade_light.light_energy = 3.5 * glow * flicker
	blade_material.emission_energy_multiplier = 4.0 * glow * flicker
	blade_material.albedo_color = Color.BLACK.lerp(Color(0.25, 0.8, 1.0), glow)
	_rim.light_energy = 0.7 * glow if isolated else 0.0
	if elapsed < 9.0:
		_black.color.a = smoothstep(7.0, 9.0, elapsed)
	elif elapsed < 11.0:
		_black.color.a = 1.0 - smoothstep(9.0, 11.0, elapsed)
	else:
		_black.color.a = smoothstep(27.5, DURATION, elapsed)
	_update_caption()
	_skip.disabled = elapsed < 1.5
	_skip.modulate.a = smoothstep(1.5, 2.0, elapsed) * (1.0 - smoothstep(26.5, 27.5, elapsed))
	_title.modulate.a = 1.0 - smoothstep(26.5, 27.5, elapsed)
	if elapsed >= DURATION:
		_finish()


func _darken_world(amount: float) -> void:
	for record in _lights:
		if is_instance_valid(record.node):
			record.node.light_energy = record.energy * (1.0 - amount)
	for record in _moons:
		var moon := record.node as Node3D
		moon.transform = record.transform
		moon.scale *= maxf(0.001, 1.0 - amount)
		moon.visible = record.visible and amount < 1.0
	_environment.ambient_light_energy = _ambient_energy * (1.0 - amount)
	_environment.fog_light_color = _fog_color.lerp(Color.BLACK, amount)
	if _sky != null:
		_sky.set_shader_parameter("eclipse_amount", amount)
		_sky.set_shader_parameter("lightning_flash", 0.0)


func _enter_blackness() -> void:
	isolated = true
	_player.global_position = STAGE_ORIGIN
	_player.look_at(STAGE_ORIGIN + Vector3.BACK, Vector3.UP, true)
	camera.far = 40.0
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color.BLACK
	_environment.sky = null
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color.BLACK
	_environment.ambient_light_energy = 0.0
	_environment.fog_enabled = false
	_environment.volumetric_fog_enabled = false


func _update_camera() -> void:
	var position: Vector3
	var focus: Vector3
	if not isolated:
		var weight := smoothstep(0.0, 7.0, elapsed)
		position = _camera_from.origin.lerp(_player_from.origin + Vector3(5, 5.5, 8), weight)
		focus = (_camera_from.origin - _camera_from.basis.z * 6.0).lerp(_player_from.origin + Vector3.UP * 0.8, weight)
		camera.fov = lerpf(_previous_camera.fov, 58.0, weight)
	elif elapsed < 16.0:
		var weight := smoothstep(9.0, 16.0, elapsed)
		position = STAGE_ORIGIN + Vector3(3.4, 2.0, 5.8).lerp(Vector3(2.1, 1.4, 3.6), weight)
		focus = STAGE_ORIGIN + Vector3.UP * 0.8
		camera.fov = 50.0
	elif elapsed < 22.0:
		var weight := smoothstep(16.0, 22.0, elapsed)
		position = STAGE_ORIGIN + Vector3(2.1, 1.4, 3.6).lerp(Vector3(1.2, 1.1, 2.8), weight)
		focus = STAGE_ORIGIN + Vector3.UP * 0.8
		camera.fov = 50.0
	else:
		var weight := smoothstep(22.0, 28.0, elapsed)
		position = STAGE_ORIGIN + Vector3(1.2, 1.1, 2.8).lerp(Vector3(0.6, 1.4, 4.8), weight)
		focus = STAGE_ORIGIN + Vector3.UP * 0.8
		camera.fov = lerpf(50.0, 56.0, weight)
	camera.global_position = position
	camera.look_at(focus)


func _update_caption() -> void:
	var index := 0 if elapsed < 7.0 else (1 if elapsed < 16.0 else (2 if elapsed < 22.0 else 3))
	if index != _caption_id:
		_caption_id = index
		var texts := ["The last light slips away.", "The world sinks into an endless abyss.", "Kalaya stands alone in the darkness.", "The Moonblade's light fades... forever."]
		_caption.text = _main.localize(texts[index])
		_caption_start = [0.0, 10.0, 16.0, 22.0][index]
		_caption_end = [7.0, 16.0, 22.0, 27.5][index]
		_queue_layout()
	_caption.modulate.a = smoothstep(_caption_start, _caption_start + 0.5, elapsed) * (1.0 - smoothstep(_caption_end - 0.4, _caption_end, elapsed))


func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 1000
	add_child(overlay)
	var frame := Control.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(frame)
	_black = _rect(frame)
	_black.color.a = 0.0
	_top = _rect(frame)
	_bottom = _rect(frame)
	_title = _label(frame, UI_FONT)
	_title.text = _main.localize("The Last Light").to_upper()
	_caption = _label(frame, DIALOGUE_FONT)
	_caption.minimum_size_changed.connect(_queue_layout)
	_skip = Button.new()
	_skip.text = _main.localize("Skip Cinematic")
	_skip.add_theme_font_override("font", UI_FONT)
	_skip.pressed.connect(_request_skip)
	frame.add_child(_skip)
	_main.language_changed.connect(_refresh_language)
	get_viewport().size_changed.connect(_queue_layout)
	_queue_layout()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _refresh_language(_language: String = "") -> void:
	_title.text = _main.localize("The Last Light").to_upper()
	_skip.text = _main.localize("Skip Cinematic")
	_caption_id = -1
	_update_caption()


func _rect(parent: Control) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color.BLACK
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


func _label(parent: Control, font: Font) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_color_override("font_color", YELLOW)
	parent.add_child(label)
	return label


func _queue_layout() -> void:
	if not _stopped and is_inside_tree() and not _layout_queued:
		_layout_queued = true
		_layout.call_deferred()


func _layout() -> void:
	_layout_queued = false
	if _stopped or not is_inside_tree():
		return
	var view := get_viewport().get_visible_rect().size
	var window := Vector2(get_window().size)
	var scale_factor := minf(view.x / maxf(window.x, 1.0), view.y / maxf(window.y, 1.0))
	var padding := 12.0 * scale_factor
	_black.size = view
	_top.size = Vector2(view.x, maxf(view.y * 0.105, 44.0 * scale_factor))
	_title.add_theme_font_size_override("font_size", maxi(1, roundi(12.0 * scale_factor)))
	_title.position = Vector2(24.0 * scale_factor, 0)
	_title.size = Vector2(view.x - 48.0 * scale_factor, _top.size.y)
	_caption.add_theme_font_size_override("font_size", maxi(1, roundi((22.0 if window.x < 600 else 28.0) * scale_factor)))
	_caption.add_theme_constant_override("line_spacing", roundi(4.0 * scale_factor))
	_caption.position.x = 24.0 * scale_factor
	_caption.size.x = view.x - 48.0 * scale_factor
	var height := maxf(view.y * 0.105, _caption.get_minimum_size().y + padding * 2.0)
	_bottom.position = Vector2(0, view.y - height)
	_bottom.size = Vector2(view.x, height)
	_caption.position.y = view.y - height + padding
	_caption.size.y = height - padding * 2.0
	_skip.position = Vector2(view.x - 168.0 * scale_factor, _top.size.y + 10.0 * scale_factor)
	_skip.size = Vector2(156, 46) * scale_factor
	_skip.add_theme_font_size_override("font_size", maxi(1, roundi(12.0 * scale_factor)))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_request_skip()


func _request_skip() -> void:
	if elapsed >= 1.5:
		advance(DURATION - elapsed)


func _finish() -> void:
	if complete:
		return
	complete = true
	overlay.hide()
	audio.volume_db = -16.0
	set_process(false)
	set_process_unhandled_input(false)
	finished.emit()


func _exit_tree() -> void:
	_stopped = true
	if is_instance_valid(audio):
		audio.stop()
	if is_instance_valid(_world_environment):
		_world_environment.environment = _original_environment
	for record in _lights:
		if is_instance_valid(record.node):
			record.node.light_energy = record.energy
	for record in _moons:
		if is_instance_valid(record.node):
			record.node.transform = record.transform
			record.node.visible = record.visible
	if is_instance_valid(_player):
		_player.global_transform = _player_from
		_player.AnimTree.process_mode = _animation_mode
		_player.AnimPlayer.process_mode = _animation_player_mode
		_player.weapon_node.visible = _weapon_visible
		_player.weapon_back_node.visible = _back_visible
		_player.get_node("VFx").visible = _vfx_visible
	if is_instance_valid(_blade):
		_blade.material_override = _blade_override
	if is_instance_valid(blade_light):
		blade_light.queue_free()
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()
