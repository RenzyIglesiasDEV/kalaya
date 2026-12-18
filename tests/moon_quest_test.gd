extends SceneTree

class TestIsland extends "res://Assets/Scripts/island.gd":
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass

func _initialize() -> void:
	run.call_deferred()

func attach(parent: Node, node: Node, node_name: String) -> Node:
	node.name = node_name
	parent.add_child(node)
	return node

func run() -> void:
	var island := TestIsland.new()
	island.current_language = "en"
	attach(island, Camera3D.new(), "EnvCamera")
	var characters := attach(island, Node3D.new(), "Characters")
	attach(characters, CharacterBody3D.new(), "Kalaya")
	attach(characters, Node3D.new(), "Bakunawa")
	var sounds := attach(island, Node.new(), "Sounds")
	attach(sounds, AudioStreamPlayer.new(), "Play")
	attach(sounds, AudioStreamPlayer.new(), "Story")
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	attach(island, environment, "WorldEnvironment")
	var water := attach(island, Node3D.new(), "Water")
	attach(water, MeshInstance3D.new(), "Water")
	var screen := attach(island, Node.new(), "Screen")
	var canvas := attach(screen, CanvasLayer.new(), "CanvasLayer")
	var ui := attach(canvas, Control.new(), "Screen")
	attach(ui, Label.new(), "Dialog")
	var game_ui := attach(ui, Control.new(), "GameUI")
	attach(game_ui, Label.new(), "QuestLabel")
	var center := attach(game_ui, Label.new(), "CenterText") as Label
	var moons_ui := attach(game_ui, Control.new(), "Moons")
	var moons := attach(island, Node3D.new(), "MOONS")
	for index in range(1, 8):
		attach(moons_ui, TextureRect.new(), "Moon_%d" % index)
		attach(moons, Node3D.new(), "Moon_%d" % index)
	root.add_child(island)
	island.MOON_EATENS = 1
	island._update_moon_ui()
	island.active_quests.append("find_elder")
	island.complete_quest("find_elder")
	assert(island.MOON_EATENS == 1, "Island 1 must not consume another moon")
	var expected := 1
	for quest in island.MOON_QUESTS:
		island.active_quests.append(quest)
		island.complete_quest(quest)
		assert(center.text == "Quest Completed!")
		assert(island.MOON_EATENS == expected)
		await create_timer(1.3).timeout
		assert(center.text == "Quest Completed!", "Completion banner must show before the moon announcement")
		await create_timer(0.3).timeout
		expected += 1
		assert(island.MOON_EATENS == expected)
		var announcement := center.text
		assert(announcement == "Bakunawa ate the %s moon" % ["", "", "2nd", "3rd", "4th", "5th", "6th"][expected])
		island.ShowCenterText("Quest Completed!")
		assert(center.text == announcement, "Other banners must not overwrite the moon announcement")
		island.complete_quest(quest)
		assert(island.MOON_EATENS == expected, "Duplicate completion must not eat again")
		for index in range(1, 8):
			assert(moons.get_node("Moon_%d" % index).visible == (index > expected))
			assert((moons_ui.get_node("Moon_%d" % index).modulate == Color.WHITE) == (index > expected))
		await create_timer(2.5).timeout
	island.active_quests.append("the_bakunawa")
	island.complete_quest("the_bakunawa")
	island.eatmoon()
	assert(island.MOON_EATENS == 6 and moons.get_node("Moon_7").visible)
	await create_timer(3.0).timeout
	assert(not island.moon_announcement_active)
	print("PASS: Islands 2–6 eat one moon each; correct UI, ordinals, banner protection, and one moon remaining")
	island.queue_free()
	await process_frame
	quit()
