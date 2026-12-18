extends "res://tests/bakunawa_encounter_test.gd"

func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(960, 700)
	directory = "res://.godot/boss_death_test_%d" % Time.get_ticks_usec()
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "Create isolated test directory")
	var game = make_game(1)
	await physics_frame
	game.begin_final_encounter()
	var boss = game.get_node("BakunawaEncounter")
	boss.set_physics_process(false)
	boss.hp = boss.max_hp * 0.25
	boss._enter(boss.State.STAGGER, 18.0)
	settle_head(boss, game)
	var solver = game.Bakunawa.body_follower
	game.Player.global_position = boss.get_node("FloatingStones/StrikeStone").global_position + Vector3.UP * 0.5
	boss._start_rhythm()
	await complete_rhythm(boss, true)
	check(Engine.time_scale == 1.0, "The approach still runs at normal speed before the killing slash")
	boss._physics_process(0.28)
	check(Engine.time_scale == 1.0 and not boss._finisher_released, "A close-range finisher keeps the same windup and contact timing as a dash finisher")
	boss._physics_process(0.28)
	check(Engine.time_scale < 0.3 and boss.hp > 0.0 and boss._lethal_finisher, "Slow motion begins before the lethal strike applies damage")
	await physics_frame
	await physics_frame
	boss._physics_process(0.24)
	check(boss.hp == 0.0 and boss.state == boss.State.ENDING, "The last slash reaches exactly zero HP")
	check(boss.get_node("FinalSlash").playing and boss.get_node("FinalSlash").stream.resource_path.ends_with("final_slash.mp3"), "The successful slash plays final_slash at impact")
	var hits := get_nodes_in_group("rhythm_slash_hits")
	check(hits.size() == 1 and hits[0].sparks is CPUParticles3D, "One sword-clash spark burst is created at the hit")
	check(hits[0].sparks.mesh is BoxMesh and hits[0].flash.light_energy > 0.0, "Thin metallic sparks accompany a sudden glowing contact flare")
	check(game.Bakunawa.death_falling and solver.death_falling, "All body segments enter the falling mode")
	var head_height: float = solver._points[0].y
	var tail_height: float = solver._points[-1].y
	for frame in range(60):
		var step := Engine.time_scale / 60.0
		solver._process_modification_with_delta(step)
		boss._update_ending(step)
	check(Engine.time_scale == 1.0 and not boss._slow_motion_owned, "Time returns smoothly to normal after the killing impact")
	check(solver._points[0].y < head_height - 0.1 and solver._points[-1].y < tail_height - 0.1, "Both the head and airborne tail fall")
	for index in range(1, solver._points.size()):
		var length_error: float = absf(solver._points[index].distance_to(solver._points[index - 1]) - solver._lengths[index - 1])
		check(length_error < 0.05, "The falling body remains connected without visible stretching")
	finish_ending(boss, game)
	check(solver.is_death_submerged(), "Every body segment sinks below the ocean surface before the ending")
	check(boss._death_splash_started, "The falling creature emits an ocean splash once")
	check(not game.Bakunawa.visible and not solver.active and boss.state == boss.State.COMPLETE, "The submerged body is hidden and its rig is disabled")
	check(game.profile_saves.read_profile(1).final_ending == "good", "The zero-HP defeat still records the proper ending")
	boss._start_killing_slow_motion()
	boss.cancel_for_death()
	check(Engine.time_scale == 1.0, "Interrupting the last attack restores normal speed")
	boss._start_killing_slow_motion()
	game.queue_free()
	await process_frame
	check(Engine.time_scale == 1.0, "Leaving the scene cannot leave the rest of the game slowed")
	check(DirAccess.remove_absolute(directory.path_join("kalaya_profile_1.json")) == OK, "Remove isolated save")
	check(DirAccess.remove_absolute(directory) == OK, "Remove test directory")
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: Lethal-slash anticipation slow motion, zero HP, final_slash audio, metallic CPU sparks/contact flash, connected whole-body gravity fall, ocean submersion/splash, ending, and time-scale cleanup (%d checks)." % checks)
	quit(1 if failed else 0)
