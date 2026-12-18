extends "res://tests/bakunawa_encounter_test.gd"

const VILLAGER_SCENE = preload("res://Scenes/Character/CorruptedVillager.tscn")

func block(parent: Node3D, position: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = position
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	collision.shape.size = size
	body.add_child(collision)
	parent.add_child(body)

func run() -> void:
	directory = "res://.godot/converted_movement_test_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	var game = make_game(1)
	game.prepare_barrier_for_test_start(6)
	await physics_frame
	await physics_frame
	for body in game.find_children("*", "CharacterBody3D", true, false):
		body.set_physics_process(false)
	var island = game.get_node("Island_6")
	var actors: Array[Monster] = []
	var starts: Array[Vector3] = []
	seed(55219)
	for index in range(6):
		var villager := VILLAGER_SCENE.instantiate() as Monster
		villager.isReady = false
		island.monsters.add_child(villager)
		villager.top_level = true
		villager.scale = Vector3.ONE
		villager.global_position = island._random_ground_position(island.global_position, island.spawn_radius)
		var destination: Vector3 = island._reserve_shrine_spot()
		villager.converted.connect(func(saved: Monster): saved.gather_at_shrine(destination))
		starts.append(villager.global_position)
		actors.append(villager)
		villager.TakeDamage(10000)
		villager.fade_particles.finished.emit()
		check(villager.is_converted and villager.has_shrine_destination, "Real conversion assigns the shrine destination")
	Engine.time_scale = 4.0
	await create_timer(8.0).timeout
	for index in range(actors.size()):
		var villager := actors[index]
		check(villager.global_position.distance_to(starts[index]) > 0.75, "Converted villager %d moves across the full island collision" % index)
		check(villager.reached_shrine and villager.anim_tree.current_animation == "Idle", "Converted villager %d reaches the shrine and stops walking" % index)
		check(villager.collision_layer == 0 and villager.collision_mask == 1, "Moving allies stay nonblocking and grounded")
	# A genuinely blocked ally must wait in Idle rather than walking in place.
	var center := Vector3(200, 0, 200)
	block(game, center + Vector3(0, -0.2, 0), Vector3(20, 0.4, 20))
	for offset in [Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0)]:
		block(game, center + offset, Vector3(0.1, 2, 1.1))
	for offset in [Vector3(0, 1, -0.5), Vector3(0, 1, 0.5)]:
		block(game, center + offset, Vector3(1.1, 2, 0.1))
	var blocked := VILLAGER_SCENE.instantiate() as Monster
	blocked.isReady = false
	game.add_child(blocked)
	blocked.global_position = center + Vector3.UP * 0.1
	blocked.restore_as_ally(center + Vector3.RIGHT * 4.0)
	await create_timer(1.0).timeout
	check(not blocked.reached_shrine and blocked.anim_tree.current_animation == "Idle", "A blocked converted villager does not play a walking animation")
	# Ordinary rescued villagers still walk away and then leave the scene.
	var escaping := VILLAGER_SCENE.instantiate() as Monster
	escaping.isReady = false
	game.add_child(escaping)
	escaping.global_position = center + Vector3(4, 0.1, 4)
	var escape_start := escaping.global_position
	escaping.TakeDamage(10000)
	escaping.fade_particles.finished.emit()
	await create_timer(0.75).timeout
	check(escaping.global_position.distance_to(escape_start) > 0.5 and escaping.anim_tree.current_animation == "Normal_Walk", "A converted villager without a shrine visibly walks away")
	await create_timer(2.5).timeout
	check(not is_instance_valid(escaping), "The normal escape still cleans up after three seconds")
	Engine.time_scale = 1.0
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(directory.path_join("kalaya_profile_1.json"))
	DirAccess.remove_absolute(directory)
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: Real conversions walk across the authored island, reach shrines, stay nonblocking, idle when blocked, and escape normally (%d checks)." % checks)
	quit(1 if failed else 0)
