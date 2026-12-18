extends Node3D
## The encounter advances this director in real seconds, including the slow-motion release.
signal skip_requested

const DURATION := 30.0
const MOON_RETURN_TIME := 3.0
const ISLAND_TOUR_TIME := 8.0
const ISLAND_SHOT_SECONDS := 2.5
const VILLAGER = preload("res://Scenes/Character/CorruptedVillager.tscn")
const FONT = preload("res://Assets/Fonts/Montserrat-Regular.ttf")
const DIALOGUE_FONT = preload("res://Assets/Fonts/Montserrat-SemiBold.ttf")
const DIALOGUE_COLOR := Color(1.0, 0.9, 0.18)

var camera: Camera3D
var overlay: CanvasLayer
var communities: Array[Node3D] = []
var shots: Array[Dictionary] = []
var shot_index := -1
var elapsed := 0.0
var _shot_time := 0.0
var _camera_tween: Tween
var _main: Node3D
var _encounter: Node3D
var _previous_camera: Camera3D
var _previous_mouse_mode: Input.MouseMode
var _actors: Array[Dictionary] = []
var _caption: Label
var _chapter: Label
var _skip: Button
var _shade: ColorRect
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _frame: Control
var _moon_origin := Vector3.ZERO
var _dawn_started := false
var _stopped := false
var _wave_speed_start := 0.2
var _water_scale := Vector3.ONE
var _occluders: Array[MeshInstance3D] = []
var _hidden_meshes: Array[Node3D] = []
var _previous_occlusion_culling := false
var _stones_visible := false
var _caption_layout_queued := false


func start(main: Node3D, encounter: Node3D) -> void:
	name = "SevenfoldDawnCinematic"
	_main = main
	_encounter = encounter
	_previous_camera = get_viewport().get_camera_3d()
	_previous_mouse_mode = Input.mouse_mode
	_previous_occlusion_culling = get_viewport().use_occlusion_culling
	get_viewport().use_occlusion_culling = false
	_stones_visible = encounter.get_node("FloatingStones").visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Freeze combat actors before making the presentation-only villagers. Their
	# deferred registration sees is_converted, so the rescue ledger stays intact.
	for actor in main.find_children("*", "CharacterBody3D", true, false):
		if actor == main.Player:
			continue
		_actors.append({"node": actor, "mode": actor.process_mode, "visible": actor.visible})
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		if actor is Monster or actor is Fisherman:
			actor.hide()
	_prepare_communities()
	camera = Camera3D.new()
	camera.name = "EndingCamera"
	camera.near = 0.1
	camera.far = 2000.0
	add_child(camera)
	camera.make_current()
	_moon_origin = encounter._dragon.get_mouth_position()
	_moon_origin.y = maxf(_moon_origin.y, encounter._death_water_y + 2.0)
	if main.water_material != null:
		_wave_speed_start = float(main.water_material.get_shader_parameter("wave_speed"))
	_water_scale = main.water_mesh.scale
	main.water_mesh.scale *= Vector3(10, 1, 10)
	_collect_occluders()
	_build_overlay()
	_build_shots()
	_start_shot(0)
	_update_world()


func _prepare_communities() -> void:
	for index in range(1, 7):
		var island := _main.get_node("Island_%d" % index) as Node3D
		var spots := _community_spots(island, index)
		var center := Vector3.ZERO
		for spot in spots:
			center += spot / spots.size()
		var community := Node3D.new()
		community.name = "RestoredIsland%d" % index
		add_child(community)
		community.global_position = center
		communities.append(community)
		for person in range(4):
			var spot := spots[person]
			var villager := VILLAGER.instantiate() as Monster
			villager.name = "RestoredVillager%d" % (person + 1)
			villager.isReady = false
			community.add_child(villager)
			villager.global_position = spot
			villager.restore_as_ally(spot)
			villager.add_to_group("ending_villagers")
			villager.collision_mask = 0
			villager.get_node("Area3D").set_deferred("monitoring", false)
			villager.set_physics_process(false)
			villager.anim_tree.speed_scale = 0.85 + person * 0.08
			villager._play_animation("Idle", true)
			villager.anim_tree.advance(person * 0.31)
			villager.look_at(spot + Vector3(0.3, 0, 1.0), Vector3.UP, true)


