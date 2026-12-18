extends "res://tests/bakunawa_encounter_test.gd"


func run() -> void:
	directory = "res://.godot/game_over_cinematic_test_%d" % Time.get_ticks_usec()
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "Create isolated death-cutscene saves")
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 720)
	var game = make_game(1)
	await physics_frame
	game.begin_final_encounter()
	game.get_node("BakunawaEncounter").set_physics_process(false)
	game.Player.global_position = game.get_node("BakunawaEncounter")._safe_ground + Vector3.UP * 0.1
	game._save_game_data()
	var saved: Dictionary = game.profile_saves.read_profile(1).duplicate(true)
	var timer_fired := [false]
	create_timer(0.08, false).timeout.connect(func(): timer_fired[0] = true)
	game.Player._play_attack(1)
	game.Player.TakeDamage(100000)
	await process_frame
	await process_frame
	var cinematic = game.death_cinematic
	check(is_instance_valid(cinematic) and paused and game.Player.is_dead, "A real lethal hit starts the cutscene while keeping gameplay and quest timers paused")
	if not is_instance_valid(cinematic):
		paused = false
		quit(1)
		return
	cinematic.set_process(false)
	check(cinematic.elapsed > 0.0 and cinematic.audio.can_process(), "The real-time director and soundtrack process while the rest of the tree is paused")
	check(not game.Player.AnimTree.get("parameters/conditions/attack_1") and game.Player.AnimTree.get("parameters/conditions/isIdle"), "Death cancels a pending attack before the standing final shot")
	check(cinematic.camera.current and cinematic.audio.playing and cinematic.MUSIC.resource_path.ends_with("/ending_over.mp3"), "The death camera and ending_over.mp3 start together")
	check(not is_instance_valid(game.death_menu), "Checkpoint choices wait until the cutscene finishes")
	check(not game.get_node("Screen/CanvasLayer").visible and not game.Player.get_node("AbilityUI").visible, "The death movie hides all gameplay overlays")
	var cinematic_id: int = cinematic.get_instance_id()
	game.show_game_over()
	check(game.death_cinematic.get_instance_id() == cinematic_id, "Repeated death callbacks do not create another movie or music track")
	game._on_checkpoint_pressed()
	check(not game.death_choice_made and not has_meta(game.CHECKPOINT_RETRY_META), "Checkpoint input cannot interrupt the movie before its choices appear")
	await create_timer(0.15, true, false, true).timeout
	check(not timer_fired[0], "Normal quest timers stay frozen while the cutscene's always-processing audio can play")
	cinematic.advance(4.0 - cinematic.elapsed)
	check(cinematic._environment.ambient_light_energy < cinematic._ambient_energy and cinematic._lights[0].node.light_energy < cinematic._lights[0].energy, "World lighting fades progressively into darkness")
	check(cinematic.blade_light.light_energy > 0.0 and cinematic.blade_material.emission_energy_multiplier > 0.0, "The Moonblade remains the last source of light")
	cinematic.advance(9.0 - cinematic.elapsed)
	check(cinematic.isolated and game.Player.global_position.is_equal_approx(cinematic.STAGE_ORIGIN) and game.Player.is_dead, "Kalaya stands alone in the void without reviving the dead gameplay character")
	check(cinematic._environment.background_color == Color.BLACK and cinematic._environment.ambient_light_energy == 0.0 and not cinematic._environment.fog_enabled, "The final setting is true blackness without ambient or fog glow")
	for moon in game.get_node("MOONS").get_children():
		check(not moon.visible, "Every moon is extinguished in the death vision")
	check(game.MOON_EATENS == 6 and game.final_ending.is_empty() and game.profile_saves.read_profile(1) == saved, "The death vision does not overwrite campaign moons, quests, or the saved ending")
	cinematic.advance(7.0)
	var before: Vector3 = cinematic.camera.global_position
	cinematic.advance(2.0)
	check(cinematic.camera.global_position.distance_to(before) > 0.1, "A slow camera push frames Kalaya and the last light")
	for language in ["en", "tl"]:
		game.current_language = language
		game.language_changed.emit(language)
		check(cinematic._title.text == game.localize("The Last Light").to_upper() and cinematic._caption.text == game.localize("Kalaya stands alone in the darkness.") and cinematic._skip.text == game.localize("Skip Cinematic"), "Death cutscene follows %s" % language)
		for view_size in [Vector2i(390, 844), Vector2i(844, 390)]:
			root.size = view_size
			for frame in range(4):
				await process_frame
			var caption_rect: Rect2 = cinematic._caption.get_global_rect()
			check(caption_rect.end.y < root.get_visible_rect().size.y and cinematic._caption.get_visible_line_count() == cinematic._caption.get_line_count(), "Readable death dialogue fits %s in %s" % [language, view_size])
	cinematic.advance(6.0)
	check(cinematic.elapsed == 24.0 and cinematic.blade_material.emission_energy_multiplier > 0.0 and cinematic.blade_material.emission_energy_multiplier < 4.0, "The blade fades gradually during the final shot")
	cinematic.advance(3.5)
	check(is_zero_approx(cinematic.blade_light.light_energy) and is_zero_approx(cinematic.blade_material.emission_energy_multiplier) and cinematic.blade_material.albedo_color == Color.BLACK, "The Moonblade's light is fully and permanently extinguished before the last hold")
	cinematic.advance(1.4)
	check(not is_instance_valid(game.death_menu) and not cinematic.complete, "The movie holds until the requested 29 seconds")
	cinematic.advance(0.1)
	check(cinematic.complete and cinematic.elapsed == 29.0 and is_instance_valid(game.death_menu), "The full 29-second cutscene ends on the existing death choices")
	check(game.death_menu.get_node("Background").color == Color.BLACK and game.death_menu.find_child("Checkpoint", true, false).can_process(), "The final black death menu remains usable while gameplay is paused")
	check(cinematic.audio.playing and paused, "The ending score continues beneath the death choices")
	game.queue_free()
	await process_frame
	paused = false
	check(not is_instance_valid(cinematic) and Engine.time_scale == 1.0, "Removing the scene cleans up the director, music, temporary light, and clock")
	# A second death may be skipped to its choices without losing save progress.
	game = make_game(2)
	await physics_frame
	game._save_game_data()
	game.Player._play_attack(1)
	await physics_frame
	await physics_frame
	game.Player.TakeDamage(100000)
	await process_frame
	await process_frame
	cinematic = game.death_cinematic
	cinematic.set_process(false)
	await create_timer(0.5, true, false, true).timeout
	check(not game.Player.get_node("VFx/Attack_1").visible and game.Player.weapon_node.visible, "An attack timer cannot reveal old combat effects or hide the Moonblade during the movie")
	cinematic._request_skip()
	check(not is_instance_valid(game.death_menu), "Skip is disabled during the initial death impact")
	cinematic.advance(1.6)
	cinematic._request_skip()
	check(cinematic.complete and is_instance_valid(game.death_menu) and paused, "Skip safely completes the darkness and opens the death menu")
	game.queue_free()
	await process_frame
	paused = false
	for profile in [1, 2]:
		check(DirAccess.remove_absolute(directory.path_join("kalaya_profile_%d.json" % profile)) == OK, "Remove isolated death profile")
	check(DirAccess.remove_absolute(directory) == OK, "Remove isolated death-cutscene directory")
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: 29-second lethal-hit movie, paused quests, ending_over audio, world and moon extinction, standing Kalaya alone in blackness, fading Moonblade, bilingual mobile captions, persistent checkpoint choices, skip, saves, and cleanup (%d checks)." % checks)
	quit(1 if failed else 0)
