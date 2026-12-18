extends SceneTree

const MAP = preload("res://Scenes/Island/Island.tscn")
const PROFILE_SAVES = preload("res://Assets/Scripts/profile_saves.gd")

var _checks: int = 0
var _directory: String
var _failed: bool = false
var _splash_bursts: int = 0


func _initialize() -> void:
	run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		if not _failed:
			push_error(message)
		_failed = true


func _create_map() -> Node3D:
	var island := MAP.instantiate() as Node3D
	island.profile_saves = PROFILE_SAVES.new(_directory)
	root.add_child(island)
	current_scene = island
	island.set_process(false)
	island.intro_active = true
	return island


func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	_directory = "res://.godot/bakunawa_intro_test_%d" % Time.get_ticks_usec()
	_check(DirAccess.make_dir_recursive_absolute(_directory) == OK, "Temporary save directory")
	var island = _create_map()
	await process_frame
	await process_frame
	var dragon = island.Bakunawa
	var solver = dragon.body_follower
	var moon := island.get_node("MOONS/Moon_1") as Node3D
	var moon_center := moon.global_position
	var root_start: Transform3D = dragon.global_transform
	_check(not dragon.visible and dragon.process_mode == Node.PROCESS_MODE_DISABLED and not solver.active, "Bakunawa waits hidden with its rig disabled before appearing")
	var weather = island.get_node("IntroWeather")
	_check(is_zero_approx(weather.storm_amount) and island.get_node("DirectionalLight3D").light_energy > 1.0, "Opening starts in bright morning sunlight")
	var fires := get_nodes_in_group("island_fire_effects")
	_check(fires.size() == 19, "All nineteen placed fires are registered, including Island 3")
	for fire in fires:
		_check(not fire.visible and not fire.particles.emitting and not fire.fire_audio.playing, "Every fire is hidden, silent, and inactive before the intro")
	_check(island.env.fog_enabled, "The existing fog is visible from the opening")
	var splash := island.get_node("Characters/BakunawaSplash") as CPUParticles3D
	_check(splash != null and not splash.emitting and not splash.has_burst, "A dormant CPU splash sits beside Bakunawa under Characters")
	_check(splash.one_shot and not splash.local_coords, "Water droplets burst once in world coordinates")
	_check(not splash.water_splash_audio.playing and not splash.dragon_upward_audio.playing, "Emergence audio waits with the particles")
	splash.burst_started.connect(func():
		_splash_bursts += 1
		_check(splash.water_splash_audio.playing and splash.dragon_upward_audio.playing and splash.emitting, "Both emergence sounds start on the same event as the CPU water burst")
		_check(dragon._splash_trauma > 0.9 and absf(dragon.dragon_camera.h_offset) > dragon.flight_camera_shake_strength, "The splash event immediately adds a stronger camera jolt")
	)
	_check(get_nodes_in_group("post_intro_fire_lights").size() == 2, "Standalone fire lights were included in the scan")
	for light in get_nodes_in_group("post_intro_fire_lights"):
		_check(not light.visible, "Standalone torch lights are off before the intro")
	var original_density: float = island.env.fog_density
	var original_energy: float = island.env.fog_light_energy
	var original_color: Color = island.env.fog_light_color
	island.StartShake()
	_check(weather._weather_tween != null, "Starting the earthquake begins the sky transition")
	weather._weather_tween.custom_step(0.25)
	_check(weather.storm_amount > 0.1 and weather.storm_amount < 0.9, "Sky and sunlight blend smoothly halfway through the half-second transition")
	weather._weather_tween.custom_step(0.26)
	_check(is_equal_approx(weather.storm_amount, 1.0) and island.get_node("DirectionalLight3D").light_energy < 0.4, "The storm is fully dim after half a second")
	weather.trigger_lightning()
	weather._process(0.05)
	_check(float(weather._material.get_shader_parameter("lightning_flash")) > 0.9, "Lightning illuminates the storm clouds")
	weather._process(0.5)
	_check(is_zero_approx(float(weather._material.get_shader_parameter("lightning_flash"))), "Lightning returns to the dark storm instead of staying bright")
	island._on_shake_finished()
	_check(dragon.visible, "Earthquake reveals Bakunawa")
	await process_frame
	await process_frame
	_check(island.intro_tweens.size() == 1, "Watch camera transition is cancellable")
	island.intro_tweens[0].custom_step(1.1)
	_check(not splash.has_burst, "The splash waits while the head is still underwater")
	_check(dragon.intro_flight_tween != null, "Watch shot starts the dragon flight")
	_check(dragon.dragon_camera.current, "Dragon camera takes over")
	var flight: Curve3D = dragon._flight_path
	var length := flight.get_baked_length()
	var start: Vector3 = dragon.head_target.global_position
	_check(length > start.distance_to(moon_center) * 1.5, "Flight circles rather than going straight to the moon")
	solver.active = false
	dragon.intro_flight_tween.pause()
	var lateral_min := INF
	var lateral_max := -INF
	var peak_shake := 0.0
	for frame in range(901):
		var distance := length * float(frame) / 900.0
		dragon._advance_first_moon_flight(distance)
		solver._process_modification_with_delta(1.0 / 60.0)
		splash._process(1.0 / 60.0)
		dragon._update_flight_camera(1.0 / 60.0)
		peak_shake = maxf(peak_shake, absf(dragon.dragon_camera.h_offset) + absf(dragon.dragon_camera.v_offset))
		var shake_limit: float = dragon.flight_camera_shake_strength + dragon.splash_camera_shake_strength
		_check(absf(dragon.dragon_camera.h_offset) <= shake_limit and absf(dragon.dragon_camera.v_offset) <= shake_limit, "Flight rumble and splash impact remain bounded")
		var head: Vector3 = dragon.head_target.global_position
		_check(head.is_finite() and dragon.dragon_camera.global_transform.is_finite(), "Finite flight and camera transforms")
		_check(not dragon.dragon_camera.is_position_behind(head), "Head remains in front of the flight camera")
		var screen: Vector2 = dragon.dragon_camera.unproject_position(head)
		var viewport := root.size
		_check(screen.x > 0 and screen.x < viewport.x and screen.y > 0 and screen.y < viewport.y, "Head remains in the camera frame")
		if frame > 450:
			var lateral: float = (head - moon_center).dot(dragon._approach_side)
			lateral_min = minf(lateral_min, lateral)
			lateral_max = maxf(lateral_max, lateral)
	_check(lateral_min < -8.0 and lateral_max > 8.0, "Banking orbit crosses both sides of the moon")
	_check(peak_shake > 0.05, "Heavy continuous camera rumble accompanies the dragon flight")
	_check(dragon.get_mouth_position().distance_to(moon_center) < 1.0, "Final lunge brings the mouth to the moon")
	_check(dragon.global_transform.is_equal_approx(root_start), "Cinematic moves only HeadTarget")
	_check(splash.has_burst and _splash_bursts == 1, "Breaking the surface produces exactly one water burst")
	var splash_origin := splash.global_position
	var water := island.get_node("Water/Water") as MeshInstance3D
	var surface_y := water.global_position.y + water.global_basis.y.length() * 0.5
	_check(absf(splash_origin.y - surface_y - 0.08) < 0.001, "The burst begins at the actual sea surface")
	splash.arm_emergence()
	_check(_splash_bursts == 1 and splash.global_position == splash_origin, "The water burst cannot replay or follow the head to the moon")
	await create_timer(splash.lifetime + 0.3).timeout
	_check(not splash.emitting, "CPU particles stop emitting automatically after the one-shot burst")
	dragon.intro_flight_tween.custom_step(100.0)
	_check(island.first_moon_swallowing and moon.visible, "Moon remains visible when the bite starts")
	_check(island.MOON_EATENS == 0, "Moon is counted only after the swallow")
	island.process_narration_line(4)
	_check(island.waiting_for_first_moon_narration, "Narration waits for the visible swallowing event")
	var swallow: Tween = island.intro_tweens[-1]
	var scale_before := moon.scale.length()
	swallow.custom_step(0.55)
	_check(moon.visible and moon.scale.length() < scale_before and moon.scale.length() > 0.01, "Swallow visibly shrinks the moon")
	_check(dragon.dragon_camera.current, "Bite camera holds during the swallow")
	_check(is_zero_approx(dragon.dragon_camera.h_offset) and is_zero_approx(dragon.dragon_camera.v_offset), "Flight shake ends before the swallowing shot")
	swallow.custom_step(1.0)
	_check(island.MOON_EATENS == 1 and not moon.visible, "Moon disappears once swallowing finishes")
	_check(island.env.fog_enabled and not island.get_node("Fires").visible, "Fog stays visible during the intro while fires remain off")
	_check(island.env.fog_light_color.r / island.env.fog_light_color.b > original_color.r / original_color.b, "The storm gives the fog a reddish cast during Bakunawa's appearance")
	for fire in fires:
		_check(not fire.visible and not fire.particles.emitting and not fire.fire_audio.playing, "No island fire ignites during the remaining narration")
	_check(island.camera.current and not dragon.dragon_camera.current, "Camera returns to the island after the bite")
	_check(not island.waiting_for_first_moon_narration, "Swallow releases the waiting narration")
	_check(dragon._post_moon_active and dragon.is_processing(), "Bakunawa starts roaming as soon as the first moon is swallowed")
	var bite_position: Vector3 = dragon.head_target.global_position
	var roaming_path_id: int = dragon._roaming_path.get_instance_id()
	var rebuilt_path := false
	for frame in range(1200):
		var before: Vector3 = dragon.head_target.global_position
		dragon._advance_post_moon_flight(1.0 / 60.0)
		solver._process_modification_with_delta(1.0 / 60.0)
		var after: Vector3 = dragon.head_target.global_position
		_check(after.is_finite() and before.distance_to(after) < 0.7, "Roaming flight stays smooth through random curved paths")
		if dragon._roaming_path.get_instance_id() != roaming_path_id:
			rebuilt_path = true
	_check(rebuilt_path and dragon.head_target.global_position.distance_to(bite_position) > 2.0, "Roaming renews its path and does not freeze at the moon")
	island._finish_intro()
	_check(not dragon.visible and not dragon.is_processing() and not solver.active and dragon.process_mode == Node.PROCESS_MODE_DISABLED, "Intro completion hides Bakunawa and disables its entire rig")
	_check(island.env.fog_enabled, "Normal intro completion enables the existing fog")
	_check(is_equal_approx(island.env.fog_density, original_density) and is_equal_approx(island.env.fog_light_energy, original_energy), "Red tint preserves fog density and lighting strength")
	_check(island.env.fog_light_color.r / island.env.fog_light_color.b > original_color.r / original_color.b, "The red storm atmosphere persists after the intro")
	for light in get_nodes_in_group("post_intro_fire_lights"):
		_check(light.visible == island._fire_light_visibility[light], "Standalone torch lights restore their authored visibility after the intro")
	for fire in fires:
		var puzzle_fire: bool = fire.name.begins_with("Brazier_Fire_") or fire.name == "Fire12"
		_check(fire.is_visible_in_tree() == not puzzle_fire, "Ambient fires ignite after the intro; quest flames keep their puzzle state")
		_check(fire.particles.emitting == not puzzle_fire and fire.fire_audio.playing == not puzzle_fire, "Fire particles and audio match the restored state")
	var brazier = island.get_node("Island_3/Brazier_Fire_1")
	brazier.show()
	_check(brazier.particles.emitting and brazier.fire_audio.playing, "Lighting a quest brazier starts its flame and sound")
	brazier.hide()
	_check(not brazier.particles.emitting and not brazier.fire_audio.playing, "Extinguishing a quest brazier stops particles and audio")
	var later_fire := load("res://Scenes/fx/fire.tscn").instantiate() as Node3D
	island.add_child(later_fire)
	_check(later_fire.visible and later_fire.particles.emitting and later_fire.fire_audio.playing, "A fire added after the intro starts in the correct state")
	island.intro_active = false
	island.queue_free()
	await process_frame

	# Both flight and swallow must cancel cleanly when the player skips.
	for skip_during_swallow in [false, true]:
		island = _create_map()
		await process_frame
		await process_frame
		dragon = island.Bakunawa
		moon = island.get_node("MOONS/Moon_1") as Node3D
		splash = island.get_node("Characters/BakunawaSplash") as CPUParticles3D
		splash.arm_emergence()
		dragon.fly_to_first_moon(moon.global_position, island.moon_vanish)
		if not skip_during_swallow:
			var previous_duration: float = clampf(dragon._flight_path.get_baked_length() / dragon.flying_speed, dragon.minimum_flight_duration, 22.0)
			dragon.intro_flight_tween.custom_step(previous_duration * 0.90)
			_check(dragon.intro_flight_tween == null and island.first_moon_swallowing, "Flight reaches the moon at least ten percent sooner")
			# Start a fresh flight so this case still skips during travel.
			dragon.fly_to_first_moon(moon.global_position, island.moon_vanish)
			dragon._update_flight_camera(0.2)
		if skip_during_swallow:
			dragon.intro_flight_tween.custom_step(100.0)
			_check(island.first_moon_swallowing, "Skip fixture reached the swallow")
			splash._process(1.0 / 60.0)
			_check(splash.has_burst and splash.water_splash_audio.playing and splash.dragon_upward_audio.playing, "Skip fixture has an active splash and emergence audio")
		island._on_skip_pressed()
		_check(island.GAME_START and not island.intro_active, "Skip starts gameplay")
		_check(island.MOON_EATENS == 1 and not moon.visible, "Skip preserves first-moon progression")
		_check(dragon.intro_flight_tween == null and island.intro_tweens.is_empty(), "Skip cancels all cinematic tweens")
		_check(not dragon.dragon_camera.current and island.Player.get_node("Camera").current, "Skip hands the camera to Kalaya")
		_check(is_zero_approx(dragon.dragon_camera.h_offset) and is_zero_approx(dragon.dragon_camera.v_offset), "Skip resets the dragon's camera shake")
		splash._process(1.0 / 60.0)
		_check(not splash.emitting and not splash.visible and splash.has_burst == skip_during_swallow, "Skip stops an active splash or cancels a pending one")
		_check(not splash.water_splash_audio.playing and not splash.dragon_upward_audio.playing, "Skip stops both emergence sounds")
		_check(island.env.fog_enabled and island.get_node("IntroWeather").storm_amount == 1.0, "Skip immediately selects the finished storm state")
		for fire in get_nodes_in_group("island_fire_effects"):
			var puzzle_fire: bool = fire.name.begins_with("Brazier_Fire_") or fire.name == "Fire12"
			_check(fire.is_visible_in_tree() == not puzzle_fire, "Skip restores fires throughout the islands")
		_check(not dragon.visible and not dragon.is_processing() and not dragon.body_follower.active and dragon.process_mode == Node.PROCESS_MODE_DISABLED, "Skip hides Bakunawa and disables all of its processes")
		island.queue_free()
		await process_frame
	_check(DirAccess.remove_absolute(_directory) == OK, "Test leaves no player save data")
	await create_timer(0.2).timeout
	if not _failed:
		print("PASS: Morning changes to a storm in 0.5 seconds at the earthquake, lightning flashes in clouds, the splash adds camera impact, Bakunawa roams after eating then hides with its rig disabled, and Skip/audio/fire behavior remains correct (%d checks)." % _checks)
	quit(1 if _failed else 0)