func _community_spots(island: Node3D, index: int) -> Array[Vector3]:
	var marker := island.get_node("Island_%d_Target" % index) as Node3D
	# Check a compact formation on visible terrain. Checkpoint markers can sit
	# on invisible barriers, roofs, or the edge of the island.
	for x in [0.0, -2.0, 2.0, -4.0, 4.0, -6.0, 6.0]:
		for z in [0.0, -2.0, 2.0, -4.0, 4.0, -6.0, 6.0]:
			var center := Vector3(island.global_position.x + x, marker.global_position.y, island.global_position.z + z)
			var spots: Array[Vector3] = []
			for person in range(4):
				var offset := Vector3((person % 2) * 1.25 - 0.625, 0, floorf(person / 2.0) * 1.2 - 0.6)
				var spot := _ground_on_island(island, center + offset)
				if not spot.is_finite():
					break
				spots.append(spot)
			if spots.size() == 4:
				return spots
	push_error("No clear ending formation on %s" % island.name)
	return [marker.global_position, marker.global_position, marker.global_position, marker.global_position]


func _ground_on_island(island: Node3D, point: Vector3) -> Vector3:
	var terrain := island.get_node_or_null("Island_3/StaticBody3D") as CollisionObject3D
	if terrain == null:
		terrain = island.get_node_or_null("Island_2/StaticBody3D") as CollisionObject3D
	if terrain == null:
		terrain = island.get_node("Area3D") as CollisionObject3D
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3.0, point + Vector3.DOWN * 30.0, 1)
	var barrier := island.get_node_or_null("Barrier") as CollisionObject3D
	if barrier != null:
		ray.exclude = [barrier.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.collider == terrain and hit.normal.y > 0.85:
		return hit.position + Vector3.UP * 0.04
	return Vector3.INF


func _build_shots() -> void:
	var shore: Vector3 = _encounter._safe_ground
	var forward: Vector3 = _encounter._forward
	var side: Vector3 = _encounter._side
	var fall_target := Vector3(_moon_origin.x, _encounter._death_water_y + 1.0, _moon_origin.z)
	var fall_camera := shore + side * 12.0 + forward * 16.0 + Vector3.UP * 10.0
	_add_shot(3.0, _previous_camera.global_position, fall_camera,
		_previous_camera.global_position - _previous_camera.global_basis.z * 8.0, fall_target,
		_previous_camera.fov, 57.0, "The Abyss Falls Silent", "At last, the darkness loosens its hold.")
	var moon_bounds := AABB(_main.get_node("MOONS/Moon_7").global_position, Vector3.ZERO)
	for index in range(1, 7):
		var moon := _main.get_node("MOONS/Moon_%d" % index) as Node3D
		var destination: Vector3 = moon.get_parent().to_global(_encounter._moon_transforms[index - 1].origin)
		moon_bounds = moon_bounds.expand(destination)
	var sky_center := moon_bounds.get_center()
	# View from beyond Moon 7, facing all seven authored sky positions. The
	# previous shore-side angle left the surviving moon behind the camera.
	_add_shot(5.0, sky_center + Vector3(48, -22, -275), sky_center + Vector3(40, -14, -260),
		sky_center, sky_center,
		65.0, 74.0, "The Seven Moons Return", "The storm breaks. The light finds its way home.")
	for index in range(6):
		var focus := communities[index].global_position + Vector3.UP * 0.9
		var direction := _island_camera_direction(focus, index)
		_add_shot(ISLAND_SHOT_SECONDS, focus + direction * 16.0 + Vector3.UP * 7.0,
			focus + direction.rotated(Vector3.UP, 0.24) * 8.5 + Vector3.UP * 3.2,
			focus + Vector3.UP * 0.6, focus, 57.0, 49.0,
			"Island %d — Life Returns" % (index + 1), "Those you restored begin again.")
	var hero := shore + Vector3.UP * 0.08
	var hero_look := hero + Vector3.UP * 1.3
	var hero_from := hero + forward * 7.0 + side * 3.5 + Vector3.UP * 3.0
	var hero_to := hero + forward * 25.0 + side * 11.0 + Vector3.UP * 13.0
	_add_shot(5.5, hero_from, hero_to, hero_look, hero_look + Vector3.UP * 8.0,
		49.0, 64.0, "The Sevenfold Dawn", "Together, you restored the balance of the seven moons.")
	_add_shot(1.5, hero_to, hero_to, hero_look + Vector3.UP * 8.0, hero_look + Vector3.UP * 8.0,
		64.0, 64.0, "The Sevenfold Dawn", "Together, you restored the balance of the seven moons.")


func _add_shot(seconds: float, from: Vector3, to: Vector3, look_from: Vector3, look_to: Vector3,
		fov_from: float, fov_to: float, title: String, caption: String) -> void:
	shots.append({"duration": seconds, "from": from, "to": to, "look_from": look_from,
		"look_to": look_to, "fov_from": fov_from, "fov_to": fov_to, "title": title, "caption": caption})


func _island_camera_direction(focus: Vector3, index: int) -> Vector3:
	var initial := Vector3(0.5 if index % 2 == 0 else -0.5, 0, 1).normalized()
	var best := initial
	var best_score := INF
	for angle in range(8):
		var direction := initial.rotated(Vector3.UP, angle * PI / 4.0)
		var score := 0.0
		for distance in [8.5, 12.0, 16.0]:
			var position: Vector3 = focus + direction * distance + Vector3.UP * lerpf(3.2, 7.0, (distance - 8.5) / 7.5)
			for mesh in _occluders:
				var bounds: AABB = mesh.global_transform * mesh.get_aabb()
				if bounds.grow(1.5).has_point(position):
					score += 10.0
				for offset in [Vector3.ZERO, Vector3.UP, Vector3.LEFT, Vector3.RIGHT]:
					var target: Vector3 = focus + offset
					if bounds.intersects_segment(position, target.move_toward(position, 1.0)) != null:
						score += 1.0
		if score < best_score:
			best = direction
			best_score = score
		if is_zero_approx(score):
			break
	return best


func _start_shot(index: int) -> void:
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	shot_index = index
	_shot_time = 0.0
	var shot := shots[index]
	_clear_camera_view(shot)
	if index == 8:
		# Bring Kalaya safely back from the strike platform for the closing crane.
		_main.Player.global_position = _encounter._safe_ground + Vector3.UP * 0.08
		_main.Player.unSwim()
		_main.Player._reset_combo()
		_main.Player._update_animations(Vector3.ZERO)
		_main.Player.look_at(_main.Player.global_position + _encounter._forward, Vector3.UP, true)
	_refresh_language()
	_queue_caption_layout()
	_pose_camera(0.0)
	_camera_tween = create_tween()
	_camera_tween.tween_method(_pose_camera, 0.0, 1.0, shot.duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_camera_tween.pause()


func _collect_occluders() -> void:
	for mesh in _main.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or str(mesh.name).begins_with("Island") or mesh == _main.water_mesh:
			continue
		var ancestor := mesh.get_parent()
		var scenery := true
		var on_island := false
		while ancestor != null and ancestor != _main:
			if ancestor is CharacterBody3D or ancestor == _main.get_node("MOONS"):
				scenery = false
				break
			if ancestor.get_parent() == _main and str(ancestor.name).begins_with("Island_"):
				on_island = true
			ancestor = ancestor.get_parent()
		if scenery and on_island:
			_occluders.append(mesh)


func _restore_camera_view() -> void:
	for mesh in _hidden_meshes:
		if is_instance_valid(mesh):
			mesh.show()
	_hidden_meshes.clear()


func _clear_camera_view(shot: Dictionary) -> void:
	_restore_camera_view()
	# Palm canopies have no collision. Check visible bounds along the entire
	# camera move so leaves and roofs cannot cover the people being framed.
	for mesh in _occluders:
		if not is_instance_valid(mesh) or not mesh.is_visible_in_tree():
			continue
		var bounds: AABB = mesh.global_transform * mesh.get_aabb()
		var blocks := false
		for weight in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var position: Vector3 = shot.from.lerp(shot.to, weight)
			var focus: Vector3 = shot.look_from.lerp(shot.look_to, weight)
			for offset in [Vector3.ZERO, Vector3.UP, Vector3.LEFT, Vector3.RIGHT]:
				var target: Vector3 = focus + offset
				var end: Vector3 = target.move_toward(position, minf(1.0, position.distance_to(target) * 0.1))
				if bounds.grow(0.3).has_point(position) or bounds.intersects_segment(position, end) != null:
					blocks = true
					break
			if blocks:
				break
		if blocks:
			var visual: Node3D = mesh
			while visual.get_parent() is Node3D:
				if visual is CollisionObject3D:
					break
				var parent := visual.get_parent() as Node3D
				if str(parent.name).begins_with("Island_") or parent == _main or str(parent.name) == "Node3D":
					break
				visual = parent
			visual.hide()
			_hidden_meshes.append(visual)


func _pose_camera(weight: float) -> void:
	var shot := shots[shot_index]
	# Preserve the constellation's horizontal framing on portrait screens too.
	camera.keep_aspect = Camera3D.KEEP_WIDTH if shot_index == 1 else Camera3D.KEEP_HEIGHT
	camera.global_position = shot.from.lerp(shot.to, weight)
	camera.look_at(shot.look_from.lerp(shot.look_to, weight), Vector3.UP)
	camera.fov = lerpf(shot.fov_from, shot.fov_to, weight)


func advance(real_delta: float) -> void:
	if _stopped:
		return
	var remaining := minf(real_delta, DURATION - elapsed)
	while remaining > 0.00001:
		var step := minf(remaining, float(shots[shot_index].duration) - _shot_time)
		_camera_tween.custom_step(step)
		_shot_time += step
		elapsed += step
		remaining -= step
		if _shot_time >= float(shots[shot_index].duration) - 0.00001 and shot_index < shots.size() - 1:
			_start_shot(shot_index + 1)
		elif step <= 0.00001:
			break
	_update_world()
	var shot_duration: float = shots[shot_index].duration
	var caption_alpha := smoothstep(0.0, 0.35, _shot_time) * (1.0 - smoothstep(shot_duration - 0.35, shot_duration, _shot_time))
	_chapter.modulate.a = caption_alpha
	_caption.modulate.a = caption_alpha
	_shade.color.a = smoothstep(28.5, DURATION, elapsed)
	_skip.disabled = elapsed < 1.5
	_skip.modulate.a = smoothstep(1.5, 2.0, elapsed) * (1.0 - _shade.color.a)


func _update_world() -> void:
	if elapsed < MOON_RETURN_TIME:
		return
	var weather := _main.get_node("IntroWeather")
	if not _dawn_started:
		_dawn_started = true
		_encounter.get_node("FloatingStones").hide()
		weather.begin_final_dawn()
		var last_moon := _main.get_node("MOONS/Moon_7") as Node3D
		last_moon.transform = _encounter._moon_transforms[6]
		last_moon.show()
	weather.set_final_dawn_progress(clampf((elapsed - MOON_RETURN_TIME) / 5.0, 0.0, 1.0))
	for index in range(6):
		var moon := _main.get_node("MOONS/Moon_%d" % (index + 1)) as Node3D
		var original: Transform3D = _encounter._moon_transforms[index]
		var progress := clampf((elapsed - MOON_RETURN_TIME - index * 0.3) / 2.6, 0.0, 1.0)
		moon.visible = progress > 0.0
		var eased := smoothstep(0.0, 1.0, progress)
		var finish: Vector3 = moon.get_parent().to_global(original.origin)
		moon.transform = original
		moon.global_position = _moon_origin.lerp(finish, eased) + Vector3.UP * sin(progress * PI) * 18.0
		moon.scale = original.basis.get_scale() * lerpf(0.025, 1.0, eased)
	if _main.water_material != null:
		_main.water_material.set_shader_parameter("wave_speed", lerpf(_wave_speed_start, 0.08, clampf((elapsed - MOON_RETURN_TIME) / 5.0, 0.0, 1.0)))


func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.name = "CinematicFrame"
	overlay.layer = 1000
	add_child(overlay)
	_frame = Control.new()
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_frame)
	_top_bar = _rectangle(_frame)
	_bottom_bar = _rectangle(_frame)
	_chapter = _label(_frame, Color(0.95, 0.79, 0.48))
	_chapter.minimum_size_changed.connect(_queue_caption_layout)
	_caption = _label(_frame, DIALOGUE_COLOR)
	_caption.name = "EndingDialogue"
	_caption.add_theme_font_override("font", DIALOGUE_FONT)
	_caption.minimum_size_changed.connect(_queue_caption_layout)
	_skip = Button.new()
	_skip.text = _main.localize("Skip Cinematic")
	_skip.add_theme_font_override("font", FONT)
	_skip.pressed.connect(_request_skip)
	_frame.add_child(_skip)
	_shade = _rectangle(_frame)
	_shade.color.a = 0.0
	_main.language_changed.connect(_refresh_language)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _refresh_language(_language: String = "") -> void:
	if shot_index >= 0 and shot_index < shots.size():
		_chapter.text = _main.localize(shots[shot_index].title).to_upper()
		_caption.text = _main.localize(shots[shot_index].caption)
	_skip.text = _main.localize("Skip Cinematic")
	_queue_caption_layout()


func _rectangle(parent: Control) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color.BLACK
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


func _label(parent: Control, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var window := Vector2(get_window().size)
	var scale_factor := minf(view.x / maxf(window.x, 1.0), view.y / maxf(window.y, 1.0))
	var bar_height := maxf(view.y * 0.105, 44.0 * scale_factor)
	_top_bar.size = Vector2(view.x, bar_height)
	_bottom_bar.position = Vector2(0, view.y - bar_height)
	_bottom_bar.size = _top_bar.size
	_chapter.position = Vector2(20.0 * scale_factor, 0)
	_chapter.size = Vector2(view.x - 40.0 * scale_factor, bar_height)
	_chapter.add_theme_font_size_override("font_size", roundi(12.0 * scale_factor))
	_caption.add_theme_font_size_override("font_size", maxi(1, roundi((22.0 if window.x < 600 else 28.0) * scale_factor)))
	_caption.add_theme_constant_override("line_spacing", roundi(4.0 * scale_factor))
	_caption.add_theme_constant_override("outline_size", maxi(1, roundi(2.0 * scale_factor)))
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.position.x = 24.0 * scale_factor
	_caption.size.x = view.x - 48.0 * scale_factor
	_queue_caption_layout()
	_skip.position = Vector2(view.x - 168.0 * scale_factor, bar_height + 10.0 * scale_factor)
	_skip.size = Vector2(156.0, 46.0) * scale_factor
	_skip.add_theme_font_size_override("font_size", roundi(12.0 * scale_factor))
	_shade.size = view


func _queue_caption_layout() -> void:
	if not _caption_layout_queued:
		_caption_layout_queued = true
		_fit_caption.call_deferred()


func _fit_caption() -> void:
	_caption_layout_queued = false
	var view := get_viewport().get_visible_rect().size
	var window := Vector2(get_window().size)
	var scale_factor := minf(view.x / maxf(window.x, 1.0), view.y / maxf(window.y, 1.0))
	var padding := 12.0 * scale_factor
	var top_height := maxf(maxf(view.y * 0.105, 44.0 * scale_factor), _chapter.get_minimum_size().y + padding)
	_top_bar.size = Vector2(view.x, top_height)
	_chapter.position.y = padding * 0.5
	_chapter.size.y = top_height - padding
	_skip.position.y = top_height + 10.0 * scale_factor
	# Wrapped text can be taller than the original letterbox. Measure the
	# actual font and current translation, then grow the bar upwards.
	var text_height := _caption.get_minimum_size().y
	var height := maxf(maxf(view.y * 0.105, 44.0 * scale_factor), text_height + padding * 2.0)
	_bottom_bar.position = Vector2(0, view.y - height)
	_bottom_bar.size = Vector2(view.x, height)
	_caption.size.y = height - padding * 2.0
	_caption.position.y = view.y - height + padding


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_request_skip()


func _request_skip() -> void:
	if not _stopped and elapsed >= 1.5:
		skip_requested.emit()


func stop() -> void:
	if _stopped:
		return
	_stopped = true
	_restore_camera_view()
	get_viewport().use_occlusion_culling = _previous_occlusion_culling
	if is_instance_valid(_main) and is_instance_valid(_main.water_mesh):
		_main.water_mesh.scale = _water_scale
	if is_instance_valid(_encounter):
		_encounter.get_node("FloatingStones").visible = _stones_visible
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	Input.mouse_mode = _previous_mouse_mode
	for record in _actors:
		if is_instance_valid(record.node):
			record.node.process_mode = record.mode
			record.node.visible = record.visible
	if is_instance_valid(overlay):
		overlay.hide()
	for community in communities:
		community.hide()
	set_process_unhandled_input(false)


func _exit_tree() -> void:
	stop()
