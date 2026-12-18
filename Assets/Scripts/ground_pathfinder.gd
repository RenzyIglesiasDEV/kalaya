extends RefCounted
## Small collision-sampled A* routes work on the existing islands without a navmesh.
## Runtime searches share a small frame budget; valid routes stay cached.

const MAX_VISITS := 192
const MAX_STEP := 0.4
const MAX_DROP := 0.55
const SEARCH_BUDGET_USEC := 1500
const STEERING_INTERVAL := 0.08
const NEIGHBORS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
static var _pending_searches: Array[WeakRef] = []
static var _pending_index := 0
static var _search_frame := -1
var _actor: CharacterBody3D
var _probe := CapsuleShape3D.new()
var _ground_query := PhysicsRayQueryParameters3D.new()
var _body_query := PhysicsShapeQueryParameters3D.new()
var _prefer_high_ray := false
var _radius := 0.3
var _center_height := 0.7
var _floor_offset := 0.0
var _cell_size := 0.7
var _repath_left := 0.0
var _goal := Vector3.INF
var _path := PackedVector3Array()
var _waypoint := 0
var _origin := Vector3.ZERO
var _samples: Dictionary = {}
var _sample_heights: Dictionary = {}
var _steering_left := 0.0
var _cached_direction := Vector3.ZERO
var _searching := false
var _queued := false
var _search_goal := Vector3.ZERO
var _search_stage := 0
var _direct_from := Vector3.ZERO
var _direct_to := Vector3.ZERO
var _direct_previous := Vector3.ZERO
var _direct_steps := 0
var _direct_index := 0
var _open: Array[Vector2i] = []
var _closed: Dictionary = {}
var _previous: Dictionary = {}
var _costs: Dictionary = {}
var _target := Vector2i.ZERO
var _best := Vector2i.ZERO
var _best_distance := INF
var _visits := 0

func setup(actor: CharacterBody3D) -> void:
	_actor = actor
	var collider := actor.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var height := 1.4
	if collider != null and collider.shape is CapsuleShape3D:
		var scale := collider.global_basis.get_scale().abs()
		_radius = collider.shape.radius * maxf(scale.x, scale.z)
		height = collider.shape.height * scale.y
		_center_height = collider.global_position.y - actor.global_position.y
	_floor_offset = _center_height - height * 0.5
	_probe.radius = _radius + 0.035
	_probe.height = maxf(_probe.radius * 2.0, height - 0.12)
	_cell_size = maxf(0.65, _radius * 1.8)
	_ground_query.collision_mask = 1
	_ground_query.exclude = [actor.get_rid()]
	_body_query.shape = _probe
	_body_query.collision_mask = 1
	_body_query.exclude = [actor.get_rid()]
	reset()

func reset() -> void:
	_repath_left = 0.0
	_goal = Vector3.INF
	_path.clear()
	_waypoint = 0
	_searching = false
	_steering_left = 0.0
	_cached_direction = Vector3.ZERO

func direction_to(destination: Vector3, delta: float) -> Vector3:
	_repath_left -= delta
	_steering_left -= delta
	var goal_changed := not _goal.is_finite() or _flat_distance(destination, _goal) > _cell_size
	var route_ended := _waypoint >= _path.size() and _flat_distance(_actor.global_position, destination) > 0.25
	if not _searching and _repath_left <= 0.0 and (_path.is_empty() or goal_changed or route_ended):
		_begin_search(destination)
		if not _queued:
			_queued = true
			_pending_searches.append(weakref(self))
	_pump_searches()
	var previous_waypoint := _waypoint
	while _waypoint < _path.size() and _flat_distance(_actor.global_position, _path[_waypoint]) < 0.18:
		_waypoint += 1
	if _waypoint >= _path.size():
		return Vector3.ZERO
	if _waypoint != previous_waypoint:
		_steering_left = 0.0
	if _steering_left > 0.0:
		return _cached_direction
	var direction := _path[_waypoint] - _actor.global_position
	direction.y = 0.0
	direction = direction.normalized()
	var separated := _separate(direction)
	var speed := maxf(3.0, Vector2(_actor.velocity.x, _actor.velocity.z).length())
	var lookahead := maxf(_radius, speed * (STEERING_INTERVAL + delta) + 0.06)
	_steering_left = STEERING_INTERVAL
	if _segment_clear(_actor.global_position, _actor.global_position + separated * lookahead):
		_cached_direction = separated
		return separated
	if not separated.is_equal_approx(direction) and _segment_clear(_actor.global_position, _actor.global_position + direction * lookahead):
		_cached_direction = direction
		return direction
	# Stop at a changed obstacle, then request another budgeted search.
	_path.clear()
	_cached_direction = Vector3.ZERO
	_repath_left = maxf(_repath_left, 0.12)
	return Vector3.ZERO

