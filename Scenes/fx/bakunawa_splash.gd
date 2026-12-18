extends CPUParticles3D
## A single world-space burst where Bakunawa first breaks the water surface.

signal burst_started

@export_node_path("Node3D") var head_target_path: NodePath = ^"../Bakunawa/HeadTarget"
@export_node_path("MeshInstance3D") var water_mesh_path: NodePath = ^"../../Water/Water"

var has_burst: bool = false
var _armed: bool = false
var _cancelled: bool = false

@onready var _head_target := get_node_or_null(head_target_path) as Node3D
@onready var _water_mesh := get_node_or_null(water_mesh_path) as MeshInstance3D
@onready var water_splash_audio: AudioStreamPlayer = $WaterSplashAudio
@onready var dragon_upward_audio: AudioStreamPlayer = $DragonUpwardAudio


func _ready() -> void:
	emitting = false
	set_process(false)


func arm_emergence() -> void:
	if has_burst or _cancelled or not is_instance_valid(_head_target) or not is_instance_valid(_water_mesh):
		return
	_armed = true
	show()
	set_process(true)
	_check_for_emergence()


func _process(_delta: float) -> void:
	if _armed:
		_check_for_emergence()


func _check_for_emergence() -> void:
	# The water is a shallow box; use its top surface rather than its origin.
	var water_y := _water_mesh.global_position.y + _water_mesh.global_basis.y.length() * 0.5
	if _head_target.global_position.y < water_y:
		return
	global_position = Vector3(_head_target.global_position.x, water_y + 0.08, _head_target.global_position.z)
	has_burst = true
	_armed = false
	set_process(false)
	# World coordinates leave the spray at the sea while the dragon climbs away.
	restart()
	emitting = true
	water_splash_audio.play()
	dragon_upward_audio.play()
	burst_started.emit()


func cancel_emergence() -> void:
	_cancelled = true
	_armed = false
	set_process(false)
	emitting = false
	water_splash_audio.stop()
	dragon_upward_audio.stop()
	hide()
