extends "res://tests/enemy_pathfinding_test.gd"

class TrackingPlanner extends "res://Assets/Scripts/ground_pathfinder.gd":
	var searches := 0
	func _begin_search(destination: Vector3) -> void:
		searches += 1
		super._begin_search(destination)

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	block(world, Vector3(0, -0.2, 0), Vector3(24, 0.4, 24))
	block(world, Vector3(0, 1, 0), Vector3(0.8, 2, 4))
	var actors: Array[Walker] = []
	for index in range(8):
		var actor := walker(world, Vector3(-3, 0.1, (index - 4) * 0.05))
		var planner := TrackingPlanner.new()
		planner.setup(actor)
		actor.planner = planner
		actor.goal = Vector3(3, 0, 0)
		actors.append(actor)
	for frame in range(3):
		await physics_frame
	# Request several blocked routes in the same frame, then replace one request.
	for actor in actors:
		actor.planner.direction_to(actor.goal, 1.0 / 60.0)
	var changed := actors[-1]
	changed.planner.reset()
	changed.goal = Vector3(-4, 0, -1)
	for actor in actors:
		actor.walking = true
	# Queue ownership must not keep a deleted actor's planner alive.
	var transient := walker(world, Vector3(-4, 0.1, 1))
	transient.planner.direction_to(Vector3(4, 0, -1), 1.0 / 60.0)
	var planner_reference: WeakRef = weakref(transient.planner)
	transient.queue_free()
	Engine.time_scale = 4.0
	for frame in range(230):
		await physics_frame
		var arrived := true
		for actor in actors:
			arrived = arrived and actor.position.distance_to(actor.goal) < 0.3
		if arrived:
			break
	for index in range(actors.size()):
		check(actors[index].position.distance_to(actors[index].goal) < 0.3, "Queued route %d completes without starving another actor" % index)
	check(changed.position.x < -3.5, "A cancelled route cannot overwrite its replacement")
	check(planner_reference.get_ref() == null, "Queued work releases a deleted actor")
	var searches: Array[int] = []
	for actor in actors:
		searches.append(actor.planner.searches)
	await create_timer(1.0).timeout
	for index in range(actors.size()):
		check(actors[index].planner.searches == searches[index], "A completed static route does not trigger periodic searches")
	var moving := actors[0]
	moving.goal += Vector3(0, 0, 1.5)
	for frame in range(100):
		await physics_frame
		if moving.position.distance_to(moving.goal) < 0.3:
			break
	check(moving.planner.searches > searches[0] and moving.position.distance_to(moving.goal) < 0.3, "A moving target still triggers a fresh route")
	Engine.time_scale = 1.0
	world.queue_free()
	await process_frame
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: Shared pathfinding queue, multiple moving actors, cancellation, deleted actors, cached destinations, and moving targets (%d checks)." % checks)
	quit(1 if failed else 0)
