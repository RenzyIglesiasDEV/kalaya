@tool
extends SkeletonModifier3D
## Move HeadTarget. The head leads and the connected body follows its world-space path.
## A modifier keeps the editor preview transient instead of saving generated bone poses.

@export var head_target_path: NodePath = ^"../../../HeadTarget"
@export var head_bone: StringName = &"HEad"
@export var tail_bone: StringName = &"HEad.012"
@export var preview_in_editor: bool = true

@export_group("Body Flow")
@export_range(1.0, 30.0, 0.1) var follow_response: float = 12.0
@export_range(15.0, 70.0, 1.0, "degrees") var max_bend_degrees: float = 38.0
@export_range(0.01, 0.3, 0.01) var trail_point_spacing: float = 0.06
@export_range(0.0, 1.0, 0.01) var wave_amplitude: float = 0.32
@export_range(0.0, 0.5, 0.01) var vertical_wave_amplitude: float = 0.12
@export_range(0.1, 2.0, 0.05) var wave_frequency: float = 0.65
@export_range(0.5, 3.0, 0.05) var body_waves: float = 1.25
@export_range(0.0, 1.0, 0.01) var idle_motion: float = 0.22
@export_range(0.0, 40.0, 1.0, "degrees") var turn_bank_degrees: float = 16.0

var head_forward := Vector3.FORWARD

var _skeleton: Skeleton3D
var _target: Node3D
var _mesh: MeshInstance3D
var _bones: Array[int] = []
var _rests: Array[Transform3D] = []
var _frame_offsets: Array[Basis] = []
var _distances: Array[float] = []
var _lengths: Array[float] = []
var _points: Array[Vector3] = []
var _trail: Array[Vector3] = []
var _body_length: float = 0.0
var _last_head := Vector3.ZERO
var _last_scale := Vector3.ONE
var _head_up := Vector3.UP
var _phase: float = 0.0
var _motion: float = 0.0
var _bank: float = 0.0
var death_falling := false
var _death_velocity: Array[Vector3] = []
var _death_water_y := 0.0


func _process_modification_with_delta(delta: float) -> void:
	if Engine.is_editor_hint() and not preview_in_editor:
		return
	if _bones.is_empty():
		if not _initialize_chain():
			return
	if death_falling:
		_advance_death_fall(delta)
		_apply_pose()
		return
	if not is_instance_valid(_target):
		return
	var scale_now := _skeleton.global_basis.get_scale()
	if not scale_now.is_equal_approx(_last_scale):
		_initialize_chain()
	var head := _target.global_position
	# Large scene relocations should carry the entire dragon, never leave a stretched tail.
	if head.distance_to(_last_head) > _body_length * 2.0:
		_seed_body()
	var step := clampf(delta, 0.0, 0.05)
	_update_heading(head, step)
	_record_trail(head)
	_phase = fmod(_phase + step * TAU * wave_frequency, TAU)
	_solve_body(head, step)
	_apply_pose()
	_last_head = head


func _initialize_chain() -> bool:
	death_falling = false
	_death_velocity.clear()
	_skeleton = get_skeleton()
	_target = get_node_or_null(head_target_path) as Node3D
	_mesh = _skeleton.get_node_or_null("Plane") as MeshInstance3D if _skeleton != null else null
	_bones.clear()
	_rests.clear()
	_frame_offsets.clear()
	_distances.clear()
	_lengths.clear()
	_body_length = 0.0
	if _skeleton == null or _target == null:
		return false
	# Walk upward from the tail, so adding a jaw/horn branch cannot steal the body chain.
	var first := _skeleton.find_bone(head_bone)
	var bone := _skeleton.find_bone(tail_bone)
	if first == -1 or bone == -1:
		return false
	while bone != -1:
		_bones.push_front(bone)
		if bone == first:
			break
		bone = _skeleton.get_bone_parent(bone)
	if _bones.size() < 2 or _bones[0] != first:
		_bones.clear()
		return false
	for index in _bones:
		_rests.append(_skeleton.get_bone_global_rest(index))
	var world := _skeleton.global_transform
	var up := world.basis.y.normalized()
	for i in range(_bones.size()):
		var rest_world := world * _rests[i]
		var backward: Vector3
		if i < _bones.size() - 1:
			backward = world.basis * (_rests[i + 1].origin - _rests[i].origin)
		else:
			backward = world.basis * (_rests[i].origin - _rests[i - 1].origin)
		_frame_offsets.append(_make_frame(backward.normalized(), up).inverse() * rest_world.basis)
		if i > 0:
			var segment := (world.basis * (_rests[i].origin - _rests[i - 1].origin)).length()
			_lengths.append(segment)
			_body_length += segment
		_distances.append(_body_length)
	_last_scale = world.basis.get_scale()
	_seed_body()
	return true


