extends Node3D

@export var flying_speed: float = 19.0

@export_group("Head Control")
## Optional keyboard preview. Animation and scripts normally move HeadTarget directly.
@export var manual_control: bool = false
@export var movement_speed: float = 15.0

@export_group("First Moon Cinematic")
@export_range(5.0, 30.0, 0.5) var moon_orbit_radius: float = 14.0
@export_range(6.0, 25.0, 0.5) var minimum_flight_duration: float = 11.0
@export_range(0.5, 2.0, 0.01) var cinematic_speed_scale: float = 1.18
## Slow pressure waves and a small roll sell the weight of a giant flying nearby.
@export_range(0.0, 0.5, 0.01) var flight_camera_shake_strength: float = 0.18
@export_range(0.0, 1.0, 0.01) var flight_camera_shake_roll_degrees: float = 0.25
@export_range(0.0, 1.5, 0.05) var splash_camera_shake_strength: float = 0.65

@onready var head_target: Node3D = $HeadTarget
@onready var dragon_camera: Camera3D = $Camera3D
@onready var body_follower: SkeletonModifier3D = $Armature/Skeleton3D/SerpentBody

var intro_flight_tween: Tween
var _flight_path: Curve3D
var _flight_progress: float = 0.0
var _moon_position := Vector3.ZERO
var _approach_forward := Vector3.FORWARD
var _approach_side := Vector3.RIGHT
var _orbit_radius: float = 14.0
var _camera_initialized: bool = false
var _cinematic_fill: DirectionalLight3D
var _camera_base_basis := Basis.IDENTITY
var _camera_shake_time: float = 0.0
var _splash_trauma: float = 0.0
var _splash_shake_time: float = 0.0
var _post_moon_active: bool = false
var _roaming_path: Curve3D
var _roaming_distance: float = 0.0
var _roaming_random := RandomNumberGenerator.new()
var death_falling := false


func _ready() -> void:
	_roaming_random.randomize()
	# A camera-side moonlight fill reveals the scales during the dark sky shots.
	# Only Bakunawa receives it; the island keeps its authored lighting.
	var mesh := $Armature/Skeleton3D/Plane as MeshInstance3D
	mesh.layers = mesh.layers | (1 << 19)
	_cinematic_fill = DirectionalLight3D.new()
	_cinematic_fill.name = "CinematicMoonlight"
	_cinematic_fill.light_cull_mask = 1 << 19
	_cinematic_fill.light_color = Color(0.6, 0.78, 1.0)
	_cinematic_fill.light_energy = 1.8
	_cinematic_fill.rotation_degrees = Vector3(-20, -25, 0)
	_cinematic_fill.visible = false
	dragon_camera.add_child(_cinematic_fill)


func _process(delta: float) -> void:
	if death_falling:
		return
	if _post_moon_active:
		_advance_post_moon_flight(delta)
		return
	var cinematic_active := intro_flight_tween != null and intro_flight_tween.is_running()
	if manual_control and not cinematic_active:
		var direction := Vector3(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_SHIFT)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		)
		head_target.global_position += direction.normalized() * movement_speed * delta
	if cinematic_active:
		_update_flight_camera(delta)


