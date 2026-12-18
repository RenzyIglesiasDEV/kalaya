extends SceneTree

const PROFILE_SAVES = preload("res://Assets/Scripts/profile_saves.gd")

class TestPlayer extends CharacterBody3D:
	var HP := 100
	var MaxHP := 150
	var is_dead := false
	var Level := 1
	var XP := 0
	var Libro := false
	var moon_dash_unlocked := false
	var spirit_sight_unlocked := false
	func _refresh_stat_hud() -> void:
		pass
	func _refresh_ability_book() -> void:
		pass
	func UnlockMoonDash(_announce: bool) -> void:
		moon_dash_unlocked = true
	func UnlockSpiritSight(_announce: bool) -> void:
		spirit_sight_unlocked = true

class TestIsland extends "res://Assets/Scripts/island.gd":
	var intro_started := false
	var final_encounter_started := false
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass
	func _begin_intro() -> void:
		intro_started = true
	func _set_island_barrier_active(_number: int, _active: bool) -> void:
		pass
	func eatmoon() -> void:
		pass
	func begin_final_encounter() -> void:
		final_encounter_started = true

func _initialize() -> void:
	run.call_deferred()

func attach(parent: Node, node: Node, node_name: String) -> Node:
	node.name = node_name
	parent.add_child(node)
	return node

func fixture(directory: String, island: TestIsland = null) -> TestIsland:
	if island == null:
		island = TestIsland.new()
	island.profile_saves = PROFILE_SAVES.new(directory)
	island.current_language = "en"
	attach(island, Camera3D.new(), "EnvCamera")
	var characters := attach(island, Node3D.new(), "Characters")
	attach(characters, TestPlayer.new(), "Kalaya")
	attach(characters, Node3D.new(), "Bakunawa")
	var sounds := attach(island, Node.new(), "Sounds")
	attach(sounds, AudioStreamPlayer.new(), "Play")
	attach(sounds, AudioStreamPlayer.new(), "Story")
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	attach(island, world, "WorldEnvironment")
	attach(attach(island, Node3D.new(), "Water"), MeshInstance3D.new(), "Water")
	var screen := attach(attach(attach(island, Node.new(), "Screen"), CanvasLayer.new(), "CanvasLayer"), Control.new(), "Screen") as Control
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	attach(screen, Label.new(), "Dialog")
	var buttons := attach(screen, Control.new(), "Buttons")
	for button_name in ["Play", "Load", "Exit"]:
		attach(buttons, Button.new(), button_name)
	var game_ui := attach(screen, Control.new(), "GameUI")
	attach(game_ui, Label.new(), "QuestLabel")
	for number in range(1, 7):
		var island_root := attach(island, Node3D.new(), "Island_%d" % number)
		attach(island_root, Marker3D.new(), "Spawn_%d_Target" % number)
	root.add_child(island)
	island._setup_lobby_buttons()
	return island

func menu_button(island: TestIsland, text: String) -> Button:
	for child in island.profile_content.get_children():
		if child is Button and child.text == text:
			return child
	assert(false, "Missing menu button: " + text)
	return null

