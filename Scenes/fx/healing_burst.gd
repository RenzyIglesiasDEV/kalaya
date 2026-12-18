extends CPUParticles3D
## A single CPU burst of floating plus signs; each potion owns its own short trail.

static var _plus_mesh: ArrayMesh

func _ready() -> void:
	add_to_group("healing_bursts")
	amount = randi_range(7, 10)
	if _plus_mesh == null:
		_plus_mesh = _create_plus_mesh()
	mesh = _plus_mesh
	finished.connect(queue_free)

func burst_at(world_position: Vector3) -> void:
	# World space prevents Kalaya's half scale and movement from shrinking or
	# dragging plus signs that have already been emitted.
	global_transform = Transform3D(Basis.IDENTITY, world_position)
	restart()
	emitting = true

static func _create_plus_mesh() -> ArrayMesh:
	var outline := PackedVector2Array([
		Vector2(-0.021, -0.08), Vector2(0.021, -0.08),
		Vector2(0.021, -0.021), Vector2(0.08, -0.021),
		Vector2(0.08, 0.021), Vector2(0.021, 0.021),
		Vector2(0.021, 0.08), Vector2(-0.021, 0.08),
		Vector2(-0.021, 0.021), Vector2(-0.08, 0.021),
		Vector2(-0.08, -0.021), Vector2(-0.021, -0.021),
	])
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for point in outline:
		vertices.append(Vector3(point.x, point.y, 0.0))
		normals.append(Vector3(0, 0, 1))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(outline)
	var plus := ArrayMesh.new()
	plus.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return plus
