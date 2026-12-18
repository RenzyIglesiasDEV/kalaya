extends SceneTree

const ISLAND = preload("res://Assets/Scripts/island.gd")
const PROFILES = preload("res://Assets/Scripts/profile_saves.gd")

class SettingsGame extends ISLAND:
	var reload_count := 0
	func _reload_game_scene() -> Error:
		reload_count += 1
		return OK

func _initialize() -> void:
	run.call_deferred()

func escape(pressed: bool = true, echo: bool = false) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.keycode = KEY_ESCAPE
	key.pressed = pressed
	key.echo = echo
	root.push_input(key)

func run() -> void:
	var directory := "res://.godot/desktop_settings_test_%d" % Time.get_ticks_usec()
	assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
	var game := (load("res://Scenes/Island/Island.tscn") as PackedScene).instantiate()
	game.set_script(SettingsGame)
	game.profile_saves = PROFILES.new(directory)
	game.mobile_mode = false
	root.add_child(game)
	current_scene = game
	escape()
	assert(not paused and not game.pause_overlay.visible, "Escape must not open settings in the lobby")
	set_meta(ISLAND.CHECKPOINT_RETRY_META, {"profile_id": 2, "save_data": {
		"version": 1, "player_level": 1, "player_xp": 0,
		"current_island": 1, "current_quest": "find_elder", "completed_quests": [],
	}})
	game._resume_checkpoint()
	await create_timer(1.3).timeout
	assert(game.GAME_START and game.Player.GAME_STARTED)
	escape(false)
	assert(not paused)
	escape()
	assert(paused and game.pause_overlay.visible)
	assert(game.pause_overlay.can_process() and not game.Player.can_process())
	escape(true, true)
	assert(paused, "Key repeat must not flicker the settings menu")
	escape()
	assert(not paused and not game.pause_overlay.visible, "Escape must resume while the world is paused")

	game.Player.toggle_inventory()
	assert(game.Player.inventory_ui.visible)
	escape()
	assert(paused and game.pause_overlay.visible and not game.Player.inventory_ui.visible)
	game.pause_overlay.get_child(0).get_node("Resume").pressed.emit()
	assert(not paused)
	game.Player._on_button_pressed()
	assert(game.Player.skillopened)
	escape()
	assert(paused and not game.Player.skillopened)
	escape()
	assert(not paused)

	game.mobile_mode = true
	escape()
	assert(not paused and not game.pause_overlay.visible, "Mobile must retain the settings button")
	game.get_node("Screen/CanvasLayer/Screen/GameUI/Settings").pressed.emit()
	assert(paused and game.pause_overlay.visible)
	game.pause_overlay.get_child(0).get_node("Resume").pressed.emit()
	assert(not paused)
	game.mobile_mode = false
	game.game_over_running = true
	escape()
	assert(not paused and not game.pause_overlay.visible, "Escape must not replace the death screen")
	game.game_over_running = false
	paused = true
	escape()
	assert(paused and not game.pause_overlay.visible, "Escape must not dismiss another pause source")
	paused = false
	var main_menu := game.pause_overlay.get_child(0).get_node("MainMenu") as Button
	for language in ["en", "tl"]:
		game.current_language = language
		game._refresh_pause_menu_language()
		assert(main_menu.text == ("Main Menu" if language == "en" else "Pangunahing Menu"))
	assert(game.profile_saves.write_profile(1, {"version": 1, "current_island": 1, "player_level": 7}))
	var other_profile: Dictionary = game.profile_saves.read_profile(1)
	game.Player.Level = 3
	game.Player.XP = 42
	game._show_pause_menu()
	set_meta(ISLAND.CHECKPOINT_RETRY_META, {"profile_id": 2})
	main_menu.pressed.emit()
	assert(game.reload_count == 1, "Main Menu must reload the lobby instead of quitting")
	assert(not paused and not game.GAME_START and not game.pause_overlay.visible)
	assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	assert(not has_meta(ISLAND.CHECKPOINT_RETRY_META), "Returning to the lobby must not resume a checkpoint")
	var saved: Dictionary = game.profile_saves.read_profile(2)
	assert(saved.player_level == 3 and saved.player_xp == 42, "Main Menu must save the active profile")
	assert(game.profile_saves.read_profile(1) == other_profile, "Other profiles must be preserved")
	main_menu.pressed.emit()
	assert(game.reload_count == 1, "Repeated clicks must not reload twice")
	game.queue_free()
	await process_frame
	for filename in DirAccess.get_files_at(directory):
		assert(DirAccess.remove_absolute(directory.path_join(filename)) == OK)
	assert(DirAccess.remove_absolute(directory) == OK)
	print("PASS: Escape/settings controls, localized Main Menu action, lobby reload, unpause, profile saving, and repeated-click protection")
	quit()