func fly_to_first_moon(moon_position: Vector3, cb: Callable) -> void:
	stop_intro_flight()
	activate_for_intro()
	# The same single control drives cinematics, hand animation, and editor dragging.
	var animation := get_node_or_null("AnimationPlayer") as AnimationPlayer
	if animation != null:
		animation.stop()
	_moon_position = moon_position
	_flight_path = _build_first_moon_path(head_target.global_position, moon_position)
	_flight_progress = 0.0
	_camera_initialized = false
	var distance := _flight_path.get_baked_length()
	var duration := clampf(distance / maxf(flying_speed, 0.01), minimum_flight_duration, 22.0)
	duration /= maxf(cinematic_speed_scale, 0.01)
	dragon_camera.make_current()
	_cinematic_fill.show()
	_update_flight_camera(0.0)
	intro_flight_tween = create_tween()
	# Arc-length sampling avoids pauses and speed jumps between the curved sections.
	intro_flight_tween.tween_method(_advance_first_moon_flight, 0.0, distance, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	intro_flight_tween.finished.connect(_on_dragon_reached_moon.bind(cb))


func _build_first_moon_path(start: Vector3, moon: Vector3) -> Curve3D:
	var horizontal := Vector3(moon.x - start.x, 0, moon.z - start.z)
	if horizontal.length_squared() < 0.001:
		horizontal = Vector3.FORWARD
	_approach_forward = horizontal.normalized()
	_approach_side = _approach_forward.cross(Vector3.UP).normalized()
	_orbit_radius = maxf(moon_orbit_radius, _body_size() * 0.55)
	var rise := maxf(moon.y - start.y, _orbit_radius)
	var points: Array[Vector3] = [
		start,
		start + horizontal * 0.12 + _approach_side * _orbit_radius * 0.45 + Vector3.UP * rise * 0.28,
		start + horizontal * 0.40 - _approach_side * _orbit_radius * 0.65 + Vector3.UP * rise * 0.65,
	]
	# A rising three-quarter orbit lets the long tail coil through the head's path.
	for i in range(7):
		var angle := float(i) / 6.0 * PI * 1.5
		var radial := -_approach_forward * cos(angle) + _approach_side * sin(angle)
		var height := lerpf(-_orbit_radius * 0.5, _orbit_radius * 0.22, float(i) / 6.0)
		points.append(moon + radial * _orbit_radius + Vector3.UP * height)
	# Curl inward, then commit to a level bite; the mouth, rather than the skull,
	# meets the moon's center at the end of the lunge.
	points.append(moon - _approach_side * _orbit_radius * 0.62)
	points.append(moon - _approach_side * _mouth_reach())
	var curve := Curve3D.new()
	curve.bake_interval = 0.15
	for i in range(points.size()):
		var tangent: Vector3
		if i == 0:
			tangent = body_follower.head_forward * points[0].distance_to(points[1]) / 3.0
		elif i == points.size() - 1:
			tangent = (points[i] - points[i - 1]) / 3.0
		else:
			tangent = (points[i + 1] - points[i - 1]) / 6.0
		curve.add_point(points[i], -tangent, tangent)
	return curve


func _advance_first_moon_flight(distance: float) -> void:
	var length := _flight_path.get_baked_length()
	_flight_progress = clampf(distance / maxf(length, 0.001), 0.0, 1.0)
	head_target.global_position = _flight_path.sample_baked(clampf(distance, 0.0, length), true)


func _body_size() -> float:
	return maxf(body_follower._body_length, 9.2)


func _mouth_reach() -> float:
	return _body_size() * 0.045


func get_mouth_position() -> Vector3:
	return head_target.global_position + body_follower.head_forward * _mouth_reach()


func _update_flight_camera(delta: float) -> void:
	var head := head_target.global_position
	var size := _body_size()
	var rise_shot := head - _approach_forward * size * 0.55 + _approach_side * size * 0.85 + Vector3.UP * size * 0.28
	var orbit_shot := _moon_position - _approach_forward * _orbit_radius * 2.8 + _approach_side * _orbit_radius * 2.0 + Vector3.UP * _orbit_radius * 0.8
	var bite_shot := _moon_position - _approach_forward * _orbit_radius * 1.65 - _approach_side * _orbit_radius * 0.25 + Vector3.UP * _orbit_radius * 0.4
	var widen := smoothstep(0.22, 0.52, _flight_progress)
	var close_in := smoothstep(0.86, 1.0, _flight_progress)
	var desired := rise_shot.lerp(orbit_shot, widen).lerp(bite_shot, close_in)
	var focus: Vector3 = (head - body_follower.head_forward * size * 0.18).lerp(head.lerp(_moon_position, 0.3), widen)
	var weight := 1.0 - exp(-4.0 * delta) if _camera_initialized else 1.0
	dragon_camera.global_position = dragon_camera.global_position.lerp(desired, weight)
	var shot := dragon_camera.global_transform.looking_at(focus, Vector3.UP)
	if not _camera_initialized:
		_camera_base_basis = shot.basis
	else:
		_camera_base_basis = _camera_base_basis.slerp(shot.basis, weight).orthonormalized()
	dragon_camera.global_basis = _camera_base_basis
	dragon_camera.fov = 58.0
	_camera_initialized = true
	_update_flight_camera_shake(delta)


func _update_flight_camera_shake(delta: float) -> void:
	_camera_shake_time += maxf(delta, 0.0)
	var time := _camera_shake_time
	var proximity := clampf(_body_size() / maxf(dragon_camera.global_position.distance_to(head_target.global_position), 1.0), 0.3, 1.0)
	var envelope := smoothstep(0.0, 0.5, time) * (1.0 - smoothstep(0.95, 1.0, _flight_progress))
	var intensity := proximity * envelope
	# Layer continuous low-frequency waves instead of jumping to random positions.
	var horizontal := sin(time * 7.7) * 0.6 + sin(time * 13.9 + 1.2) * 0.28 + sin(time * 26.5) * 0.12
	var vertical := sin(time * 8.9 + 0.8) * 0.7 + sin(time * 18.1) * 0.3
	dragon_camera.h_offset = horizontal * flight_camera_shake_strength * intensity
	dragon_camera.v_offset = vertical * flight_camera_shake_strength * intensity * 0.65
	var roll := sin(time * 6.3 + 0.4) * deg_to_rad(flight_camera_shake_roll_degrees) * intensity
	if _splash_trauma > 0.0:
		_splash_shake_time += maxf(delta, 0.0)
		var impact := _splash_trauma * _splash_trauma
		dragon_camera.h_offset += sin(_splash_shake_time * 29.0 + 1.1) * splash_camera_shake_strength * impact
		dragon_camera.v_offset += sin(_splash_shake_time * 24.0 + 0.5) * splash_camera_shake_strength * impact * 0.8
		roll += sin(_splash_shake_time * 20.0 + 0.7) * deg_to_rad(1.1) * impact
		_splash_trauma = maxf(0.0, _splash_trauma - maxf(delta, 0.0) * 1.5)
	dragon_camera.global_basis = _camera_base_basis * Basis(Vector3.FORWARD, roll)


func trigger_splash_shake() -> void:
	_splash_trauma = 1.0
	_splash_shake_time = 0.0
	if dragon_camera.current:
		_update_flight_camera_shake(0.0)


func _reset_flight_camera_shake() -> void:
	_camera_shake_time = 0.0
	_splash_trauma = 0.0
	dragon_camera.h_offset = 0.0
	dragon_camera.v_offset = 0.0
	if _camera_initialized:
		dragon_camera.global_basis = _camera_base_basis


func _on_dragon_reached_moon(cb: Callable) -> void:
	intro_flight_tween = null
	_reset_flight_camera_shake()
	if cb.is_valid():
		cb.call()
	else:
		dragon_camera.current = false
		_cinematic_fill.hide()


func settle_after_intro(moon_position: Vector3) -> void:
	stop_intro_flight()
	head_target.global_position = moon_position
	body_follower._initialize_chain()


func activate_for_intro() -> void:
	if death_falling:
		body_follower._initialize_chain()
	death_falling = false
	process_mode = Node.PROCESS_MODE_INHERIT
	set_process(true)
	body_follower.active = true
	show()


func begin_death_fall(water_y: float, seaward: Vector3) -> void:
	stop_intro_flight()
	death_falling = true
	body_follower.begin_death_fall(water_y, seaward)


func deactivate_after_intro() -> void:
	stop_intro_flight()
	body_follower.active = false
	hide()
	set_process(false)
	process_mode = Node.PROCESS_MODE_DISABLED


func start_post_moon_flight() -> void:
	stop_intro_flight()
	activate_for_intro()
	_post_moon_active = true
	_build_roaming_path()


func _build_roaming_path() -> void:
	var start := head_target.global_position
	var forward: Vector3 = body_follower.head_forward
	var side := forward.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side *= -1.0 if _roaming_random.randf() < 0.5 else 1.0
	var radius := _body_size() * _roaming_random.randf_range(0.8, 1.15)
	var points: Array[Vector3] = [
		start,
		start + forward * radius * 0.7,
		_moon_position + forward * radius * 1.3 + side * radius * 0.8 + Vector3.UP * _roaming_random.randf_range(-4.0, 8.0),
		_moon_position - forward * radius * 0.2 + side * radius * 1.3 + Vector3.UP * _roaming_random.randf_range(-6.0, 10.0),
		_moon_position - forward * radius + Vector3.UP * _roaming_random.randf_range(-2.0, 12.0),
	]
	_roaming_path = Curve3D.new()
	_roaming_path.bake_interval = 0.2
	for i in range(points.size()):
		var tangent: Vector3
		if i == 0:
			tangent = forward * radius / 3.0
		elif i == points.size() - 1:
			tangent = (points[i] - points[i - 1]) / 3.0
		else:
			tangent = (points[i + 1] - points[i - 1]) / 6.0
		_roaming_path.add_point(points[i], -tangent, tangent)
	_roaming_distance = 0.0


func _advance_post_moon_flight(delta: float) -> void:
	_roaming_distance += maxf(delta, 0.0) * flying_speed * 0.85
	var length := _roaming_path.get_baked_length()
	if _roaming_distance >= length:
		var remainder := _roaming_distance - length
		head_target.global_position = _roaming_path.get_point_position(_roaming_path.point_count - 1)
		_build_roaming_path()
		_roaming_distance = remainder
	head_target.global_position = _roaming_path.sample_baked(_roaming_distance, true)


func stop_intro_flight() -> void:
	_post_moon_active = false
	_roaming_path = null
	if intro_flight_tween != null and intro_flight_tween.is_valid():
		intro_flight_tween.kill()
	intro_flight_tween = null
	_reset_flight_camera_shake()
	dragon_camera.current = false
	if is_instance_valid(_cinematic_fill):
		_cinematic_fill.hide()
