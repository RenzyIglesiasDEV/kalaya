extends SceneTree

const DRAGON = preload("res://Scenes/Character/bakunawa.tscn")

var _checks: int = 0
var _callback_count: int = 0
var _modifier_frames: int = 0
var _rendered_head := Vector3.INF


func _initialize() -> void:
	run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		push_error(message)
		quit(1)
		assert(condition, message)


func _check_pose(dragon: Node3D, label: String) -> void:
	var solver = dragon.get_node("Armature/Skeleton3D/SerpentBody")
	var skeleton := solver.get_skeleton() as Skeleton3D
	var target := dragon.get_node("HeadTarget") as Node3D
	var previous := Vector3.ZERO
	for i in range(solver._bones.size()):
		var pose: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(solver._bones[i])
		_check(pose.is_finite(), label + ": finite bone transform")
		if i == 0:
			_check(pose.origin.distance_to(target.global_position) < 0.0002, label + ": head reaches target")
		else:
			_check(absf(pose.origin.distance_to(previous) - solver._lengths[i - 1]) < 0.0002, label + ": no bone stretching")
		previous = pose.origin
	var mesh := skeleton.get_node("Plane") as MeshInstance3D
	for point in solver._points:
		_check(mesh.custom_aabb.has_point(skeleton.to_local(point)), label + ": moving body stays inside culling bounds")


func run() -> void:
	var dragon := DRAGON.instantiate() as Node3D
	root.add_child(dragon)
	var target := dragon.get_node("HeadTarget") as Node3D
	var skeleton := dragon.get_node("Armature/Skeleton3D") as Skeleton3D
	var solver = skeleton.get_node("SerpentBody")
	solver.modification_processed.connect(func():
		_modifier_frames += 1
		_rendered_head = skeleton.global_transform * skeleton.get_bone_global_pose(0).origin
	)
	await process_frame
	await process_frame
	_check(solver._bones.size() == 13, "Complete head-to-tail chain")
	_check(_modifier_frames > 0, "Modifier is active in the scene")
	_check(not dragon.manual_control, "Dragon does not consume the player's movement by default")
	var animation := dragon.get_node_or_null("AnimationPlayer") as AnimationPlayer
	_check(animation == null or animation.autoplay.is_empty(), "No autoplay fights HeadTarget")
	var original_length: float = solver._body_length
	var root_start := dragon.global_transform
	target.position += Vector3(2, 1, -3)
	await process_frame
	await process_frame
	_check(_rendered_head.distance_to(target.global_position) < 0.0002, "Real modifier callback follows HeadTarget")
	_check(dragon.global_transform.is_equal_approx(root_start), "Only HeadTarget moves; the scene root stays fixed")

	# Step deterministically to cover seconds of movement at multiple frame rates.
	solver.active = false
	for fps in [30, 60, 120]:
		target.position = Vector3.ZERO
		solver._initialize_chain()
		var delta: float = 1.0 / fps
		for frame in range(fps * 5):
			var time := float(frame) * delta
			target.position = Vector3(sin(time * 1.2) * 4.0, sin(time * 1.7) * 2.0, -time * 3.0)
			solver._process_modification_with_delta(delta)
			_check_pose(dragon, "Curving flight at %d FPS" % fps)
		_check(solver._trail.size() < ceili(solver._body_length * 1.6 / solver.trail_point_spacing) + 30, "Trail history is bounded")

	# Motion smaller than trail spacing must still leave a complete path.
	target.position = Vector3.ZERO
	solver._initialize_chain()
	for frame in range(500):
		target.position += Vector3(0.001, 0, -0.002)
		solver._process_modification_with_delta(1.0 / 60.0)
	_check(solver._trail[0].distance_to(target.global_position) < solver.trail_point_spacing, "Slow dragging accumulates trail distance")
	_check_pose(dragon, "Slow dragging")

	# Vertical climbs, reversals, and stationary idle must never produce invalid bases.
	for direction in [Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK, Vector3.ZERO]:
		for frame in range(100):
			target.position += direction * 0.06
			solver._process_modification_with_delta(1.0 / 60.0)
			_check_pose(dragon, "Vertical, reverse, and idle movement")
	var tail_before: Vector3 = solver._points[-1]
	for frame in range(50):
		solver._process_modification_with_delta(1.0 / 60.0)
	_check(tail_before.distance_to(solver._points[-1]) > 0.001, "Idle wave keeps the tail alive")

	target.position += Vector3(150, 40, -200)
	solver._process_modification_with_delta(1.0 / 60.0)
	_check_pose(dragon, "Target teleport")
	dragon.position += Vector3(80, 10, 50)
	solver._process_modification_with_delta(1.0 / 60.0)
	_check_pose(dragon, "Root relocation")
	dragon.rotation = Vector3(0.2, 1.0, -0.1)
	dragon.scale = Vector3.ONE * 1.7
	solver._process_modification_with_delta(1.0 / 60.0)
	_check_pose(dragon, "Rotated and scaled parent")
	_check(absf(solver._body_length - original_length * 1.7) < 0.02, "Lengths include scene scale")

	# Automatic preview poses must never become serialized input poses.
	skeleton.reset_bone_poses()
	solver.active = true
	await process_frame
	await process_frame
	_check(skeleton.get_bone_pose(0).is_equal_approx(skeleton.get_bone_rest(0)), "Modifier leaves the saved rest pose intact")
	var destination := target.global_position + Vector3(0, 1, -1)
	dragon.flying_speed = 500.0
	dragon.fly_to_first_moon(destination, func(): _callback_count += 1)
	var endpoint: Vector3 = dragon._flight_path.get_point_position(dragon._flight_path.point_count - 1)
	dragon.intro_flight_tween.custom_step(100.0)
	await create_timer(0.1).timeout
	_check(_callback_count == 1, "Moon flight callback runs once")
	_check(target.global_position.distance_to(endpoint) < 0.001, "Moon cinematic drives HeadTarget to its bite position")
	_check(dragon.dragon_camera.current, "Cinematic camera holds for the swallow")
	dragon.fly_to_first_moon(destination + Vector3(30, 20, 10), func(): _callback_count += 1)
	dragon.stop_intro_flight()
	await create_timer(0.1).timeout
	_check(_callback_count == 1, "Stopping a flight cancels its callback")
	dragon.queue_free()
	await process_frame
	print("PASS: Bakunawa follows only HeadTarget; editor-safe modifier, full chain, smooth flight at 30/60/120 FPS, slow dragging, vertical/reverse/idle motion, fixed lengths, culling, teleport, transformed parents, and cinematic callbacks (%d checks)." % _checks)
	quit()
