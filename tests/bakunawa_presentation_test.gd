extends "res://tests/bakunawa_encounter_test.gd"

func run() -> void:
	directory = "res://.godot/boss_presentation_test_%d" % Time.get_ticks_usec()
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "Create test directory")
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1200, 850)
	var game = make_game(1)
	await process_frame
	await physics_frame
	var boss = game.get_node("BakunawaEncounter")
	game.begin_final_encounter()
	boss.set_physics_process(false)
	check(game.get_node("Sounds/Ambient").playing and game.get_node("Sounds/fighitng").playing, "Both existing music layers play")
	boss._roar_wait = 0.0
	boss._update_creature_effects(0.01)
	check(boss.get_node("FloatingRoar").playing and boss.get_node("FloatingRoar").stream.resource_path.ends_with("bakunawaroars.mp3"), "Floating Bakunawa plays the supplied roar")
	boss._enter(boss.State.WINDUP, 1.65)
	boss._enter(boss.State.LUNGE, 0.9)
	check(not boss.get_node("FloatingRoar").playing and boss.get_node("LungeRoar").playing, "Lunges replace the floating roar with the attack roar")
	check(game.Player.encounter_shake_time > 0.0, "Lunge begins with a camera rumble")
	boss._physics_process(0.76)
	check(boss._lunge_impacted and boss.get_node("LungeHit").playing, "Ground impact plays lungehit")
	check(get_nodes_in_group("bakunawa_lunge_impacts").size() == 1, "The lunge impact also spawns its rock and CPU smoke burst")
	check(boss._impact_strength == 1.0 and game.Player._encounter_shake_strength >= 0.38, "Impact adds the stronger ground shake and shaded edges")
	boss.get_node("LungeHit").stop()
	boss._physics_process(0.01)
	check(not boss.get_node("LungeHit").playing, "A lunge only plays its impact once")
	game.Player.clear_encounter_shake()
	boss._enter(boss.State.SWALLOW, 24.0)
	check(boss.get_node("CommunitySong").playing and boss.get_node("CommunitySong").stream.loop, "finalsong loops for the community gong phase")
	boss._enter(boss.State.STAGGER, 18.0)
	settle_head(boss, game)
	boss.get_node("LungeRoar").stop()
	boss.get_node("FloatingRoar").stop()
	boss._roar_wait = 0.0
	boss._update_creature_effects(0.01)
	check(boss.get_node("FloatingRoar").playing and boss.get_node("FloatingRoar").pitch_scale < 0.85, "The lowered stagger state uses the deeper floating roar")
	var before: float = boss.hp
	check(boss.rhythm_target_seconds == 10.0 and not boss.rhythm_require_on_beat, "Targets default to an editable ten-second click limit")
	boss._start_rhythm()
	boss._rhythm.set_process(false)
	boss._rhythm._process(9.9)
	check(boss._rhythm.active, "The target remains available throughout the ten-second test window")
	boss._rhythm.press_target()
	check(boss._rhythm.beat_index == 1, "A click before ten seconds succeeds without requiring an exact beat")
	boss._rhythm._process(0.6)
	check(boss._rhythm.elapsed == 0.0, "Each new target gets its own full click window")
	boss._rhythm._process(10.01)
	check(boss.state == boss.State.SWALLOW and boss._retaliation_pending, "A timed-out target restarts resonance and queues a counterattack")
	var lunges_before: int = boss._lunges
	boss._physics_process(0.1)
	check(boss.state == boss.State.SWALLOW and boss._lunges == lunges_before, "Counterattacks wait for the new resonance bar to fill")
	boss.noise = 100.0
	boss._physics_process(0.01)
	var retaliation_count: int = boss._retaliation_lunges_left
	check(boss.state == boss.State.WINDUP and retaliation_count >= 1 and retaliation_count <= 3, "Full resonance queues one to three random lunges after a miss")
	game.Player.is_dashing = true
	for frame in range(400):
		boss._physics_process(0.05)
		game.Bakunawa.body_follower._process_modification_with_delta(0.05)
		if boss.state == boss.State.STAGGER:
			break
	game.Player.is_dashing = false
	check(boss.state == boss.State.STAGGER and boss._lunges - lunges_before == retaliation_count, "Only after all queued lunges does Bakunawa lower for the next rhythm opening")
	check(boss.noise == 100.0 and not boss._retaliation_active, "The refill is preserved through the counterattack")
	# Strict beat timing remains available for testing the original precision mode.
	boss.rhythm_target_seconds = 0.85
	boss.rhythm_require_on_beat = true
	boss._start_rhythm()
	boss._rhythm.set_process(false)
	boss._rhythm.press_target()
	check(boss.state == boss.State.SWALLOW and boss.noise == 0.0 and boss.hp == before, "An early click fails the opening and restarts the noise without damage")
	check(not game.Player.encounter_input_locked and not boss._rhythm.visible, "Missing a beat restores player controls")
	boss._enter(boss.State.STAGGER, 18.0)
	settle_head(boss, game)
	boss._start_rhythm()
	boss._rhythm._process(1.2)
	check(boss.state == boss.State.SWALLOW and boss.hp == before, "Ignoring a target also fails the opening")
	boss._enter(boss.State.STAGGER, 18.0)
	settle_head(boss, game)
	game.Player.global_position = boss._weakpoint.global_position + boss._side * 4.2
	var start: Vector3 = game.Player.global_position
	var original_scale: Vector3 = game.Player.get_node("VFx/Attack_3").scale
	boss._start_rhythm()
	await complete_rhythm(boss, true)
	check(boss._finisher_dash and game.Player.is_dashing, "Completing the rhythm outside sword reach starts the automatic Moon Dash")
	boss._physics_process(0.28)
	check(game.Player.global_position.distance_to(start) > 0.5, "The automatic dash moves Kalaya toward the designated stone")
	boss._physics_process(0.28)
	await physics_frame
	await physics_frame
	var slash := game.Player.get_node("VFx/Attack_3") as Node3D
	check(slash.visible and slash.scale.is_equal_approx(original_scale * 2.0), "Finisher uses exactly one double-size slash")
	var slash_mesh := slash.get_node("Attack_1") as MeshInstance3D
	check(slash_mesh.material_override.get_shader_parameter("glow_energy") >= 7.0, "Finisher slash glows brightly")
	boss._physics_process(0.52)
	check(boss.hp == before - boss.max_hp * 0.25 and not game.Player.encounter_input_locked, "The dash lands in range and releases one damaging strike")
	await create_timer(0.5).timeout
	check(slash.scale.is_equal_approx(original_scale), "The enlarged glow does not alter later normal attacks")
	# The three meters occupy different areas at desktop, landscape, and portrait sizes.
	for language in ["en", "tl"]:
		game.current_language = language
		for size in [Vector2i(1200, 850), Vector2i(960, 700), Vector2i(640, 360), Vector2i(360, 640)]:
			root.size = size
			boss._enter(boss.State.SWALLOW, 24.0)
			boss._hud.set_fight_visible(true)
			boss._process(0.01)
			for frame in range(3):
				await process_frame
			var panels: Array[Control] = [boss._hud.health_panel, boss._hud.community_panel, boss._hud.noise_panel, boss._hud.hint_panel]
			for panel in panels:
				var bounds := panel.get_global_rect()
				check(bounds.position.x >= 0 and bounds.position.y >= 0 and bounds.end.x <= size.x + 1 and bounds.end.y <= size.y + 1, "Boss HUD stays inside %s in %s" % [size, language])
			for i in range(panels.size()):
				for j in range(i):
					check(not panels[i].get_global_rect().intersects(panels[j].get_global_rect()), "%s %s overlaps %s %s in %s (%s)" % [panels[i].name, panels[i].get_global_rect(), panels[j].name, panels[j].get_global_rect(), size, language])
			boss._rhythm.start_round()
			boss._rhythm.set_process(false)
			for beat in range(5):
				boss._rhythm.beat_index = beat
				boss._rhythm._layout()
				var target: Rect2 = boss._rhythm._target.get_global_rect()
				check(target.position.x >= 0 and target.position.y >= 0 and target.end.x <= size.x and target.end.y <= size.y, "Rhythm buttons remain on screen in %s" % size)
			boss._rhythm.cancel()
	# Real canvas stretch must retain a thumb-sized target and correct touch routing.
	root.content_scale_size = Vector2i(1200, 850)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.size = Vector2i(360, 640)
	for frame in range(3):
		await process_frame
	boss._enter(boss.State.STAGGER, 18.0)
	settle_head(boss, game)
	boss._start_rhythm()
	var diameter: float = boss._rhythm._target.size.x * boss._hud.scale.x * float(root.size.x) / root.get_visible_rect().size.x
	check(diameter >= 63.9, "Mobile rhythm targets keep a 64-pixel tap area under canvas stretch")
	await complete_rhythm(boss, true)
	boss._start_rhythm()
	boss.cancel_for_death()
	check(not boss._rhythm.active and not game.Player.encounter_input_locked and not boss._hud.health_panel.visible, "Death cancels rhythm targets and releases their input lock")
	boss.show_recorded_ending("good")
	check(not boss.get_node("CommunitySong").playing and not boss.get_node("FloatingRoar").playing and game.Player.encounter_shake_time == 0.0, "Finishing clears the gong music, creature effects, and camera shake")
	game.queue_free()
	await process_frame
	check(DirAccess.remove_absolute(directory.path_join("kalaya_profile_1.json")) == OK, "Remove test profile")
	check(DirAccess.remove_absolute(directory) == OK, "Remove test directory")
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: Lunge roar/impact/shade/shake, floating and stagger roars, looping finalsong, missed rhythms, mobile taps, auto dash, one bright 2x slash, responsive separated HUD, and cleanup (%d checks)." % checks)
	quit(1 if failed else 0)
