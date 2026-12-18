extends "res://tests/profile_menu_test.gd"

func run() -> void:
	# Open the real map using a temporary save directory, leaving player saves untouched.
	var map := load("res://Scenes/Island/Island.tscn") as PackedScene
	assert(map != null)
	var directory := "res://.godot/cinematic_test_%d" % Time.get_ticks_usec()
	assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
	var game := map.instantiate()
	game.profile_saves = PROFILE_SAVES.new(directory)
	root.add_child(game)
	current_scene = game
	await process_frame
	assert(game.target_points.size() == 3)
	for target in game.target_points:
		assert(is_instance_valid(target))
	assert(game.target_points[0] == game.get_node("Island_1/kubo"))
	assert(game.target_points[1] == game.get_node("Island_1/kubo2"))
	game.queue_free()
	await process_frame
	var island := fixture(directory)
	var fallback := attach(island.get_node("Island_1"), Marker3D.new(), "Island_1_Target") as Node3D
	fallback.position = Vector3(0, 1, 0)
	for index in range(6):
		var point := attach(island, Marker3D.new(), "Point%d" % index) as Node3D
		point.position = Vector3(index, 3, 8)
		island.movement_points.append(point)
	# Reproduce the original failure: a nonempty array containing null targets.
	island.target_points = [null, null, null]
	island._initialize_cinematic_camera()
	assert(island.camera.global_position == island.movement_points[0].global_position)
	assert(island._get_cinematic_target(0) == fallback)
	assert(island._get_cinematic_target(20) == fallback)
	var direction := island.camera.global_position.direction_to(fallback.global_position)
	assert((-island.camera.global_basis.z).dot(direction) > 0.999)

	# A shorter target array must also remain safe throughout all intro segments.
	island.target_points = [null]
	island.segment_speeds = [0.02, 0.02, 0.02]
	island.pause_between_segments = 0.0
	island.start_cinematic()
	await create_timer(0.3).timeout
	assert(island.camera.global_position.is_equal_approx(island.movement_points[5].global_position))
	island.movement_points = [null, null]
	island._initialize_cinematic_camera()
	island.start_cinematic()
	island.target_points.clear()
	fallback.free()
	assert(island._get_cinematic_target(0) == island.Player)
	island._look_at_cinematic_target(null)
	island.camera.global_position = island.Player.global_position
	island._look_at_cinematic_target(island.Player)
	island.queue_free()
	await process_frame
	assert(DirAccess.remove_absolute(directory) == OK)
	print("PASS: Map targets resolve; null, missing, and short target arrays do not break camera startup or cinematic segments")
	quit()