static func _pump_searches() -> void:
	var frame := Engine.get_physics_frames()
	if frame == _search_frame:
		return
	_search_frame = frame
	var deadline := Time.get_ticks_usec() + SEARCH_BUDGET_USEC
	# Round robin gives every waiting actor progress without one full A* spike.
	while not _pending_searches.is_empty() and Time.get_ticks_usec() < deadline:
		_pending_index %= _pending_searches.size()
		var planner = _pending_searches[_pending_index].get_ref()
		if planner == null or not planner._searching:
			if planner != null:
				planner._queued = false
			_pending_searches.remove_at(_pending_index)
			continue
		planner._search_step()
		if not planner._searching:
			planner._queued = false
			_pending_searches.remove_at(_pending_index)
		else:
			_pending_index += 1

func _begin_search(destination: Vector3) -> void:
	_goal = destination
	_search_goal = destination
	_searching = true
	_search_stage = 0
	_repath_left = 0.4 + float(_actor.get_instance_id() % 7) * 0.02

func _search_step() -> void:
	if not is_instance_valid(_actor):
		_finish_search(PackedVector3Array())
		return
	if _search_stage == 0:
		var start := _ground(_actor.global_position, _actor.global_position.y)
		if not start.is_finite():
			_finish_search(PackedVector3Array())
			return
		var goal := _ground(_search_goal, start.y)
		if goal.is_finite():
			_direct_from = start
			_direct_to = goal
			_direct_previous = start
			_direct_steps = maxi(1, ceili(_flat_distance(start, goal) / maxf(0.18, _radius)))
			_direct_index = 1
			_search_stage = 1
		else:
			_start_astar(start)
		return
	if _search_stage == 1:
		var point := _ground(_direct_from.lerp(_direct_to, float(_direct_index) / _direct_steps), _direct_previous.y)
		if not point.is_finite() or not _body_clear(point):
			_start_astar(_direct_from)
			return
		_direct_previous = point
		_direct_index += 1
		if _direct_index > _direct_steps:
			_finish_search(PackedVector3Array([_direct_to]))
		return
	if _open.is_empty() or _visits >= MAX_VISITS:
		_finish_search(_reconstruct(_best) if _best != Vector2i.ZERO else PackedVector3Array())
		return
	var lowest := 0
	var score := INF
	for index in range(_open.size()):
		var candidate_score: float = _costs[_open[index]] + Vector2(_open[index] - _target).length()
		if candidate_score < score:
			score = candidate_score
			lowest = index
	var current: Vector2i = _open[lowest]
	_open.remove_at(lowest)
	_closed[current] = true
	_visits += 1
	var current_point: Vector3 = _samples[current]
	var distance := Vector2(current - _target).length()
	if distance < _best_distance:
		_best = current
		_best_distance = distance
	if current == _target:
		_finish_search(_reconstruct(current))
		return
	var bound := maxi(absi(_target.x), absi(_target.y)) + 5
	for offset: Vector2i in NEIGHBORS:
		var next := current + offset
		if _closed.has(next) or absi(next.x) > bound or absi(next.y) > bound:
			continue
		var point := _sample(next, current_point.y)
		if not point.is_finite():
			continue
		if offset.x != 0 and offset.y != 0:
			var side_a := _sample(current + Vector2i(offset.x, 0), current_point.y)
			var side_b := _sample(current + Vector2i(0, offset.y), current_point.y)
			if not side_a.is_finite() or not side_b.is_finite():
				continue
		if not _segment_clear(current_point, point):
			continue
		var cost: float = _costs[current] + Vector2(offset).length()
		if cost < float(_costs.get(next, INF)):
			_costs[next] = cost
			_previous[next] = current
			if not _open.has(next):
				_open.append(next)

func _start_astar(start: Vector3) -> void:
	_search_stage = 2
	_origin = start
	_samples.clear()
	_sample_heights.clear()
	_samples[Vector2i.ZERO] = start
	_target = Vector2i(roundi((_search_goal.x - start.x) / _cell_size), roundi((_search_goal.z - start.z) / _cell_size))
	_open.assign([Vector2i.ZERO])
	_closed.clear()
	_previous.clear()
	_costs.clear()
	_costs[Vector2i.ZERO] = 0.0
	_best = Vector2i.ZERO
	_best_distance = Vector2(_target).length()
	_visits = 0

func _finish_search(path: PackedVector3Array) -> void:
	_searching = false
	_path = path
	_waypoint = 0
	_steering_left = 0.0
	_cached_direction = Vector3.ZERO
	_repath_left = maxf(_repath_left, 0.25 if not path.is_empty() else 0.85)

