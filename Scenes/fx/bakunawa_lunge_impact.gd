extends Node3D
## Tiny physics debris and CPU-only smoke, removed together after two seconds.
const LIFETIME := 2.0
var rocks: Array[RigidBody3D] = []
var smoke: CPUParticles3D
var _age := 0.0

func burst(direction: Vector3) -> void:
	add_to_group("bakunawa_lunge_impacts")
	var forward := Vector3(direction.x, 0, direction.z).normalized()
	if forward.length_squared() < 0.01:
		forward = Vector3.FORWARD
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 2.0
	rock_mesh.radial_segments = 7
	rock_mesh.rings = 3
	var physics := PhysicsMaterial.new()
	physics.bounce = 0.22
	physics.friction = 0.85
	for index in range(randi_range(2, 4)):
		var radius := randf_range(0.14, 0.38)
		var rock := RigidBody3D.new()
		rock.name = "ImpactRock%d" % (index + 1)
		rock.collision_layer = 0
		rock.collision_mask = 1
		rock.continuous_cd = true
		rock.mass = radius * 2.0
		rock.physics_material_override = physics
		var collider := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = radius
		collider.shape = shape
		rock.add_child(collider)
		var mesh := MeshInstance3D.new()
		mesh.mesh = rock_mesh
		mesh.scale = Vector3(radius * randf_range(0.9, 1.25), radius * randf_range(0.65, 1.1), radius * randf_range(0.8, 1.2))
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.33, 0.31, 0.3) * randf_range(0.8, 1.25)
		material.roughness = 1.0
		mesh.material_override = material
		rock.add_child(mesh)
		add_child(rock)
		rock.position = Vector3(randf_range(-0.45, 0.45), radius + 0.16, randf_range(-0.4, 0.4))
		rock.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		rock.linear_velocity = forward.rotated(Vector3.UP, randf_range(-0.8, 0.8)) * randf_range(2.5, 5.0) + Vector3.UP * randf_range(3.4, 5.5)
		rock.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
		rocks.append(rock)
	_build_smoke()

func _build_smoke() -> void:
	smoke = CPUParticles3D.new()
	smoke.name = "ImpactSmoke"
	smoke.amount = 24
	smoke.lifetime = 1.5
	smoke.one_shot = true
	smoke.explosiveness = 0.95
	smoke.local_coords = false
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.65
	smoke.direction = Vector3.UP
	smoke.spread = 75.0
	smoke.initial_velocity_min = 0.7
	smoke.initial_velocity_max = 2.0
	smoke.gravity = Vector3(0, 0.3, 0)
	smoke.scale_amount_min = 0.65
	smoke.scale_amount_max = 1.7
	var growth := Curve.new()
	growth.max_value = 2.0
	growth.add_point(Vector2(0, 0.45))
	growth.add_point(Vector2(0.65, 1.5))
	growth.add_point(Vector2(1, 1.8))
	smoke.scale_amount_curve = growth
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.65, 1.0])
	fade.colors = PackedColorArray([Color(0.6, 0.56, 0.53, 0.0), Color(0.6, 0.56, 0.53, 0.4), Color(0.5, 0.48, 0.47, 0.2), Color(0.5, 0.48, 0.47, 0.0)])
	smoke.color_ramp = fade
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.6
	sphere.radial_segments = 7
	sphere.rings = 3
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color.WHITE
	sphere.material = material
	smoke.mesh = sphere
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)
	smoke.position.y = 0.2
	smoke.emitting = true

func _process(delta: float) -> void:
	_age += delta
	if _age > 1.65:
		for rock in rocks:
			(rock.get_child(1) as MeshInstance3D).transparency = clampf((_age - 1.65) / 0.35, 0.0, 1.0)
	if _age >= LIFETIME:
		queue_free()
