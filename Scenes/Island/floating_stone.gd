extends AnimatableBody3D
## A stable moving platform with a soft weight response, never a free physics prop.

@export var bob_phase: float = 0.0
@export var bob_height: float = 0.07
@export var rider_dip: float = 0.2

var occupied: bool = false
var _home: Transform3D
var _rider: CharacterBody3D
var _time: float = 0.0
var _dip: float = 0.0
var _dip_velocity: float = 0.0
var _tilt := Vector3.ZERO
var _active: bool = false


func _ready() -> void:
	_home = transform
	process_physics_priority = -10
	$RiderDetector.body_entered.connect(_on_body_entered)
	$RiderDetector.body_exited.connect(_on_body_exited)
	set_active(false)


func set_active(active: bool) -> void:
	_active = active
	visible = active
	collision_layer = 1 if active else 0
	set_physics_process(active)
	$RiderDetector.set_deferred("monitoring", active)
	if not active:
		_rider = null
		occupied = false


func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.name == "Kalaya":
		_rider = body
		occupied = true


func _on_body_exited(body: Node3D) -> void:
	if body == _rider:
		_rider = null
		occupied = false


func _physics_process(delta: float) -> void:
	_time += delta
	occupied = is_instance_valid(_rider)
	var step := minf(delta, 0.04)
	var desired_dip := rider_dip if occupied else 0.0
	_dip_velocity += ((desired_dip - _dip) * 40.0 - _dip_velocity * 11.0) * step
	_dip = clampf(_dip + _dip_velocity * step, -0.04, rider_dip + 0.06)
	var target_tilt := Vector3.ZERO
	if occupied:
		var foot := to_local(_rider.global_position)
		target_tilt = Vector3(clampf(foot.z, -1.0, 1.0), 0, -clampf(foot.x, -1.0, 1.0)) * 0.045
	_tilt = _tilt.lerp(target_tilt, 1.0 - exp(-5.0 * delta))
	var drift := Vector3(sin(_time * 0.65 + bob_phase) * 0.06, sin(_time * 1.4 + bob_phase) * bob_height - _dip, 0)
	transform = Transform3D(_home.basis * Basis.from_euler(_tilt), _home.origin + drift)