func find_path(destination: Vector3) -> PackedVector3Array:
	# Explicit synchronous queries are for probes/tests; movement uses the queue.
	_begin_search(destination)
	while _searching:
		_search_step()
	return _path

func walkable_destination(candidate: Vector3) -> Vector3:
	var point := _ground(candidate, _actor.global_position.y)
	return point if point.is_finite() and _body_clear(point) else Vector3.INF

func _reconstruct(cell: Vector2i) -> PackedVector3Array:
	var path := PackedVector3Array()
	while cell != Vector2i.ZERO:
		path.append(_samples[cell])
		cell = _previous[cell]
	path.reverse()
	return path

func _sample(cell: Vector2i, reference_y: float) -> Vector3:
	if _samples.has(cell):
		var cached: Vector3 = _samples[cell]
		if cached.is_finite() or absf(reference_y - float(_sample_heights.get(cell, reference_y))) < 0.25:
			return cached
	var candidate := _origin + Vector3(cell.x * _cell_size, 0.0, cell.y * _cell_size)
	var point := _ground(candidate, reference_y)
	if point.is_finite() and _body_clear(point):
		_samples[cell] = point
		return point
	_samples[cell] = Vector3.INF
	_sample_heights[cell] = reference_y
	return Vector3.INF

func _ground(point: Vector3, reference_y: float) -> Vector3:
	var floor_y := reference_y + _floor_offset
	_ground_query.from = Vector3(point.x, floor_y + (8.0 if _prefer_high_ray else MAX_STEP + 0.1), point.z)
	_ground_query.to = Vector3(point.x, floor_y - MAX_DROP - 0.1, point.z)
	var space := _actor.get_world_3d().direct_space_state
	var hit := space.intersect_ray(_ground_query)
	var valid: bool = not hit.is_empty() and hit.normal.y >= cos(_actor.floor_max_angle) and absf(hit.position.y - floor_y) <= MAX_DROP
	if not valid:
		# Learn which ray the imported terrain accepts, avoiding two rays per probe.
		_ground_query.from.y = floor_y + (MAX_STEP + 0.1 if _prefer_high_ray else 8.0)
		hit = space.intersect_ray(_ground_query)
		if not hit.is_empty() and hit.normal.y >= cos(_actor.floor_max_angle) and absf(hit.position.y - floor_y) <= MAX_DROP:
			_prefer_high_ray = not _prefer_high_ray
	if hit.is_empty() or hit.normal.y < cos(_actor.floor_max_angle) or absf(hit.position.y - floor_y) > MAX_DROP:
		return Vector3.INF
	return Vector3(point.x, hit.position.y - _floor_offset + 0.025, point.z)

func _body_clear(point: Vector3) -> bool:
	_body_query.transform.origin = point + Vector3.UP * _center_height
	return _actor.get_world_3d().direct_space_state.intersect_shape(_body_query, 1).is_empty()

func _segment_clear(from: Vector3, to: Vector3) -> bool:
	var steps := maxi(1, ceili(_flat_distance(from, to) / maxf(0.18, _radius)))
	var previous := from
	for index in range(1, steps + 1):
		var point := _ground(from.lerp(to, float(index) / steps), previous.y)
		if not point.is_finite() or not _body_clear(point):
			return false
		previous = point
	return true

func _separate(direction: Vector3) -> Vector3:
	var push := Vector3.ZERO
	for peer in _actor.get_tree().get_nodes_in_group("enemy"):
		if peer == _actor or not peer is CharacterBody3D:
			continue
		var away: Vector3 = _actor.global_position - peer.global_position
		if absf(away.y) > 1.0:
			continue
		away.y = 0.0
		var distance := away.length()
		var spacing := _radius * 2.0 + 0.3
		if distance > 0.001 and distance < spacing:
			push += away / distance * (1.0 - distance / spacing)
	return (direction + push * 0.85).normalized()

func has_line_of_sight(target: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(_actor.global_position + Vector3.UP * _center_height, target.global_position + Vector3.UP * _center_height, 1, [_actor.get_rid()])
	return _actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func make_non_blocking(actor: CharacterBody3D) -> void:
	# Keep the ground collider while removing all combat/player interactions.
	actor.collision_layer = 0
	actor.collision_mask = 1
	for area in actor.find_children("*", "Area3D", true, false):
		area.set_deferred("monitoring", false)
		area.set_deferred("monitorable", false)
		area.set_deferred("collision_layer", 0)
		area.set_deferred("collision_mask", 0)
	var player := actor.get_tree().get_first_node_in_group("player") as PhysicsBody3D
	if player == null:
		player = actor.get_tree().root.find_child("Kalaya", true, false) as PhysicsBody3D
	if player != null:
		actor.add_collision_exception_with(player)
		player.add_collision_exception_with(actor)