func begin_death_fall(water_y: float, direction: Vector3) -> void:
	if _points.is_empty() and not _initialize_chain():
		return
	death_falling = true
	_death_water_y = water_y
	_death_velocity.clear()
	var seaward := Vector3(direction.x, 0, direction.z).normalized()
	for index in range(_points.size()):
		_death_velocity.append(seaward * 4.0 + Vector3.DOWN * (0.5 + float(index) * 0.04))
	_motion = 0.0


func is_death_submerged() -> bool:
	if not death_falling:
		return false
	for point in _points:
		if point.y > _death_water_y - 2.5:
			return false
	return true


func _advance_death_fall(delta: float) -> void:
	# Every segment is free to fall. The living head-follow solver would leave
	# the airborne tail suspended, so use an unanchored length-constrained chain.
	var steps := maxi(1, ceili(minf(delta, 0.1) / (1.0 / 60.0)))
	var step := minf(delta, 0.1) / steps
	if step <= 0.0:
		return
	for substep in range(steps):
		var previous := _points.duplicate()
		for index in range(_points.size()):
			var velocity := _death_velocity[index]
			if _points[index].y < _death_water_y:
				velocity = velocity.lerp(Vector3(0, -4.0, 0), 1.0 - exp(-2.2 * step))
			else:
				velocity += Vector3.DOWN * 18.0 * step
				velocity *= exp(-0.08 * step)
			_points[index] += velocity * step
		# Share corrections between both joints; no bone stays pinned in the sky.
		for iteration in range(18):
			for index in range(1, _points.size()):
				var separation := _points[index] - _points[index - 1]
				var distance := separation.length()
				if distance > 0.00001:
					var correction := separation * ((distance - _lengths[index - 1]) / distance) * 0.5
					_points[index - 1] += correction
					_points[index] -= correction
		for index in range(_points.size()):
			_death_velocity[index] = (_points[index] - previous[index]) / step
	head_forward = (_points[0] - _points[1]).normalized()
	_target.global_position = _points[0]
	_bank = lerpf(_bank, 0.9, 1.0 - exp(-1.5 * delta))
	_last_head = _points[0]


func _seed_body() -> void:
	_points.clear()
	_trail.clear()
	var world := _skeleton.global_transform
	var offset := _target.global_position - world * _rests[0].origin
	for rest in _rests:
		_points.append(world * rest.origin + offset)
	head_forward = (_points[0] - _points[1]).normalized()
	_head_up = _make_frame(-head_forward, world.basis.y.normalized()).y
	_last_head = _target.global_position
	_motion = 0.0
	_bank = 0.0
	# Seed the whole imported silhouette, not thirteen sparse history samples.
	_trail.append(_points[0])
	var spacing := maxf(trail_point_spacing, 0.01)
	for i in range(1, _points.size()):
		var count := maxi(1, ceili(_lengths[i - 1] / spacing))
		for j in range(1, count + 1):
			_trail.append(_points[i - 1].lerp(_points[i], float(j) / count))


func _update_heading(head: Vector3, delta: float) -> void:
	var displacement := head - _last_head
	var blend := 1.0 - exp(-6.0 * delta)
	var speed := displacement.length() / maxf(delta, 0.0001)
	_motion = lerpf(_motion, clampf(speed / 6.0, 0.0, 1.0), blend)
	var bank_target := 0.0
	if displacement.length_squared() > 0.00000001:
		var desired := displacement.normalized()
		var old_forward := head_forward
		head_forward = _limit_direction(head_forward, desired, 3.5 * delta)
		var turn := old_forward.cross(head_forward).dot(_head_up) / maxf(delta, 0.0001)
		bank_target = -clampf(turn, -1.0, 1.0) * deg_to_rad(turn_bank_degrees)
	# Parallel-transport the up axis through dives/vertical climbs without roll flips.
	var transported_up := _make_frame(-head_forward, _head_up).y
	var target_up := _make_frame(-head_forward, _target.global_basis.y.normalized()).y
	_head_up = transported_up.lerp(target_up, blend * 0.25).normalized()
	_bank = lerpf(_bank, bank_target, blend)


