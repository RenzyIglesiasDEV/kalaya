extends "res://tests/profile_menu_test.gd"

class RetryIsland extends TestIsland:
	var reload_count := 0
	var skipped_intro := false
	func _reload_game_scene() -> Error:
		reload_count += 1
		return OK
	func _finish_intro(skipped: bool = false) -> void:
		skipped_intro = skipped
		intro_active = false
		GAME_START = true
		_restore_loaded_game()

func retry_fixture(directory: String) -> RetryIsland:
	var island := fixture(directory, RetryIsland.new()) as RetryIsland
	attach(island.get_node("Screen/CanvasLayer/Screen"), Control.new(), "UI")
	for number in range(1, 7):
		island.get_node("Island_%d/Spawn_%d_Target" % [number, number]).global_position = Vector3(number * 30, 1, number * 5)
	return island

func run() -> void:
	var directory := "res://.godot/death_checkpoint_test_%d" % Time.get_ticks_usec()
	assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
	var saves = PROFILE_SAVES.new(directory)
	for profile_id in range(1, 5):
		assert(saves.write_profile(profile_id, {"version": 1, "current_island": 1, "completed_quests": [], "player_level": profile_id}))
	var original_saves: Array = []
	for profile_id in range(1, 5):
		original_saves.append(saves.read_profile(profile_id))

	for finished_islands in range(7):
		var island := retry_fixture(directory)
		island.active_profile_id = 2
		island.completed_quests = island.ISLAND_MISSION_IDS.slice(0, finished_islands)
		island.Player.Level = 8
		island.Player.XP = 125
		island.Player.HP = 0
		island.Player.is_dead = true
		island.show_game_over()
		assert(paused and island.game_over_running)
		assert(island._get_checkpoint_island() == maxi(finished_islands, 1))
		var choices := island.death_menu.find_child("Choices", true, false)
		assert(choices.get_node("Checkpoint").can_process())
		assert(choices.get_node("ReturnToLobby").can_process())
		assert(island.death_menu.get_node("Background").color == Color.BLACK)
		var menu_id := island.death_menu.get_instance_id()
		island.show_game_over()
		assert(island.death_menu.get_instance_id() == menu_id)
		if finished_islands == 0:
			await create_timer(3.1).timeout
			assert(island.reload_count == 0, "Death must wait for a player choice")
		island.active_quests.append("find_book")
		island.complete_quest("find_book")
		assert(island.completed_quests.size() == finished_islands, "Paused quest timers must not advance the checkpoint after death")
		choices.get_node("Checkpoint").pressed.emit()
		assert(not paused and island.reload_count == 1)
		assert(has_meta(island.CHECKPOINT_RETRY_META))
		island._on_checkpoint_pressed()
		assert(island.reload_count == 1, "Ignore double clicks")
		island.queue_free()
		await process_frame

		island = retry_fixture(directory)
		island._resume_checkpoint()
		assert(not has_meta(island.CHECKPOINT_RETRY_META))
		assert(island.active_profile_id == 2 and island.skipped_intro)
		assert(island.Player.HP == island.Player.MaxHP and not island.Player.is_dead)
		assert(island.Player.velocity == Vector3.ZERO)
		assert(island.Player.Level == 8 and island.Player.XP == 125)
		var checkpoint := maxi(finished_islands, 1)
		var expected := Vector3(checkpoint * 30, 1.15, checkpoint * 5)
		assert(island.Player.global_position.is_equal_approx(expected))
		assert(island.completed_quests.size() == finished_islands)
		if finished_islands < 6:
			assert(island.active_quests == [island.ISLAND_MISSION_IDS[finished_islands]])
		else:
			assert(island.active_quests == ["the_bakunawa"])
			await process_frame
			assert(island.final_encounter_started, "Island 6 checkpoint resumes the final encounter")
		for profile_id in range(1, 5):
			assert(saves.read_profile(profile_id) == original_saves[profile_id - 1])
		island.queue_free()
		await process_frame

	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	for language in ["en", "tl"]:
		for viewport_size in [Vector2i(360, 640), Vector2i(640, 360), Vector2i(960, 600)]:
			root.size = viewport_size
			var island := retry_fixture(directory)
			island.current_language = language
			island.show_game_over()
			for frame in range(5):
				await process_frame
			var background := island.death_menu.get_node("Background") as ColorRect
			assert(background.size.is_equal_approx(Vector2(viewport_size)))
			for button_name in ["Checkpoint", "ReturnToLobby"]:
				var button := island.death_menu.find_child(button_name, true, false) as Button
				assert(button.get_global_rect().position.x >= 0)
				assert(button.get_global_rect().end.x <= viewport_size.x)
				assert(button.text == island.localize("Checkpoint" if button_name == "Checkpoint" else "Return to Lobby"))
			paused = false
			island.queue_free()
			await process_frame

	# Returning to the lobby erases only the selected profile and clears retry state.
	for active_profile in [2, 1]:
		var island := retry_fixture(directory)
		island.active_profile_id = active_profile
		island.show_game_over()
		set_meta(island.CHECKPOINT_RETRY_META, {"stale": true})
		island.death_menu.find_child("ReturnToLobby", true, false).pressed.emit()
		assert(not paused and island.reload_count == 1)
		assert(island.active_profile_id == 0 and not island.loading_saved_game)
		assert(not has_meta(island.CHECKPOINT_RETRY_META))
		assert(not saves.has_profile(active_profile))
		for profile_id in [3, 4]:
			assert(saves.read_profile(profile_id) == original_saves[profile_id - 1])
		island.queue_free()
		await process_frame
	for filename in DirAccess.get_files_at(directory):
		assert(DirAccess.remove_absolute(directory.path_join(filename)) == OK)
	assert(DirAccess.remove_absolute(directory) == OK)
	print("PASS: Persistent death choices, checkpoints for Islands 1-6, full HP, intro skip, profile preservation, and active-profile-only deletion")
	quit()
