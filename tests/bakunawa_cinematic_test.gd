extends "res://tests/bakunawa_encounter_test.gd"


func advance_to(boss: Node3D, game: Node3D, seconds: float) -> void:
	while boss._ending_time < seconds - 0.00001 and boss.state == boss.State.ENDING:
		var real_step := minf(1.0 / 30.0, seconds - boss._ending_time)
		var step := real_step * Engine.time_scale
		game.Bakunawa.body_follower._process_modification_with_delta(step)
		boss._update_ending(step)


func run() -> void:
	directory = "res://.godot/cinematic_ending_test_%d" % Time.get_ticks_usec()
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "Create isolated cinematic save directory")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	var game = make_game(1)
	await physics_frame
	game.begin_final_encounter()
	var boss = game.get_node("BakunawaEncounter")
	boss.set_physics_process(false)
	game.get_node("IntroWeather").set_storm_immediate(true)
	var records: Dictionary = game.rescue_records.duplicate(true)
	boss._start_killing_slow_motion()
	boss._begin_ending()
	var cinematic = boss._ending_cinematic
	check(is_instance_valid(cinematic) and cinematic.camera.current, "Defeat hands the view to the cinematic camera")
	check(boss._story_audio.playing and boss._story_audio.stream.resource_path.is_empty() and not boss.get_node("BossMusic").playing, "Story soundtrack begins immediately and replaces combat music")
	check(boss.ending_story_music.resource_path.ends_with("/Story.mp3"), "The cutscene uses the supplied Story.mp3")
	check(not game.GAME_START and not game.Player.GAME_STARTED and game.Player.encounter_input_locked, "The cutscene locks gameplay, menus, and rescue hazards")
	var ending_health: int = game.Player.HP
	game.Player.TakeDamage(100000)
	check(game.Player.HP == ending_health and not game.Player.is_dead, "A leftover enemy hit cannot interrupt the ending with game over")
	check(not game.get_node("Screen/CanvasLayer").visible and not game.Player.get_node("AbilityUI").visible, "No gameplay HUD covers the cinematic")
	check(cinematic.communities.size() == 6 and get_nodes_in_group("ending_villagers").size() == 24, "Each of the six islands has four restored villagers")
	for community in cinematic.communities:
		for villager in community.get_children():
			check(villager.is_converted and not villager.is_cleansing and not villager.is_in_group("enemy"), "Presentation villagers are fully converted allies")
			var island := game.get_node("Island_%d" % (cinematic.communities.find(community) + 1)) as Node3D
			var ray := PhysicsRayQueryParameters3D.create(villager.global_position + Vector3.UP * 80.0, villager.global_position + Vector3.DOWN * 80.0, 1)
			# Ignore the invisible boundary mesh when checking the actual ground.
			var barrier := island.get_node_or_null("Barrier") as CollisionObject3D
			if barrier != null:
				ray.exclude = [barrier.get_rid()]
			var hit := game.get_world_3d().direct_space_state.intersect_ray(ray)
			check(not hit.is_empty() and island.is_ancestor_of(hit.collider) and hit.collider != island.get_node_or_null("Barrier"), "Every villager stands on visible island terrain: %s at %s hit %s" % [community.name, villager.global_position, str(hit.collider.get_path()) if not hit.is_empty() else "nothing"])
	await process_frame
	check(game.rescue_records == records, "Deferred presentation setup does not add rescue objectives or change saved outcomes")
	cinematic._request_skip()
	check(boss.state == boss.State.ENDING, "The initial killing impact cannot be skipped before its outcome is saved")
	advance_to(boss, game, 2.0)
	check(boss.state == boss.State.ENDING and game.final_ending == "good" and Engine.time_scale == 1.0, "The saved good outcome and clock restore while the cutscene continues")
	check(game.profile_saves.read_profile(1).final_ending == "good", "Outcome saves before any skip is enabled")
	advance_to(boss, game, 5.5)
	var returning := game.get_node("MOONS/Moon_1") as Node3D
	check(returning.visible and not returning.transform.is_equal_approx(boss._moon_transforms[0]), "Swallowed moons visibly travel back before settling")
	check(game.get_node("IntroWeather").storm_amount > 0.0 and game.get_node("IntroWeather").storm_amount < 1.0, "The sky clears progressively during the moon return")
	advance_to(boss, game, 7.5)
	# Check full wrapped dialogue and the actual seven-moon framing in both
	# languages, including a phone using the project's canvas stretch.
	for layout in [Vector3i(1280, 720, 0), Vector3i(390, 844, 0), Vector3i(844, 390, 0), Vector3i(390, 844, 1)]:
		root.content_scale_size = Vector2i(1200, 850) if layout.z == 1 else Vector2i.ZERO
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if layout.z == 1 else Window.CONTENT_SCALE_MODE_DISABLED
		root.size = Vector2i(layout.x, layout.y)
		for language in ["en", "tl"]:
			game.current_language = language
			game.language_changed.emit(language)
			check(cinematic._chapter.text == game.localize(cinematic.shots[cinematic.shot_index].title).to_upper() and cinematic._skip.text == game.localize("Skip Cinematic"), "Cinematic headings and controls follow %s" % language)
			for text in ["At last, the darkness loosens its hold.", "The storm breaks. The light finds its way home.", "Those you restored begin again.", "Together, you restored the balance of the seven moons."]:
				cinematic._caption.text = game.localize(text)
				for frame in range(4):
					await process_frame
				var caption_rect: Rect2 = cinematic._caption.get_global_rect()
				var view_size := root.get_visible_rect().size
				check(caption_rect.position.y >= cinematic._bottom_bar.position.y and caption_rect.end.y < view_size.y and caption_rect.end.x <= view_size.x,
					"Full %s dialogue stays above the screen edge in %s" % [language, layout])
				check(cinematic._caption.get_visible_line_count() == cinematic._caption.get_line_count(), "No wrapped dialogue line is clipped in %s" % layout)
			var view_size := root.get_visible_rect().size
			var moon_points: Array[Vector2] = []
			var moon_radii: Array[float] = []
			for moon_index in range(1, 8):
				var moon := game.get_node("MOONS/Moon_%d" % moon_index) as Node3D
				var screen_point: Vector2 = cinematic.camera.unproject_position(moon.global_position)
				moon_points.append(screen_point)
				moon_radii.append(screen_point.distance_to(cinematic.camera.unproject_position(moon.global_position + cinematic.camera.global_basis.x * 2.5)))
				check(moon.visible and not cinematic.camera.is_position_behind(moon.global_position) and screen_point.x > 0 and screen_point.x < view_size.x
					and screen_point.y > cinematic._top_bar.size.y and screen_point.y < cinematic._bottom_bar.position.y,
					"Moon %d is visible between the letterbox bars in %s" % [moon_index, layout])
			for moon_index in range(7):
				for other in range(moon_index):
					check(moon_points[moon_index].distance_to(moon_points[other]) > (moon_radii[moon_index] + moon_radii[other]) * 1.15,
						"Every restored moon remains distinct instead of overlapping another in %s" % layout)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 720)
	game.current_language = "en"
	cinematic._caption.text = game.localize(cinematic.shots[cinematic.shot_index].caption)
	for index in range(6):
		advance_to(boss, game, 8.8 + index * 2.5)
		check(cinematic.shot_index == index + 2 and cinematic.camera.current, "Island %d receives its own camera shot" % (index + 1))
		var before: Vector3 = cinematic.camera.global_position
		advance_to(boss, game, 9.3 + index * 2.5)
		check(cinematic.camera.global_position.distance_to(before) > 0.1, "Island %d camera tween moves during its shot" % (index + 1))
		for villager in cinematic.communities[index].get_children():
			check(villager.is_visible_in_tree(), "Island camera obstruction cleanup keeps villagers visible")
	check(is_zero_approx(game.get_node("IntroWeather").storm_amount), "The storm has fully cleared before the island tour finishes")
	for index in range(1, 8):
		var moon := game.get_node("MOONS/Moon_%d" % index) as Node3D
		check(moon.visible and moon.transform.is_equal_approx(boss._moon_transforms[index - 1]), "Moon %d returns exactly to its authored transform" % index)
	advance_to(boss, game, 25.0)
	check(game.Player.global_position.distance_to(boss._safe_ground) < 0.2 and cinematic.shot_index == 8, "The closing crane frames Kalaya safely on the final shore")
	root.size = Vector2i(360, 640)
	await process_frame
	await process_frame
	var view := root.get_visible_rect().size
	check(cinematic._shade.size.is_equal_approx(view) and cinematic._caption.position.x >= 0 and cinematic._caption.get_rect().end.x <= view.x + 1, "The cinematic overlay fits portrait mobile screens")
	advance_to(boss, game, 29.2)
	check(boss.state == boss.State.ENDING and cinematic._shade.color.a > 0.0 and cinematic._shade.color.a < 1.0, "The final composition fades gradually before 30 seconds")
	advance_to(boss, game, 30.01)
	check(boss.state == boss.State.CREDITS and boss._credits_layer.background.color == Color.BLACK, "Black-screen credits begin after the full 30-second cutscene")
	check(boss._credits_audio.playing and boss._story_audio.playing and boss.credits_music.resource_path.ends_with("/credits.mp3"), "Credits music starts before Story fades out, with no silent gap")
	await process_frame
	await process_frame
	check(not is_instance_valid(cinematic) and get_nodes_in_group("ending_villagers").is_empty(), "Cinematic camera, overlays, tween, and villagers are removed on finish")
	var credits = boss._credits_layer
	var roll_start: float = credits.column.position.y
	boss._update_credits(2.0)
	check(credits.column.position.y < roll_start and credits.column.position.x >= 0, "The credits scroll vertically upward and stay inside a portrait screen")
	check(not boss._story_audio.playing and is_equal_approx(boss._credits_audio.volume_db, -10.0), "The crossfade leaves only credits.mp3 playing")
	check(credits._bodies[1].text.contains("Allain Christopher Ferrer") and credits._bodies[6].text.contains("Theodore Paraz") and credits._bodies[-1].text == game.localize("Mabuhay ang Sining at Kultura ng Pilipinas!"), "The roll includes the supplied creators, testers, and localized closing message")
	for language in ["tl", "en"]:
		game.current_language = language
		game.language_changed.emit(language)
		check(credits._headings[2].text == game.localize("GAME DESIGN & DEVELOPMENT") and credits._bodies[5].text.contains(game.localize("Script & Dialogue")) and credits.continue_button.text == game.localize("Continue"), "Credits roles and controls follow %s" % language)
		check(credits._bodies[1].text.contains("Renzy Iglesias") and credits._bodies[6].text.contains("Theodore Paraz"), "Credits preserve contributor names in %s" % language)
	check(credits.duration > 30.0, "The full supplied roster has time to scroll at a readable speed")
	boss._update_credits(credits.duration)
	check(boss.state == boss.State.COMPLETE and boss._ending_layer.visible and boss._credits_audio.playing, "The complete credit roll reaches the result while credits music continues")
	game.queue_free()
	await process_frame
	# Skip midway through a moon flight: normalize every transform and the sky.
	game = make_game(2)
	await physics_frame
	game.begin_final_encounter()
	boss = game.get_node("BakunawaEncounter")
	boss.set_physics_process(false)
	boss._begin_ending()
	advance_to(boss, game, 5.5)
	cinematic = boss._ending_cinematic
	cinematic._request_skip()
	check(boss.state == boss.State.CREDITS and game.MOON_EATENS == 0 and game.profile_saves.read_profile(2).final_ending == "good", "Skip reaches credits without losing the saved result or restored moons")
	check(game.get_node("MOONS/Moon_1").transform.is_equal_approx(boss._moon_transforms[0]) and is_zero_approx(game.get_node("IntroWeather").storm_amount), "Skip restores the exact final moon pose and clear sky")
	await process_frame
	check(get_nodes_in_group("ending_villagers").is_empty() and Engine.time_scale == 1.0, "Skip cleans up all presentation actors and slow motion")
	boss._update_credits(2.0)
	boss._credits_layer._finish()
	check(boss.state == boss.State.COMPLETE and boss._credits_audio.playing, "Continuing from credits opens the result without stopping its music")
	game.queue_free()
	await process_frame
	# Scene removal during the initial slow-motion shot must also clean up.
	game = make_game(3)
	await physics_frame
	game.begin_final_encounter()
	boss = game.get_node("BakunawaEncounter")
	boss.set_physics_process(false)
	boss._start_killing_slow_motion()
	boss._begin_ending()
	game.queue_free()
	await process_frame
	check(Engine.time_scale == 1.0 and get_nodes_in_group("ending_villagers").is_empty(), "Scene exit releases slow motion and temporary villagers")
	for profile in [1, 2, 3]:
		check(DirAccess.remove_absolute(directory.path_join("kalaya_profile_%d.json" % profile)) == OK, "Remove isolated cinematic profile")
	check(DirAccess.remove_absolute(directory) == OK, "Remove isolated cinematic directory")
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: 30-second ending, Story music, moon flights, gradual sky recovery, all six island tweens, grounded converted villagers, unchanged rescue ledger, portrait layout, vertical full-roster credits, credits.mp3 crossfade and continuity, skip, and scene-exit cleanup (%d checks)." % checks)
	quit(1 if failed else 0)
