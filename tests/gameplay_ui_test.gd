extends "res://tests/bakunawa_encounter_test.gd"

const RHYTHM_UI = preload("res://Scenes/Island/bakunawa_rhythm.gd")

func run() -> void:
	directory = "res://.godot/gameplay_ui_test_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var game = make_game(1)
	await physics_frame
	var quest: Label = game.quest_ui_label
	for view in [Vector2i(1280, 720), Vector2i(390, 844), Vector2i(844, 390)]:
		root.size = view
		for language in ["en", "tl"]:
			game.current_language = language
			game.update_quest_ui("Save the undead in every wave to gain help against Bakunawa.")
			for frame in range(5):
				await process_frame
			var rect := quest.get_global_rect()
			check(rect.position.x >= 0 and rect.end.x <= root.get_visible_rect().size.x and quest.get_visible_line_count() == quest.get_line_count(), "Mission dialogue fits %s in %s" % [language, view])
			check(quest.get_theme_stylebox("normal") is StyleBoxFlat and quest.get_theme_stylebox("normal").bg_color.a > 0.9, "The mission has a readable opaque dialogue background")
	game.update_quest_ui("")
	for frame in range(4):
		await process_frame
	check(quest.self_modulate.a == 0.0, "An empty quest does not leave an empty box")
	root.content_scale_size = Vector2i(1200, 850)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.size = Vector2i(390, 844)
	game.update_quest_ui("Save the undead in every wave to gain help against Bakunawa.")
	game.ShowIslandMission("Bakunawa is trying to eat the last moon!")
	for frame in range(5):
		await process_frame
	check(quest.get_global_rect().end.x <= root.get_visible_rect().size.x and quest.get_visible_line_count() == quest.get_line_count(), "Canvas stretch preserves mission padding and full dialogue")
	var announcement: Label = game.get_node("Screen/CanvasLayer/Screen/GameUI/GameMission/Label")
	check(announcement.get_theme_stylebox("normal") is StyleBoxFlat and announcement.get_global_rect().end.x <= root.get_visible_rect().size.x, "Island mission announcements share the dialogue box style and fit mobile")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var canvas := CanvasLayer.new()
	game.add_child(canvas)
	var rhythm := RHYTHM_UI.new()
	canvas.add_child(rhythm)
	rhythm.setup(game)
	rhythm.set_process(false)
	var hits: Array[int] = []
	rhythm.target_hit.connect(func(beat: int): hits.append(beat))
	rhythm.start_round(1.0)
	for beat in range(5):
		rhythm._target.pressed.emit()
		check(hits.size() == beat + 1 and rhythm._hit_audio.playing, "Each successful rhythm tap plays its gong exactly once")
		check(get_nodes_in_group("gong_hit_ripples").size() == beat + 1, "Each successful rhythm tap creates a ripple")
		rhythm.press_target()
		check(hits.size() == beat + 1, "Duplicate touch/mouse events cannot duplicate hit feedback")
		if beat < 4:
			rhythm._process(0.6)
	check(not rhythm.active and get_nodes_in_group("gong_hit_ripples")[-1].is_visible_in_tree(), "The fifth hit's ripple remains visible after the target closes")
	for ripple in get_nodes_in_group("gong_hit_ripples"):
		ripple._process(1.0)
	await process_frame
	check(get_nodes_in_group("gong_hit_ripples").is_empty(), "Hit ripples clean themselves up")
	rhythm.start_round(1.0, true)
	rhythm.elapsed = 0.0
	rhythm.press_target()
	check(not rhythm.active and hits.size() == 5 and get_nodes_in_group("gong_hit_ripples").is_empty(), "A mistimed strict beat does not play successful-hit feedback")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(directory.path_join("kalaya_profile_1.json"))
	DirAccess.remove_absolute(directory)
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: Bilingual mission boxes, mobile wrapping, empty objectives, five gong sounds and ripples, duplicate input, strict timing, and cleanup (%d checks)." % checks)
	quit(1 if failed else 0)
