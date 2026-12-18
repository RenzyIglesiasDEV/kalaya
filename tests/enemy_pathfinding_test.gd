extends SceneTree

const PATHFINDER = preload("res://Assets/Scripts/ground_pathfinder.gd")
const VILLAGER = preload("res://Scenes/Character/CorruptedVillager.tscn")
const FISHERMAN = preload("res://Scenes/Character/CorruptedFisherman.tscn")
var checks := 0
var failed := false

class Walker extends CharacterBody3D:
	var planner = PATHFINDER.new()
	var goal := Vector3.ZERO
	var walking := false
	func _ready() -> void:
		planner.setup(self)
	func _physics_process(delta: float) -> void:
		var direction: Vector3 = planner.direction_to(goal, delta) if walking else Vector3.ZERO
		velocity.x = direction.x * 2.5
		velocity.z = direction.z * 2.5
		velocity.y -= 9.8 * delta
		move_and_slide()

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed = true
		push_error(message)

func block(parent: Node3D, position: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = position
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	collision.shape.size = size
	body.add_child(collision)
	parent.add_child(body)
	return body

func walker(parent: Node3D, position: Vector3) -> Walker:
	var actor := Walker.new()
	actor.position = position
	actor.collision_layer = 2
	actor.collision_mask = 1
	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.position.y = 0.75
	collider.shape = CapsuleShape3D.new()
	collider.shape.radius = 0.25
	collider.shape.height = 1.5
	actor.add_child(collider)
	parent.add_child(actor)
	return actor

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := block(world, Vector3(0, -0.2, 0), Vector3(24, 0.4, 24))
	var wall := block(world, Vector3(0, 1.0, 0), Vector3(0.8, 2, 4))
	var actor := walker(world, Vector3(-3, 0.1, 0))
	actor.goal = Vector3(3, 0, 0)
	for frame in range(3):
		await physics_frame
	var started := Time.get_ticks_usec()
	var path: PackedVector3Array = actor.planner.find_path(actor.goal)
	var search_ms := (Time.get_ticks_usec() - started) / 1000.0
	check(path.size() > 2, "A blocked direct route produces waypoints around the wall")
	var around_wall := false
	for point in path:
		around_wall = around_wall or absf(point.z) > 2.2
	check(around_wall, "The planned route clears the wall rather than cutting its corner")
	Engine.time_scale = 4.0
	actor.walking = true
	var walked_around := false
	for frame in range(180):
		await physics_frame
		walked_around = walked_around or absf(actor.position.z) > 2.2
		if actor.position.distance_to(actor.goal) < 0.5:
			break
	check(walked_around and actor.position.distance_to(actor.goal) < 0.5, "The physical character actually walks around the obstacle to its target")
	actor.walking = false
	# Exercise both production enemy scripts, including their state transitions.
	var target := walker(world, Vector3(3, 0.1, 0))
	target.name = "Kalaya"
	target.add_to_group("player")
	actor.hide()
	actor.collision_layer = 0
	for scene in [VILLAGER, FISHERMAN]:
		var enemy = scene.instantiate()
		enemy.position = Vector3(-3, 0.1, 0)
		enemy.SPEED = 2.5
		enemy.DETECTION_RANGE = 20.0
		world.add_child(enemy)
		enemy.target_player = target
		enemy.current_state = enemy.State.CHASE
		var went_around := false
		for frame in range(180):
			await physics_frame
			went_around = went_around or absf(enemy.global_position.z) > 2.2
			if enemy.global_position.distance_to(target.global_position) < 1.1:
				break
		check(went_around and enemy.global_position.distance_to(target.global_position) < 1.1, "The real %s pursues around obstacles" % enemy.name)
		enemy.set_physics_process(false)
		enemy.position = Vector3(-0.6, 0.1, 0)
		target.position = Vector3(0.6, 0.1, 0)
		enemy.ATTACK_RANGE = 1.3
		enemy.current_state = enemy.State.CHASE
		enemy._chase_state(1.0 / 60.0)
		check(enemy.current_state != enemy.State.ATTACK, "Enemies cannot start melee attacks through a wall")
		enemy.queue_free()
		target.position = Vector3(3, 0.1, 0)
		await physics_frame
	target.queue_free()
	await physics_frame
	actor.position = Vector3(-3, 0.1, 0)
	actor.planner._repath_left = 0.0
	wall.queue_free()
	await physics_frame
	await physics_frame
	path = actor.planner.find_path(actor.goal)
	check(path.size() == 1, "Removing an obstacle restores the direct route")
	floor_body.queue_free()
	block(world, Vector3(-3, -0.2, 0), Vector3(4, 0.4, 8))
	block(world, Vector3(3, -0.2, 0), Vector3(4, 0.4, 8))
	await physics_frame
	await physics_frame
	actor.planner._repath_left = 0.0
	actor.walking = true
	for frame in range(110):
		await physics_frame
	check(actor.position.x < -0.75 and actor.position.y > -0.15, "Unreachable targets across a water gap do not lure the enemy off a ledge")
	actor.walking = false
	actor.queue_free()
	await physics_frame
	# Both real NPC scenes must become nonblocking as soon as defeat starts.
	var player := walker(world, Vector3(-4, 0.1, 0))
	player.name = "Kalaya"
	player.add_to_group("player")
	player.collision_mask = 3
	for scene in [VILLAGER, FISHERMAN]:
		var npc = scene.instantiate()
		npc.position = Vector3(-3, 0.1, 0)
		npc.isReady = false
		world.add_child(npc)
		await physics_frame
		check(player.test_move(player.global_transform, Vector3(2, 0, 0)), "An active enemy is solid in the collision fixture")
		npc.TakeDamage(10000)
		await physics_frame
		await physics_frame
		check(npc.collision_layer == 0 and npc.collision_mask == 1 and not player.test_move(player.global_transform, Vector3(2, 0, 0)), "The player can pass through a defeated %s during cleansing" % npc.name)
		check(not npc.get_node("Area3D").monitoring, "Defeated NPC detection is disabled")
		npc.fade_particles.finished.emit()
		npc.set_physics_process(false)
		await physics_frame
		check(not player.test_move(player.global_transform, Vector3(2, 0, 0)), "The restored NPC remains nonblocking after its transformation")
		npc.queue_free()
		await physics_frame
	world.queue_free()
	await process_frame
	Engine.time_scale = 1.0
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: Obstacle routing, actual pursuit, dynamic obstacles, ledge safety, and both defeated NPC collision states (%d checks; blocked route %.2f ms)." % [checks, search_ms])
	quit(1 if failed else 0)
