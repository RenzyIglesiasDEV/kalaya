extends SceneTree
const IMPACT = preload("res://Scenes/fx/bakunawa_lunge_impact.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(30, 0.2, 30)
	collider.shape = shape
	ground.add_child(collider)
	world.add_child(ground)
	ground.position.y = -0.1
	var impact := IMPACT.new()
	world.add_child(impact)
	impact.burst(Vector3.FORWARD)
	check(impact.rocks.size() >= 2 and impact.rocks.size() <= 4, "Each hit emits two to four rocks")
	check(impact.smoke is CPUParticles3D and impact.smoke.one_shot, "Smoke uses a single CPU particle burst")
	check(impact.smoke.mesh is SphereMesh and impact.smoke.color_ramp.get_color(3).a == 0.0, "Low-poly sphere smoke fades to transparent")
	var starting_heights: Array[float] = []
	var sizes: Array[float] = []
	for rock in impact.rocks:
		starting_heights.append(rock.global_position.y)
		sizes.append((rock.get_child(0).shape as SphereShape3D).radius)
		check(rock.linear_velocity.y > 3.0 and rock.linear_velocity.dot(Vector3.FORWARD) > 1.0, "Rocks launch forward and upward")
	check(not is_equal_approx(sizes[0], sizes[1]), "Rocks have random sizes")
	await create_timer(0.3).timeout
	for index in range(impact.rocks.size()):
		check(impact.rocks[index].global_position.y > starting_heights[index], "Physics debris initially rises")
	await create_timer(1.2).timeout
	for rock in impact.rocks:
		check(rock.global_position.y < 1.0, "Gravity brings the rocks back toward the ground")
	await create_timer(0.65).timeout
	check(not is_instance_valid(impact) and get_nodes_in_group("bakunawa_lunge_impacts").is_empty(), "Rocks and smoke clean themselves up after two seconds")
	world.queue_free()
	await process_frame
	if not failed:
		print("PASS: Two to four varied physics rocks launch forward, rise, fall, and disappear after two seconds alongside fading CPU sphere smoke.")
	quit(1 if failed else 0)
