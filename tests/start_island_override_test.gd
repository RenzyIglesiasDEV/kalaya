extends SceneTree

const MAP = preload("res://Scenes/Island/Island.tscn")
const SAVES = preload("res://Assets/Scripts/profile_saves.gd")
var directory: String
var checks := 0
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		push_error(message)
		failed = true


func make_game(target: int) -> Node3D:
	var game := MAP.instantiate() as Node3D
	game.profile_saves = SAVES.new(directory)
	game.get_node("Characters/Kalaya").start_island = target
	root.add_child(game)
	current_scene = game
	game.current_language = "en"
	game.Player.set_physics_process(false)
	return game


func check_start(game: Node3D, target: int) -> void:
	var player = game.Player
	check(game.GAME_START and player.GAME_STARTED and player.test_start_applied, "Island %d override starts gameplay" % target)
	check(game.completed_quests == game.ISLAND_MISSION_IDS.slice(0, target - 1), "Only Islands 1 through %d are completed, using canonical mission IDs" % (target - 1))
	check(game.active_quests == [game.ISLAND_MISSION_IDS[target - 1]], "Island %d has only its own active mission" % target)
	check(game._get_current_island() == target and game.final_ending.is_empty(), "Campaign progress matches the selected island")
	var island := game.get_node("Island_%d" % target)
	var spawn := island.get_node_or_null("spawn") as Marker3D
	if spawn == null:
		spawn = island.get_node("Spawn_%d_Target" % target) as Marker3D
	check(player.global_position.distance_to(spawn.global_position + Vector3.UP * 0.15) < 0.02, "Kalaya uses Island %d's authored spawn marker" % target)
	check(player.camera.current and player.camera.global_position.distance_to(player.global_position + player.CAMERA_OFFSET) < 0.02, "The camera moves with Kalaya immediately")
	check(player.Libro == (target > 2) and player.moon_dash_unlocked == (target > 3) and player.spirit_sight_unlocked == (target > 4), "Island %d receives the abilities earned before it" % target)
	check(game.MOON_EATENS == target - 1, "Moon progression matches completed islands")
	check(not game.intro_active and not game.get_node("Screen/CanvasLayer/Screen/Tutorial").visible and game.tutorial_step == game.required_keys.size(), "The earlier intro and tutorial cannot overwrite this mission")
	check(not game.get_node("Screen/CanvasLayer/Screen/Buttons").visible and not game.get_node("Screen/CanvasLayer/Screen/UI").visible and game.get_node("Screen/CanvasLayer/Screen/GameUI").visible, "The direct test start shows gameplay without the lobby covering it")
	for number in range(1, 7):
		for collider in game.get_node("Island_%d/Barrier" % number).find_children("*", "CollisionShape3D", true, false):
			check(collider.disabled == (number <= target), "Barrier %d matches selected Island %d" % [number, target])
	var data: Dictionary = game.profile_saves.read_profile(game.active_profile_id)
	check(data.current_island == target and data.completed_quests == game.completed_quests, "The selected start and earlier missions are saved to the active profile")
	for identity in game.rescue_records:
		for number in range(1, target):
			if str(identity).begins_with("Island_%d/" % number):
				check(game.rescue_records[identity] == "saved", "Skipped islands retain their restored community in the ledger")
	var before: Array = game.completed_quests.duplicate()
	player._apply_test_start_island()
	check(game.completed_quests == before, "Applying the override again does not repeat its progression")


func run() -> void:
	directory = "res://.godot/start_override_test_%d" % Time.get_ticks_usec()
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "Create isolated override saves")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(960, 700)
	for target in range(2, 7):
		var game = make_game(target)
		game._start_new_profile(1, true)
		await process_frame
		await process_frame
		await physics_frame
		await process_frame
		check_start(game, target)
		if target == 6:
			check(game.get_node("BakunawaEncounter").state == game.get_node("BakunawaEncounter").State.DORMANT, "Starting on Island 6 does not skip its waves and jump to Bakunawa")
			game.Player.set_physics_process(true)
			await create_timer(2.4).timeout
			var waves := game.get_node("Island_6")
			check(waves.Entered and waves.wave_active and waves.current_wave == 1, "Island 6's first wave begins after the real spawn settles on the island")
			check(game.Player.global_position.y > 0.0 and game.Player.HP > 0, "Kalaya stays on Island 6 instead of falling below the terrain")
		game.queue_free()
		await process_frame
	# Continuing a profile applies the explicit Inspector override after loading.
	for finished_campaign in [false, true]:
		var game = make_game(6)
		var completed: Array = game.ISLAND_MISSION_IDS.duplicate() if finished_campaign else ["find_elder"]
		check(game.profile_saves.write_profile(2, {"version": 1, "current_island": 7 if finished_campaign else 2,
			"current_quest": "" if finished_campaign else "find_book", "completed_quests": completed,
			"player_level": 7, "player_xp": 120, "inventory": [{"item_id": "hp_potion", "quantity": 3}],
			"final_ending": "good" if finished_campaign else ""}), "Create a saved profile to continue")
		game._continue_profile(2)
		await process_frame
		await process_frame
		await physics_frame
		await process_frame
		check_start(game, 6)
		check(game.Player.Level == 7 and game.Player.XP == 120 and game.Player.inventory.slots[0].quantity == 3, "The start override retains the loaded level, XP, and inventory")
		check(game.get_node("BakunawaEncounter").state == game.get_node("BakunawaEncounter").State.DORMANT, "A finished profile starts the selected island instead of reopening the old ending")
		game.queue_free()
		await process_frame
	# A lower override must also clear later missions and unearned abilities.
	var game = make_game(2)
	game._continue_profile(2)
	await process_frame
	await process_frame
	await physics_frame
	await process_frame
	check_start(game, 2)
	game.queue_free()
	await process_frame
	# 1 remains a normal new game; selecting an override is optional.
	game = make_game(1)
	game._start_new_profile(3)
	check(game.intro_active and not game.GAME_START and game.completed_quests.is_empty(), "Start Island 1 retains the normal opening and progression")
	game.queue_free()
	await process_frame
	for profile in [1, 2, 3]:
		check(DirAccess.remove_absolute(directory.path_join("kalaya_profile_%d.json" % profile)) == OK, "Remove isolated override profile")
	check(DirAccess.remove_absolute(directory) == OK, "Remove isolated override directory")
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: Island-start overrides 2–6 complete earlier missions, spawn at authored markers, unlock the proper abilities, update moons/barriers/rescues/save data, override continued and finished profiles, preserve inventory, and start Island 6's real wave without skipping it (%d checks)." % checks)
	quit(1 if failed else 0)
