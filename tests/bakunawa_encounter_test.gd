extends SceneTree

const MAP = preload("res://Scenes/Island/Island.tscn")
const SAVES = preload("res://Assets/Scripts/profile_saves.gd")
var checks: int = 0
var failed: bool = false
var directory: String

class Rider extends CharacterBody3D:
	func _physics_process(delta: float) -> void:
		velocity += get_gravity() * delta
		move_and_slide()

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		if not failed:
			push_error(message)
		failed = true

func make_game(profile: int) -> Node3D:
	var game := MAP.instantiate() as Node3D
	game.profile_saves = SAVES.new(directory)
	root.add_child(game)
	current_scene = game
	game.active_profile_id = profile
	game.current_language = "en"
	game.GAME_START = true
	game.Player.GAME_STARTED = true
	game.Player.set_physics_process(false)
	game.completed_quests.assign(game.ISLAND_MISSION_IDS.slice(0, 6))
	game.MOON_EATENS = 6
	game._update_moon_ui()
	for identity in game.rescue_records:
		game.rescue_records[identity] = "saved"
	for index in range(12):
		game.rescue_records["Island_6/monsters/Wave_1_Villager_%d" % index] = "saved"
	return game

func settle_head(boss: Node3D, game: Node3D) -> void:
	for frame in range(150):
		boss._physics_process(1.0 / 60.0)
		game.Bakunawa.body_follower._process_modification_with_delta(1.0 / 60.0)

func complete_rhythm(boss: Node3D, touch: bool = false) -> void:
	var rhythm = boss._rhythm
	rhythm.set_process(false)
	var locations: Array[Vector2] = []
	for beat in range(5):
		check(rhythm.active and rhythm.beat_index == beat, "Rhythm presents five ordered targets")
		if not rhythm.active:
			return
		locations.append(rhythm._target.global_position)
		rhythm.elapsed = rhythm.target_seconds - (0.0 if rhythm.require_on_beat else 0.1)
		var position: Vector2 = rhythm._target.get_global_transform_with_canvas() * (rhythm._target.size * 0.5)
		if touch:
			var event := InputEventScreenTouch.new()
			event.position = position
			event.pressed = true
			root.push_input(event, true)
			event = InputEventScreenTouch.new()
			event.position = position
			event.pressed = false
			root.push_input(event, true)
		else:
			var event := InputEventMouseButton.new()
			event.position = position
			event.global_position = position
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = true
			root.push_input(event, true)
			event = InputEventMouseButton.new()
			event.position = position
			event.global_position = position
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = false
			root.push_input(event, true)
		await process_frame
		if beat < 4:
			check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Cursor stays visible between rhythm targets")
			rhythm._process(0.6)
	check(locations.size() == 5 and locations[0] != locations[1] and locations[1] != locations[2], "Targets appear at different screen positions")
	check(boss.state == boss.State.FINISHER, "Five correctly timed clicks release the finisher")

func release_finisher(boss: Node3D) -> void:
	boss._physics_process(0.28)
	boss._physics_process(0.28)
	await physics_frame
	await physics_frame
	boss._physics_process(0.52)
	await create_timer(0.5, true, false, true).timeout

func finish_ending(boss: Node3D, game: Node3D) -> void:
	for frame in range(2400):
		var step := Engine.time_scale / 60.0
		game.Bakunawa.body_follower._process_modification_with_delta(step)
		boss._update_ending(step)
		if boss.state in [boss.State.CREDITS, boss.State.COMPLETE]:
			break
	if boss.state == boss.State.CREDITS:
		boss._update_credits(2.0)
		boss._credits_layer._finish()

