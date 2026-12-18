extends CanvasLayer
## A hit flashes the edges; critical health keeps a slow, soft red pulse.

const SHADER = preload("res://Assets/Shaders/damage_vignette.gdshader")
const CRITICAL_HEALTH_RATIO := 0.25
const HIT_FADE_SECONDS := 0.8
const HEARTBEAT_SECONDS := 1.25

var vignette: ColorRect
var intensity := 0.0
var _player: CharacterBody3D
var _material: ShaderMaterial
var _impact := 0.0
var _critical := 0.0
var _pulse_time := 0.0


func setup(player: CharacterBody3D) -> void:
	name = "DamageFeedback"
	layer = 105
	_player = player
	vignette = ColorRect.new()
	vignette.name = "DamageVignette"
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	vignette.material = _material
	add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func flash(damage: float) -> void:
	if damage <= 0.0:
		return
	var severity := clampf(damage / maxf(float(_player.MaxHP), 1.0), 0.0, 1.0)
	_impact = maxf(_impact, lerpf(0.58, 0.9, severity))
	_update_feedback(0.0)


func _process(delta: float) -> void:
	_update_feedback(delta / maxf(Engine.time_scale, 0.001))


func _update_feedback(real_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if not _player.GAME_STARTED or _player.is_dead or _player.ending_active:
		_impact = 0.0
		_critical = 0.0
		_pulse_time = 0.0
		_set_intensity(0.0)
		return
	_impact = move_toward(_impact, 0.0, real_delta / HIT_FADE_SECONDS)
	var health_ratio := clampf(float(_player.HP) / maxf(float(_player.MaxHP), 1.0), 0.0, 1.0)
	var target := 1.0 if health_ratio <= CRITICAL_HEALTH_RATIO else 0.0
	_critical = move_toward(_critical, target, real_delta * 3.0)
	_pulse_time = fmod(_pulse_time + real_delta, HEARTBEAT_SECONDS)
	var pulse := (sin(_pulse_time / HEARTBEAT_SECONDS * TAU) + 1.0) * 0.5
	var severity := 1.0 - clampf(health_ratio / CRITICAL_HEALTH_RATIO, 0.0, 1.0)
	var warning := _critical * lerpf(0.30, 0.52, severity) * lerpf(0.75, 1.25, pulse)
	_set_intensity(minf(0.9, _impact + warning))


func _set_intensity(value: float) -> void:
	intensity = value
	_material.set_shader_parameter("intensity", intensity)
	visible = intensity > 0.001