func run() -> void:
	var directory := "res://.godot/profile_menu_test_%d" % Time.get_ticks_usec()
	assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
	var island := fixture(directory)
	assert(not island.get_node("Screen/CanvasLayer/Screen/Buttons/Load").visible)
	island._on_play_pressed()
	assert(island.profile_overlay.visible)
	assert(not island.intro_started and island.active_profile_id == 0)
	var grid := island.profile_content.get_node("Profiles")
	assert(grid.get_child_count() == 4)
	grid.get_node("Profile1").pressed.emit()
	assert(island.intro_started and island.active_profile_id == 1)
	assert(not island.profile_overlay.visible)
	assert(island.profile_saves.has_profile(1))

	# Completing Islands 1 and 2 checkpoints only the active profile.
	island.active_quests.append("find_elder")
	island.complete_quest("find_elder")
	assert(int(island._read_save_data(1).current_island) == 2)
	island.active_quests.append("find_book")
	island.complete_quest("find_book")
	assert(int(island._read_save_data(1).current_island) == 3)
	assert(island._profile_summary(island._read_save_data(1)) == "Island 2 completed")
	island.queue_free()
	await process_frame

	island = fixture(directory)
	assert(island.get_node("Screen/CanvasLayer/Screen/Buttons/Load").visible)
	island._on_load_pressed()
	grid = island.profile_content.get_node("Profiles")
	assert(not grid.get_node("Profile1").disabled)
	assert(grid.get_node("Profile2").disabled)
	grid.get_node("Profile1").pressed.emit()
	assert(island.active_profile_id == 1 and island.loading_saved_game)
	assert(int(island.pending_load_data.current_island) == 3)
	island.queue_free()
	await process_frame
	island = fixture(directory)
	island._close_profile_menu()
	island._on_play_pressed()
	grid = island.profile_content.get_node("Profiles")
	grid.get_node("Profile2").pressed.emit()
	assert(island.active_profile_id == 2 and island.intro_started)
	assert(island._read_save_data(2).completed_quests.is_empty())
	assert(int(island._read_save_data(1).current_island) == 3)
	island.queue_free()
	await process_frame

	# Restart and Cancel do not write anything until Start New Game is confirmed.
	island = fixture(directory)
	island._on_play_pressed()
	island.profile_content.get_node("Profiles/Profile1").pressed.emit()
	menu_button(island, "Restart").pressed.emit()
	assert(not island.intro_started and island.active_profile_id == 0)
	assert(int(island._read_save_data(1).current_island) == 3)
	menu_button(island, "Cancel").pressed.emit()
	menu_button(island, "Continue").pressed.emit()
	assert(island.active_profile_id == 1 and island.loading_saved_game)
	assert(int(island.pending_load_data.current_island) == 3)
	# Saving while restore is pending must not overwrite the checkpoint with defaults.
	island._save_game_data()
	assert(int(island._read_save_data(1).current_island) == 3)
	island._restore_loaded_game()
	assert(island.Player.Libro and not island.loading_saved_game)
	assert(island.active_quests == ["find_pages"])
	island.Player.Level = 7
	island.Player.XP = 140
	island._save_game_data()
	assert(int(island._read_save_data(1).player_level) == 7)
	assert(int(island._read_save_data(2).player_level) == 1)
	island.queue_free()
	await process_frame

	island = fixture(directory)
	island._on_play_pressed()
	island.profile_content.get_node("Profiles/Profile1").pressed.emit()
	menu_button(island, "Restart").pressed.emit()
	menu_button(island, "Start New Game").pressed.emit()
	assert(island.intro_started and island.active_profile_id == 1)
	assert(island._read_save_data(1).completed_quests.is_empty())
	assert(int(island._read_save_data(1).player_level) == 1)
	assert(island.profile_saves.has_profile(2))
	island.queue_free()
	await process_frame

	# Both languages fit desktop and narrow mobile viewports.
	island = fixture(directory)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	for language in ["en", "tl"]:
		island.current_language = language
		for viewport_size in [Vector2i(960, 600), Vector2i(360, 640)]:
			root.size = viewport_size
			island._on_play_pressed()
			for frame in range(5):
				await process_frame
			grid = island.profile_content.get_node("Profiles")
			assert(grid.columns == (1 if viewport_size.x < 480 else 2), "Viewport %s, overlay %s, columns %d" % [viewport_size, island.profile_overlay.size, grid.columns])
			for button in grid.get_children():
				assert(button.get_global_rect().position.x >= 0)
				assert(button.get_global_rect().end.x <= viewport_size.x)
			assert(island.profile_content.get_child(0).text == island.localize("Select Profile"))
			assert(grid.get_node("Profile3").text.ends_with(island.localize("Empty")))
	island.queue_free()
	await process_frame

	# An unreadable save stays occupied and disabled rather than becoming a new game.
	var corrupt := FileAccess.open(island_profile_path(directory, 4), FileAccess.WRITE)
	corrupt.store_string("broken json")
	corrupt.close()
	island = fixture(directory)
	island._on_play_pressed()
	assert(island.profile_content.get_node("Profiles/Profile4").disabled)
	assert(island.profile_content.get_node("Profiles/Profile4").text.ends_with("Save unavailable"))
	island._on_profile_selected(4)
	assert(not island.intro_started and island.active_profile_id == 0)
	island.queue_free()
	await process_frame
	for filename in DirAccess.get_files_at(directory):
		assert(DirAccess.remove_absolute(directory.path_join(filename)) == OK)
	assert(DirAccess.remove_absolute(directory) == OK)
	print("PASS: Profile creation, island autosaves, loading, restart confirmation, save isolation, and bilingual responsive menus")
	quit()

func island_profile_path(directory: String, profile_id: int) -> String:
	return PROFILE_SAVES.new(directory).profile_path(profile_id)