func run() -> void:
	directory = "res://.godot/boss_test_%d" % Time.get_ticks_usec()
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "Create isolated test saves")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(960, 700)
	var game = make_game(1)
	await process_frame
	await physics_frame
	var boss = game.get_node("BakunawaEncounter")
	check(boss.state == boss.State.DORMANT and not boss._panel.visible, "Boss and HUD wait for Island 6 completion")
	game.begin_final_encounter()
	boss.set_physics_process(false)
	check(game.get_node("Sounds/Ambient").playing and game.get_node("Sounds/fighitng").playing, "Ambient and battle music continue in the final island")
	check(boss.state == boss.State.ARRIVAL and game.active_quests.has("the_bakunawa"), "Island 6 continues into the final quest")
	check(game._get_current_island() == 7 and game._get_checkpoint_island() == 6, "Chapter 7 uses the Island 6 checkpoint")
	check(game.profile_saves.read_profile(1).current_island == 7, "Final encounter checkpoint saves successfully")
	check(boss.get_node("FloatingStones").get_child_count() == 8, "Eight stepping stones connect the shore to the attack platform")
	var first = boss.get_node("FloatingStones/Stone1")
	for stone in boss.get_node("FloatingStones").get_children():
		check(stone is AnimatableBody3D and stone.collision_layer == 1 and stone.visible, "Active stones are walkable moving physics platforms")
	# A real CharacterBody must ride the bobbing stone, dip it, then release it.
	var rider := Rider.new()
	rider.name = "Kalaya"
	rider.collision_layer = 2
	rider.collision_mask = 1
	rider.floor_snap_length = 0.35
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.0
	collider.shape = capsule
	rider.add_child(collider)
	root.add_child(rider)
	rider.global_position = first.global_position + Vector3.UP * 1.7
	for frame in range(100):
		await physics_frame
	check(rider.is_on_floor() and first.occupied and first._dip > 0.1, "Standing on the moving stone produces a controlled weight dip")
	var relative: Vector3 = rider.global_position - first.global_position
	for frame in range(60):
		await physics_frame
	check((rider.global_position - first.global_position).distance_to(relative) < 0.35, "CharacterBody stays carried by the moving platform")
	rider.global_position += Vector3.RIGHT * 10.0
	for frame in range(100):
		await physics_frame
	check(not first.occupied and absf(first._dip) < 0.04, "Stone recovers when Kalaya leaves")
	rider.queue_free()
	game.Player.global_position = boss.global_position + boss._forward * 7.0
	game.Player.is_swimming = true
	var health_before_fall: int = game.Player.HP
	boss._physics_process(0.55)
	boss._physics_process(0.55)
	check(game.Player.global_position.distance_to(boss._safe_ground + Vector3.UP * 0.5) < 0.01, "Falling into water returns Kalaya to the shore")
	check(not game.Player.is_swimming and game.Player.HP == health_before_fall - 10, "Water recovery resets swimming and applies the fall penalty")
	game.Player.global_position = boss._safe_ground + Vector3.UP * 0.15
	game.Player.is_dashing = true
	var health_before: int = game.Player.HP
	for frame in range(2100):
		boss._physics_process(1.0 / 60.0)
		game.Bakunawa.body_follower._process_modification_with_delta(1.0 / 60.0)
		if boss.state == boss.State.STAGGER:
			break
	check(boss._lunges >= 3 and boss._community_ready and boss.state == boss.State.STAGGER, "Three lunges lead to community noise and a stagger")
	check(game.Player.HP == health_before, "Moon Dash avoids the lunge damage")
	check(boss._ally_count >= 12 and boss._gong_positions.size() == 3, "Saved community gathers at all three shrine gongs")
	game.Player.is_dashing = false
	settle_head(boss, game)
	var hp_before: float = boss.hp
	boss._weakpoint.TakeDamage(100000)
	check(boss.hp == hp_before, "Normal attacks cannot bypass the rhythm requirement")
	var strike = boss.get_node("FloatingStones/StrikeStone")
	check(boss._weakpoint.global_position.distance_to(strike.global_position) < 3.4, "Glowing throat is reachable from the outer stone")
	# Reach the outer platform and use real desktop clicks on rhythm targets.
	game.Player.global_position = strike.global_position + Vector3.UP * 1.0
	game.Player.velocity = Vector3.ZERO
	game.Player.set_physics_process(true)
	for frame in range(60):
		await physics_frame
	check(game.Player.is_on_floor(), "Kalaya can stand on the strike platform")
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var previous_mouse_mode := Input.mouse_mode
	boss._physics_process(1.0 / 60.0)
	check(boss._rhythm.active and game.Player.encounter_input_locked, "Approaching the throat starts the rhythm and protects input from ordinary attacks")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Desktop rhythm shows the cursor")
	await complete_rhythm(boss)
	check(Input.mouse_mode == previous_mouse_mode, "Rhythm restores cursor mode %d; saved %d, current %d" % [previous_mouse_mode, boss._rhythm._previous_mouse_mode, Input.mouse_mode])
	await release_finisher(boss)
	check(boss.hp == hp_before - boss.max_hp * 0.25, "One rhythm finisher damages the exposed throat")
	boss._release_rhythm_hit()
	check(boss.hp == hp_before - boss.max_hp * 0.25, "A completed rhythm can only deal damage once")
	game.Player.set_physics_process(false)
	for hit in range(3):
		game.Player._reset_combo()
		boss._enter(boss.State.STAGGER, boss.stagger_duration)
		settle_head(boss, game)
		game.Player.global_position = strike.global_position + Vector3.UP * 0.5
		boss._start_rhythm()
		await complete_rhythm(boss, true)
		await release_finisher(boss)
	check(boss.state == boss.State.ENDING and is_zero_approx(boss.hp), "Four stagger strikes defeat Bakunawa at zero HP")
	boss._update_ending(0.4)
	check(boss.ending == "good" and game.final_ending == "good", "At least eighty percent restoration selects the good ending")
	check(boss.get_node("EndingStory").playing, "Defeating Bakunawa plays Story.mp3")
	finish_ending(boss, game)
	check(boss.state == boss.State.COMPLETE and is_equal_approx(Engine.time_scale, 1.0), "Ending restores the clock and finishes")
	check(game.MOON_EATENS == 0 and not game.Bakunawa.visible, "Good ending restores all seven moons and dismisses Bakunawa")
	check(not game.GAME_START and not game.Player.get_node("AbilityUI").visible and not game.get_node("Screen/CanvasLayer").visible, "Ending hides abilities, moons, settings, and gameplay UI")
	check(boss._end_panel.color == Color.BLACK and boss._ending_layer.visible, "Ending uses its own opaque black screen")
	check(game.profile_saves.read_profile(1).final_ending == "good", "Ending outcome and rescue records persist")
	game.queue_free()
	await process_frame
	# The alternative ending must be reachable from actual restoration statistics.
	game = make_game(2)
	await physics_frame
	game.rescue_records.clear()
	for index in range(20):
		game.rescue_records["test/%d" % index] = "saved" if index < 10 else "lost"
	game.begin_final_encounter()
	boss = game.get_node("BakunawaEncounter")
	boss.set_physics_process(false)
	boss.hp = boss.max_hp * 0.16
	boss._enter(boss.State.STAGGER, boss.stagger_duration)
	settle_head(boss, game)
	game.Player.global_position = boss._weakpoint.global_position
	boss._start_rhythm()
	await complete_rhythm(boss, true)
	await release_finisher(boss)
	boss._update_ending(0.4)
	finish_ending(boss, game)
	check(boss.ending == "bad" and game.final_ending == "bad" and game.MOON_EATENS == 7, "Low restoration reaches the eclipse ending and loses the seventh moon")
	check(game.profile_saves.read_profile(2).final_ending == "bad", "Bad ending saves independently in its own profile")
	game.queue_free()
	await process_frame
	# Loading a finished campaign restores the recorded ending, not another fight.
	game = make_game(1)
	game.pending_load_data = game.profile_saves.read_profile(1)
	game.loading_saved_game = true
	game._restore_loaded_game()
	await process_frame
	await process_frame
	boss = game.get_node("BakunawaEncounter")
	check(boss.state == boss.State.COMPLETE and boss.ending == "good", "A completed profile restores its ending without restarting combat")
	check(game.MOON_EATENS == 0 and not game.Bakunawa.visible and game._get_checkpoint_island() == 6, "Reloaded good ending preserves the moons and Island 6 checkpoint")
	game.queue_free()
	await process_frame
	for profile in [1, 2]:
		check(DirAccess.remove_absolute(directory.path_join("kalaya_profile_%d.json" % profile)) == OK, "Remove isolated save")
	check(DirAccess.remove_absolute(directory) == OK, "Remove test directory")
	await create_timer(1.3).timeout
	if not failed:
		print("PASS: Floating stones, Island 6 checkpoint, ambient/battle music, desktop clicks, mobile taps, five-beat rhythm, one finisher per opening, victory audio, and both saved endings work (%d checks)." % checks)
	quit(1 if failed else 0)
