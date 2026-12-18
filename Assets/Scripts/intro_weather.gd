extends Node3D
## A sunny opening changes to a storm when Bakunawa's earthquake begins.

@export_range(0.1, 2.0, 0.05) var transition_duration: float = 0.5

var storm_amount: float = 0.0
var _environment: Environment
var _material: ShaderMaterial
var _sun: DirectionalLight3D
var _storm_fog: Color
var _storm_albedo: Color
var _weather_tween: Tween
var _lightning_wait: float = 4.0
var _lightning_time: float = -1.0
var _random := RandomNumberGenerator.new()
var _final_dawn: bool = false
var _final_eclipse: bool = false
var _final_storm_start: float = 0.0


func setup(environment: Environment, red_tint: Color, tint_strength: float) -> void:
	_environment = environment
	_storm_fog = environment.fog_light_color.lerp(red_tint, tint_strength)
	_storm_albedo = environment.volumetric_fog_albedo.lerp(red_tint, tint_strength)
	_environment.sky = _environment.sky.duplicate()
	_material = _environment.sky.sky_material.duplicate() as ShaderMaterial
	_environment.sky.sky_material = _material
	_sun = get_node("../DirectionalLight3D") as DirectionalLight3D
	_sun.rotation_degrees = Vector3(-48, -28, 0)
	_material.set_shader_parameter("sun_direction", _sun.global_basis.z.normalized())
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Preserve detail in sunlit pale meshes and in the brief lightning highlights.
	_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_environment.fog_sky_affect = 0.18
	_random.randomize()
	set_storm_immediate(false)


func set_storm_immediate(storm: bool) -> void:
	if _weather_tween != null and _weather_tween.is_valid():
		_weather_tween.kill()
	_weather_tween = null
	_lightning_time = -1.0
	_lightning_wait = _random.randf_range(3.0, 6.0)
	_apply_weather(1.0 if storm else 0.0)
	set_process(storm)


func begin_storm() -> void:
	if storm_amount >= 0.999 or _weather_tween != null:
		return
	set_process(true)
	_weather_tween = create_tween()
	_weather_tween.tween_method(_apply_weather, storm_amount, 1.0, transition_duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_weather_tween.finished.connect(func(): _weather_tween = null)


func _apply_weather(amount: float, flash: float = 0.0) -> void:
	storm_amount = amount
	_material.set_shader_parameter("storm_amount", amount)
	_material.set_shader_parameter("lightning_flash", flash)
	_sun.light_color = Color(1.0, 0.92, 0.76).lerp(Color(0.57, 0.64, 0.8), amount)
	_sun.light_energy = lerpf(1.15, 0.28, amount) + flash * 0.85
	_environment.ambient_light_color = Color(0.6, 0.76, 1.0).lerp(Color(0.3, 0.22, 0.34), amount)
	_environment.ambient_light_energy = lerpf(0.4, 0.32, amount) + flash * 0.12
	_environment.fog_enabled = true
	_environment.fog_light_color = Color(0.22, 0.3, 0.4).lerp(_storm_fog, amount)
	_environment.volumetric_fog_albedo = Color(0.6, 0.72, 0.82).lerp(_storm_albedo, amount)
	if _final_dawn:
		_environment.fog_light_color = Color(0.36, 0.28, 0.15).lerp(_storm_fog, amount)
	if _final_eclipse:
		_sun.light_energy = 0.0
		_environment.ambient_light_energy = 0.01
		_environment.fog_light_color = Color(0.001, 0.001, 0.003)
		_material.set_shader_parameter("eclipse_amount", 1.0)

func begin_final_dawn() -> void:
	if _weather_tween != null and _weather_tween.is_valid():
		_weather_tween.kill()
	_weather_tween = null
	_final_storm_start = storm_amount
	_final_dawn = true
	_final_eclipse = false
	_lightning_time = -1.0
	set_process(false)
	_material.set_shader_parameter("eclipse_amount", 0.0)


func set_final_dawn_progress(progress: float) -> void:
	var amount := smoothstep(0.0, 1.0, progress)
	_material.set_shader_parameter("dawn_amount", amount)
	_apply_weather(lerpf(_final_storm_start, 0.0, amount))


func show_final_sky(good: bool, duration: float = 3.0) -> void:
	if good:
		begin_final_dawn()
		if duration <= 0.0:
			set_final_dawn_progress(1.0)
		else:
			_weather_tween = create_tween()
			_weather_tween.tween_method(set_final_dawn_progress, 0.0, 1.0, duration)
			_weather_tween.finished.connect(func(): _weather_tween = null)
	else:
		if _weather_tween != null and _weather_tween.is_valid():
			_weather_tween.kill()
		_weather_tween = null
		_final_dawn = false
		_final_eclipse = true
		_lightning_time = -1.0
		set_process(false)
		_material.set_shader_parameter("dawn_amount", 0.0)
		_apply_weather(1.0)


func trigger_lightning() -> void:
	if storm_amount < 0.95:
		return
	_lightning_time = 0.0
	var angle := _random.randf_range(0.0, TAU)
	_material.set_shader_parameter("lightning_direction", Vector3(cos(angle), 0.55, sin(angle)).normalized())


func _process(delta: float) -> void:
	if storm_amount < 0.999:
		return
	if _lightning_time >= 0.0:
		_lightning_time += delta
		var first := exp(-pow((_lightning_time - 0.05) * 38.0, 2.0))
		var second := exp(-pow((_lightning_time - 0.18) * 32.0, 2.0)) * 0.65
		_apply_weather(storm_amount, maxf(first, second))
		if _lightning_time > 0.4:
			_lightning_time = -1.0
			_lightning_wait = _random.randf_range(4.0, 8.0)
			_apply_weather(storm_amount)
	else:
		_lightning_wait -= delta
		if _lightning_wait <= 0.0:
			trigger_lightning()