func _record_trail(head: Vector3) -> void:
	var anchor := _trail[0]
	var distance := anchor.distance_to(head)
	var spacing := maxf(trail_point_spacing, 0.01)
	# Keep a fixed anchor until spacing is reached. Tiny per-frame moves must accumulate.
	if distance >= spacing:
		var direction := anchor.direction_to(head)
		var count := mini(floori(distance / spacing), 2048)
		for i in range(1, count + 1):
			_trail.push_front(anchor + direction * spacing * i)
	var traveled := head.distance_to(_trail[0])
	for i in range(1, _trail.size()):
		traveled += _trail[i - 1].distance_to(_trail[i])
		if traveled > _body_length * 1.5 + spacing * 2.0:
			_trail.resize(i + 1)
			break


func _sample_trail(distance: float) -> Vector3:
	var previous := _target.global_position
	for point in _trail:
		var segment := previous.distance_to(point)
		if segment > 0.000001:
			if distance <= segment:
				return previous.lerp(point, distance / segment)
			distance -= segment
		previous = point
	var backward := (_trail[-1] - _trail[-2]).normalized()
	return previous + backward * distance


func _solve_body(head: Vector3, delta: float) -> void:
	_points[0] = head
	var backward := -head_forward
	var amplitude := lerpf(idle_motion, 1.0, _motion)
	for i in range(1, _points.size()):
		var fraction := _distances[i] / _body_length
		var desired := _sample_trail(_distances[i])
		var tangent := _sample_trail(_distances[i] + 0.1) - _sample_trail(maxf(0.0, _distances[i] - 0.1))
		var frame := _make_frame(tangent.normalized(), _head_up)
		var envelope := smoothstep(0.0, 0.35, fraction) * amplitude
		var wave := _phase - fraction * TAU * body_waves
		desired += frame.x * sin(wave) * wave_amplitude * envelope
		desired += frame.y * sin(wave * 0.85 + 0.7) * vertical_wave_amplitude * envelope
		# The tail responds more slowly than the neck. Resolve exact segment lengths
		# after damping; independently positioning bones would stretch the skinned mesh.
		var response := follow_response * lerpf(1.0, 0.45, fraction)
		var relaxed := _points[i].lerp(desired, 1.0 - exp(-response * delta))
		var direction := relaxed - _points[i - 1]
		if direction.length_squared() < 0.000001:
			direction = backward
		direction = _limit_direction(backward, direction.normalized(), deg_to_rad(max_bend_degrees))
		_points[i] = _points[i - 1] + direction * _lengths[i - 1]
		backward = direction


func _apply_pose() -> void:
	var inverse := _skeleton.global_transform.affine_inverse()
	var up := _head_up
	var bounds := AABB(inverse * _points[0], Vector3.ZERO)
	for i in range(_bones.size()):
		var direction: Vector3
		if i < _bones.size() - 1:
			direction = (_points[i + 1] - _points[i]).normalized()
		else:
			direction = (_points[i] - _points[i - 1]).normalized()
		var frame := _make_frame(direction, up)
		up = frame.y
		var bank := _bank * (1.0 - float(i) / _bones.size() * 0.6)
		var basis := Basis(direction, bank) * frame * _frame_offsets[i]
		_skeleton.set_bone_global_pose(_bones[i], inverse * Transform3D(basis, _points[i]))
		bounds = bounds.expand(inverse * _points[i])
	if _mesh != null:
		# Skinning can leave the imported mesh bounds, even when the root stays still.
		_mesh.custom_aabb = bounds.grow(2.0)


func _make_frame(backward: Vector3, up: Vector3) -> Basis:
	if backward.length_squared() < 0.000001:
		backward = -head_forward
	var side := up.cross(backward)
	if side.length_squared() < 0.000001:
		var fallback := Vector3.RIGHT if absf(backward.x) < 0.9 else Vector3.FORWARD
		side = fallback.cross(backward)
	side = side.normalized()
	return Basis(side, backward.cross(side).normalized(), backward)


func _limit_direction(from: Vector3, to: Vector3, max_angle: float) -> Vector3:
	var angle := acos(clampf(from.dot(to), -1.0, 1.0))
	if angle <= max_angle or angle < 0.00001:
		return to
	var axis := from.cross(to)
	if axis.length_squared() < 0.000001:
		axis = _make_frame(from, _head_up).y
	return from.rotated(axis.normalized(), max_angle).normalized()
