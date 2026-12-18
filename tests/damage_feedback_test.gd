extends "res://tests/bakunawa_encounter_test.gd"


func run() -> void:
	directory = "res://.godot/damage_feedback_test_%d" % Time.get_ticks_usec()
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "Create isolated damage-feedback saves")
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var game = make_game(1)
	await physics_frame
	var player = game.Player
	var feedback = player.damage_feedback
	feedback.set_process(false)
	feedback._update_feedback(1.0)
	check(not feedback.visible, "Healthy gameplay has no red overlay")
	player.TakeDamage(10)
	check(player.HP == 90 and feedback.visible and feedback.intensity > 0.5, "A real hit immediately flashes a noticeable red vignette")
	feedback._update_feedback(0.2)
	var fading: float = feedback.intensity
	player.TakeDamage(5)
	check(feedback.intensity > fading, "Repeated hits restart the flash instead of being lost during its fade")
	feedback._update_feedback(1.0)
	check(not feedback.visible, "A hit fades away at healthy HP")
	player.TakeDamage(60)
	feedback._update_feedback(1.0)
	check(player.HP == 25 and feedback.visible, "Critical HP retains a warning after the hit flash ends")
	var first_pulse: float = feedback.intensity
	feedback._update_feedback(0.4)
	check(not is_equal_approx(first_pulse, feedback.intensity), "Critical health visibly pulses")
	feedback._update_feedback(4.0)
	check(feedback.visible, "The critical warning persists until health recovers")
	player.add_inventory_item("hp_potion")
	check(player.use_inventory_potion(0), "An actual inventory potion heals critical health")
	feedback._update_feedback(1.0)
	check(player.HP == 35 and not feedback.visible, "Healing above critical HP clears the warning")
	player.MaxHP = 200
	player.HP = 50
	feedback._update_feedback(1.0)
	check(feedback.visible, "Critical health uses the maximum-health ratio")
	for view_size in [Vector2i(1280, 720), Vector2i(390, 844), Vector2i(844, 390)]:
		root.size = view_size
		for frame in range(4):
			await process_frame
		check(feedback.vignette.get_global_rect().is_equal_approx(root.get_visible_rect()), "Vignette fills %s" % view_size)
	root.content_scale_size = Vector2i(1200, 850)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	for frame in range(4):
		await process_frame
	check(feedback.vignette.get_global_rect().is_equal_approx(root.get_visible_rect()), "Vignette follows canvas stretch")
	check(feedback.vignette.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The overlay leaves mouse and touch controls usable")
	player.ending_active = true
	feedback._update_feedback(0.01)
	check(not feedback.visible, "Ending cinematics stay free of combat warnings")
	player.TakeDamage(20)
	check(player.HP == 50 and not feedback.visible, "Protected ending hits cannot flash or change health")
	player.ending_active = false
	player.GAME_STARTED = false
	feedback._update_feedback(1.0)
	check(not feedback.visible, "Lobby and intro stay free of combat warnings")
	player.GAME_STARTED = true
	player.HP = player.MaxHP
	player.TakeDamage(0)
	player.TakeDamage(-10)
	feedback._update_feedback(1.0)
	check(player.HP == player.MaxHP and not feedback.visible, "Zero and negative damage do not flash or heal")
	player.is_dead = true
	feedback._update_feedback(1.0)
	check(not feedback.visible, "Death clears any combat vignette")
	game.queue_free()
	await process_frame
	check(not is_instance_valid(feedback), "Leaving the scene cleans up damage feedback")
	check(DirAccess.remove_absolute(directory.path_join("kalaya_profile_1.json")) == OK, "Remove isolated damage-feedback profile")
	check(DirAccess.remove_absolute(directory) == OK, "Remove isolated damage-feedback directory")
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: Damage flashes, repeated hits, pulsing critical HP, potion recovery, maximum HP, responsive coverage, touch input, cinematic suppression, and cleanup (%d checks)." % checks)
	quit(1 if failed else 0)
