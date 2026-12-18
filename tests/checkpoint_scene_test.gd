extends SceneTree

const PROFILES = preload("res://Assets/Scripts/profile_saves.gd")
const ISLAND = preload("res://Assets/Scripts/island.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var directory := "res://.godot/checkpoint_scene_test_%d" % Time.get_ticks_usec()
	assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
	# Configure replacement scene instances before their _ready() runs.
	root.child_entered_tree.connect(func(node: Node):
		if node.get_script() == ISLAND:
			node.profile_saves = PROFILES.new(directory)
	)
	var map := load("res://Scenes/Island/Island.tscn") as PackedScene
	for finished_islands in [2, 5]:
		var data := {
			"version": 1,
			"player_level": 7,
			"player_xp": 120,
			"inventory": [{"item_id": "hp_potion", "quantity": 3}],
			"current_island": finished_islands + 1,
			"current_quest": ISLAND.ISLAND_MISSION_IDS[finished_islands],
			"completed_quests": ISLAND.ISLAND_MISSION_IDS.slice(0, finished_islands),
		}
		set_meta(ISLAND.CHECKPOINT_RETRY_META, {"profile_id": 2, "save_data": data})
		var game := map.instantiate()
		game.profile_saves = PROFILES.new(directory)
		root.add_child(game)
		current_scene = game
		await create_timer(1.3).timeout
		assert(game.GAME_START and not game.loading_saved_game)
		assert(game.active_profile_id == 2)
		assert(game.Player.HP == game.Player.MaxHP)
		assert(game.Player.inventory.slots[0].quantity == 3)
		game.Player.add_inventory_item("hp_potion")
		assert(int(game.profile_saves.read_profile(2).inventory[0].quantity) == 4)
		assert(not game.profile_saves.has_profile(1))
		assert(game.active_quests == [ISLAND.ISLAND_MISSION_IDS[finished_islands]])
		assert(not game.get_node("Screen/CanvasLayer/Screen/Fade").visible)
		assert(game.get_node("Screen/CanvasLayer/Screen/GameUI").visible)
		if finished_islands == 5:
			game.Player._start_spirit_sight()
			assert(game.Player.spirit_sight_active)
		var existing_tweens := get_processed_tweens()
		var tested_villager := false
		var tested_fisherman := false
		for enemy in get_nodes_in_group("enemy"):
			if enemy is Monster and not tested_villager:
				enemy._show_damage_text(10)
				tested_villager = true
			elif enemy is Fisherman and not tested_fisherman:
				enemy._show_damage_text(10)
				enemy._show_saved_text()
				tested_fisherman = true
		assert(tested_villager and tested_fisherman)
		var floating_text_tweens: Array[Tween] = []
		for tween in get_processed_tweens():
			if not existing_tweens.has(tween):
				floating_text_tweens.append(tween)
		assert(floating_text_tweens.size() == 3)
		var old_player_id: int = game.Player.get_instance_id()
		game.Player.TakeDamage(game.Player.MaxHP)
		await process_frame
		await process_frame
		assert(paused and game.game_over_running)
		assert(is_instance_valid(game.death_cinematic) and not is_instance_valid(game.death_menu))
		game.death_cinematic.advance(29.0)
		game.death_menu.find_child("Checkpoint", true, false).pressed.emit()
		await process_frame
		await process_frame
		for tween in floating_text_tweens:
			assert(not tween.is_valid(), "Floating text must stop as soon as the old label is freed")
		await create_timer(1.3).timeout
		game = current_scene
		assert(game != null and not paused)
		assert(game.Player.get_instance_id() != old_player_id)
		assert(game.GAME_START and not game.loading_saved_game)
		assert(game.Player.HP == game.Player.MaxHP and not game.Player.is_dead)
		assert(game.Player.inventory.slots[0].quantity == 4, "Collected items must survive real death/checkpoint reload")
		assert(game.active_profile_id == 2)
		assert(game.profile_saves.directory == directory)
		assert(not game.get_node("Screen/CanvasLayer/Screen/Fade").visible)
		print("Restored full map at checkpoint ", finished_islands)
		game.queue_free()
		await process_frame
	assert(DirAccess.remove_absolute(directory.path_join("kalaya_profile_2.json")) == OK)
	assert(DirAccess.remove_absolute(directory) == OK)
	print("PASS: Real death/checkpoint reload restores inventory, gameplay, HP, profile and quests, and cancels old floating text")
	quit()
