extends Node3D
signal quest_completed_animation_done
signal language_changed(language: String)

@export var mobile_mode: bool = false
const CORRUPTED_VILLAGER_SCENE = preload("res://Scenes/Character/CorruptedVillager.tscn")
const LOCALIZATION = preload("res://Assets/Scripts/localization.gd")
const PROFILE_SAVES = preload("res://Assets/Scripts/profile_saves.gd")
const PAPER = preload("res://Assets/Scripts/parchment_ui.gd")
const QUEST_DIALOGUE_STYLE = preload("res://Assets/UI/quest_dialogue.tres")
const DEATH_CINEMATIC = preload("res://Scenes/Island/game_over_cinematic.gd")
const LANGUAGE_SETTINGS_PATH := "user://kalaya_settings.cfg"
const SAVE_VERSION := 1
const CHECKPOINT_RETRY_META := &"kalaya_checkpoint_retry"
const PHYSICAL_ISLAND_COUNT := 6
var rescue_records: Dictionary = {}
var final_ending: String = ""
var _rescue_candidates: Array[Node3D] = []
var _rescue_check_time: float = 0.0

@onready var camera: Camera3D = $EnvCamera
@onready var Player: CharacterBody3D = $Characters/Kalaya
@onready var PlaySound = $Sounds/Play
@onready var StorySound = $Sounds/Story
@onready var Bakunawa=$Characters/Bakunawa
@onready var env = $WorldEnvironment.environment
@onready var water_mesh: MeshInstance3D = $Water/Water

@export_group("After Intro Atmosphere")
@export var post_intro_fog_tint: Color = Color(0.55, 0.18, 0.16)
@export_range(0.0, 1.0, 0.01) var post_intro_fog_tint_strength: float = 0.28
var _original_fog_color: Color
var _original_volumetric_fog_albedo: Color
var _fire_light_visibility: Dictionary = {}

@export_group("Player Water Ripple")
@export var ripple_strength: float = 0.65
@export var ripple_radius: float = 3.0
@export var ripple_frequency: float = 10.0
@export var ripple_speed: float = 5.0
@export var ripple_sharpness: float = 4.0
@export var ripple_color: Color = Color(0.75, 0.9, 1.0, 1.0)
@export var ripple_shallow_contact_height: float = 0.55
@export var ripple_max_visible_depth: float = 2.0
var water_material: ShaderMaterial
@export_group("Shake Settings")
@export var shake_strength: float = 0.5  # How far the camera moves
@export var shake_fade: float = 2.0      # How fast the shake stops
var MOON_EATENS = 0
const MOON_QUESTS := ["find_book", "find_pages", "help_fishermen", "ancestral_land", "waves_of_undead"]
var center_text_tween: Tween
var moon_announcement_active: bool = false
var current_shake_priority: float = 0.0
var INTRO_STORY = [
	# --- ANG GINTONG PANAHON ---
	{
		"duration": 9.0, 
		"dialog": "Sa mga pampang ng Kalaya na laging nasisikatan ng araw, payapa ang pamumuhay ng Tribong Er."
	},
	{
		"duration": 9.0, 
		"dialog": "Umalingawngaw ang tawa sa ilalim ng mga puno ng palmera, at biniyayaan kami ng Pitong Buwan ng walang hanggang liwanag."
	},
	# --- ANG PAGDATING NG TRAGEDYA ---
	{
		"duration": 9.0, 
		"dialog": "Ngunit ang dalampasigan ay lumamig. Mula sa kailaliman ng dagat, isang bangungot ang gumising."
	},
	{
		"duration": 4.0, 
		"dialog": "Bakunawa... ang Serpiyente ng Kawalan, ay bumangon upang angkinin ang apoy ng kalangitan."
	},
	{
		"duration": 4.0, 
		"dialog": "Sa isang iglap, nilamon ang unang buwan. Ang langit ay dumanak ng dugo patungo sa walang katapusang gabi."
	},
	# --- ANG PAGTAWAG SA BAYANI ---
	{
		"duration": 5.0, 
		"dialog": "Ngayon, ang mga sinaunang lagim ay gumagala sa aming mga landas. May mga halimaw na umaatungal sa dilim ng aming mga tahanan."
	},
	{
		"duration": 6.0, 
		"dialog": "Kalaya, anak ng Er... ikaw ang huling kislap. Pandayin mo ang liwanag, o tuluyan na tayong maglalaho."
	}
]
@onready var narration_label: Label = $Screen/CanvasLayer/Screen/Dialog
var _narration_source: Variant = ""
var _narration_layout_ready := false
var _narration_layout_queued := false
var _quest_layout_queued := false
var _quest_style_scale := 0.0

@export_group("Cinematic Sequences")
## Drag your Camera Position markers here (Point A, B, C, D, etc.)
@export var movement_points: Array[Node3D] = []
## Drag your LookAt targets here. (Index 0 is for the first move, Index 1 for second, etc.)
@export var target_points: Array[Node3D] = []

var GAME_START = false
var intro_active: bool = false
var intro_tweens: Array[Tween] = []
var first_moon_swallowing: bool = false
var waiting_for_first_moon_narration: bool = false
const ISLAND_MISSION_IDS := [
	"find_elder",
	"find_book",
	"find_pages",
	"help_fishermen",
	"ancestral_land",
	"waves_of_undead",
	"the_bakunawa",
]
const ISLAND_MISSION_DESCRIPTIONS := {
	"find_elder": "Hanapin ang Nakatatanda malapit sa Sagradong Toldang Pamunuan.",
	"find_book": "Hanapin ang Unang Kapiraso ng Buwan sa kailaliman ng mga Yungib.",
	"find_pages": "Hanapin ang nawawalang Pahina",
	"help_fishermen": "Tulungan ang mga Mangingisda",
	"ancestral_land": "Find and Defeat Corrupted Elder Spirits",
	"waves_of_undead": "Save undead every waves to use help against Bakunawa",
	"the_bakunawa": "Defeat Bakunawa",
}
var current_language: String = LOCALIZATION.TAGALOG
var language_overlay: Control
var pause_overlay: Control
var loading_saved_game: bool = false
var _test_start_after_load: bool = false
var pending_load_data: Dictionary = {}
var profile_saves = PROFILE_SAVES.new()
var active_profile_id: int = 0
var profile_overlay: Control
var profile_content: VBoxContainer
var profile_load_only: bool = false
var profile_migration_failed: bool = false
var is_shaking: bool = false
var EarthQuakeDone = false
var game_over_running: bool = false
var death_menu: CanvasLayer
var death_cinematic: Node3D
var death_choice_made: bool = false
var tutorial_step: int = 0
var required_keys = ["move_forward", "move_left", "move_backward", "move_right", "attack"]
var key_labels = ["Press 'W' to move forward", "Press 'A' to move left", "Press 'S' to move backward", "Press 'D' to move right", "Click 'Left Mouse' to Attack"]


@export var active_quests = []
var completed_quests = []
@onready var quest_ui_label = $Screen/CanvasLayer/Screen/GameUI/QuestLabel # Create this Label in your UI

@export_group("Speed Settings")
## Speed for each segment. If you have 3 segments, add 3 speeds here.
@export var segment_speeds: Array[float] = [4.0, 6.0]
## How long to wait between segments
@export var pause_between_segments: float = 1.0

func _replace_monsters_with_corrupted_villagers() -> void:
	var monster_paths = [
		"Island_2/Monster",
		"Island_3/monsters/Monster_1",
		"Island_3/monsters/Monster_2",
		"Island_3/monsters/Monster_3",
	]

	for monster_path in monster_paths:
		var old_monster = get_node_or_null(monster_path)
		if not old_monster:
			continue

		var parent = old_monster.get_parent()
		var original_name = old_monster.name
		var original_index = old_monster.get_index()
		var original_global_position = old_monster.global_position
		var original_global_rotation = old_monster.global_rotation
		var original_is_ready = old_monster.isReady if "isReady" in old_monster else true

		old_monster.name = original_name + "_old"
		var villager = CORRUPTED_VILLAGER_SCENE.instantiate()
		parent.add_child(villager)
		villager.name = original_name
		parent.move_child(villager, original_index)
		villager.global_position = original_global_position
		villager.global_rotation = original_global_rotation
		villager.isReady = original_is_ready
		old_monster.queue_free()

func add_quest(quest_id: String, description: String):
	if quest_id not in completed_quests and quest_id not in active_quests:
		active_quests.append(quest_id)
		
		# Make sure the label is visible and reset to white for the new quest
		quest_ui_label.text = localize("Current Quest: ") + localize(description)
		_queue_quest_layout()
		quest_ui_label.modulate = Color.WHITE
		quest_ui_label.modulate.a = 1.0
		
		print("Quest Started: " + quest_id)
		$Sounds/Play.play()
func PlayDrum():
	$Sounds/Play.play()
func complete_quest(quest_id: String):
	if game_over_running:
		return
	if quest_id in active_quests:
		active_quests.erase(quest_id)
		completed_quests.append(quest_id)
		_open_completed_island_and_next(quest_id)
		_save_game_data()
		if quest_id in MOON_QUESTS:
			eatmoon()
		
		update_quest_ui("Quest Complete!") # Temporary text for the "Win" feeling
		
		# Animation Sequence
		var tw = create_tween()
		# 1. Turn Gold to celebrate
		tw.tween_property(quest_ui_label, "modulate", Color.GOLD, 0.5)
		# 2. Stay on screen for 2 seconds
		tw.tween_interval(2.0)
		# 3. Fade out
		tw.tween_property(quest_ui_label, "modulate:a", 0.0, 0.3)
		
		# 4. CRITICAL: Once it vanishes, we can clear the text safely
		tw.tween_callback(func(): 
			update_quest_ui("")
			print("Label cleared after completion.")
			quest_completed_animation_done.emit()
		)
		
		print("Quest Finished: " + quest_id)
		

func update_quest_ui(text: String):
	quest_ui_label.text = (localize("Current Quest: ") + localize(text)) if not text.is_empty() else ""
	quest_ui_label.modulate.a = 1.0
	_queue_quest_layout()

func show_game_over() -> void:
	if game_over_running:
		return
	game_over_running = true
	death_choice_made = false
	var final_encounter := get_node_or_null("BakunawaEncounter")
	if final_encounter != null:
		final_encounter.cancel_for_death()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	if Player is Kalaya and Player.has_node("Node3D/Skeleton3D"):
		death_cinematic = DEATH_CINEMATIC.new()
		add_child(death_cinematic)
		death_cinematic.finished.connect(_show_death_choices)
		death_cinematic.setup(self)
	else:
		_show_death_choices()


func _show_death_choices() -> void:
	if is_instance_valid(death_menu):
		return
	death_menu = CanvasLayer.new()
	death_menu.name = "DeathMenu"
	death_menu.layer = 2000
	death_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(death_menu)
	var black := ColorRect.new()
	black.name = "Background"
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	death_menu.add_child(black)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 16.0
	scroll.offset_top = 16.0
	scroll.offset_right = -16.0
	scroll.offset_bottom = -16.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	black.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var column := VBoxContainer.new()
	column.name = "Choices"
	column.add_theme_constant_override("separation", 20)
	center.add_child(column)
	black.resized.connect(func(): column.custom_minimum_size.x = clampf(black.size.x - 48.0, 220.0, 440.0))
	column.custom_minimum_size.x = clampf(black.size.x - 48.0, 220.0, 440.0)
	var title := _profile_label(localize("GAME OVER"), 44)
	title.add_theme_color_override("font_color", Color(0.95, 0.18, 0.18, 1.0))
	column.add_child(title)
	column.add_child(_profile_label(localize("Last checkpoint: Island %d") % _get_checkpoint_island()))
	var checkpoint := _profile_button(localize("Checkpoint"), _on_checkpoint_pressed)
	checkpoint.name = "Checkpoint"
	column.add_child(checkpoint)
	column.add_child(_profile_label(localize("Returning to the lobby erases this profile's progress."), 16))
	var lobby := _profile_button(localize("Return to Lobby"), _on_death_lobby_pressed)
	lobby.name = "ReturnToLobby"
	column.add_child(lobby)
	get_tree().paused = true
	checkpoint.grab_focus()

func _get_checkpoint_island() -> int:
	var checkpoint := 1
	for index in range(ISLAND_MISSION_IDS.size()):
		if ISLAND_MISSION_IDS[index] in completed_quests:
			checkpoint = index + 1
	return mini(checkpoint, PHYSICAL_ISLAND_COUNT)

func _on_checkpoint_pressed() -> void:
	if not game_over_running or death_choice_made or not is_instance_valid(death_menu):
		return
	death_choice_made = true
	# Carry this profile through the scene reset without changing any save files.
	get_tree().set_meta(CHECKPOINT_RETRY_META, {
		"profile_id": active_profile_id,
		"save_data": _build_save_data(),
	})
	_reload_after_death()

func _on_death_lobby_pressed() -> void:
	if not game_over_running or death_choice_made or not is_instance_valid(death_menu):
		return
	death_choice_made = true
	if active_profile_id != 0 and not profile_saves.delete_profile(active_profile_id):
		death_choice_made = false
		var choices := death_menu.find_child("Choices", true, false)
		if not choices.has_node("SaveError"):
			var error_label := _profile_label(localize("Could not reset this profile. Please try again."), 16)
			error_label.name = "SaveError"
			choices.add_child(error_label)
		return
	if get_tree().has_meta(CHECKPOINT_RETRY_META):
		get_tree().remove_meta(CHECKPOINT_RETRY_META)
	active_profile_id = 0
	pending_load_data.clear()
	loading_saved_game = false
	_reload_after_death()

func _reload_after_death() -> void:
	get_tree().paused = false
	GAME_START = false
	var error := _reload_game_scene()
	if error != OK:
		if get_tree().has_meta(CHECKPOINT_RETRY_META):
			get_tree().remove_meta(CHECKPOINT_RETRY_META)
		death_choice_made = false
		get_tree().paused = true
		push_error("Could not reload the game scene: %s" % error)

func _reload_game_scene() -> Error:
	return get_tree().reload_current_scene()

func _resume_checkpoint() -> void:
	if not get_tree().has_meta(CHECKPOINT_RETRY_META):
		return
	var retry: Dictionary = get_tree().get_meta(CHECKPOINT_RETRY_META)
	get_tree().remove_meta(CHECKPOINT_RETRY_META)
	active_profile_id = int(retry.get("profile_id", 0))
	pending_load_data = retry.get("save_data", {}).duplicate(true)
	if pending_load_data.is_empty():
		active_profile_id = 0
		return
	loading_saved_game = true
	_test_start_after_load = false
	Player.HP = Player.MaxHP
	Player.is_dead = false
	Player.velocity = Vector3.ZERO
	Player._refresh_stat_hud()
	$Screen/CanvasLayer/Screen/Buttons.hide()
	$Screen/CanvasLayer/Screen/UI.hide()
	intro_active = true
	_finish_intro(true)

func show_beta_test_complete() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1000
	add_child(layer)
	var black := ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color(0, 0, 0, 0)
	layer.add_child(black)
	var message := Label.new()
	message.set_anchors_preset(Control.PRESET_FULL_RECT)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 56)
	message.add_theme_color_override("font_color", Color(1.0, 0.78, 0.24, 1.0))
	message.add_theme_color_override("font_shadow_color", Color.BLACK)
	message.add_theme_constant_override("shadow_outline_size", 10)
	message.text = localize("BETA TEST COMPLETED\n\nFinal Island In Development")
	message.modulate.a = 0.0
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(message)
	var back_to_lobby := Button.new()
	back_to_lobby.text = localize("BACK TO LOBBY")
	back_to_lobby.set_anchors_preset(Control.PRESET_CENTER)
	back_to_lobby.offset_left = -145.0
	back_to_lobby.offset_top = 120.0
	back_to_lobby.offset_right = 145.0
	back_to_lobby.offset_bottom = 184.0
	back_to_lobby.add_theme_font_size_override("font_size", 22)
	back_to_lobby.add_theme_color_override("font_color", Color(1.0, 0.88, 0.58, 1.0))
	var normal_style := StyleBoxFlat.new()
	normal_style.bg_color = Color(0.22, 0.12, 0.03, 0.96)
	normal_style.border_color = Color(1.0, 0.68, 0.18, 1.0)
	normal_style.set_border_width_all(2)
	normal_style.set_corner_radius_all(10)
	var hover_style := normal_style.duplicate()
	hover_style.bg_color = Color(0.43, 0.25, 0.05, 1.0)
	back_to_lobby.add_theme_stylebox_override("normal", normal_style)
	back_to_lobby.add_theme_stylebox_override("hover", hover_style)
	back_to_lobby.modulate.a = 0.0
	back_to_lobby.pressed.connect(func(): get_tree().reload_current_scene())
	layer.add_child(back_to_lobby)
	var fade := create_tween()
	fade.tween_property(black, "color:a", 1.0, 0.8)
	fade.parallel().tween_property(message, "modulate:a", 1.0, 0.8)
	fade.parallel().tween_property(back_to_lobby, "modulate:a", 1.0, 0.8)

func _ready() -> void:
	mobile_mode = mobile_mode or OS.has_feature("android")
	_setup_narration_layout()
	quest_ui_label.minimum_size_changed.connect(_queue_quest_layout)
	get_viewport().size_changed.connect(_queue_quest_layout)
	_queue_quest_layout()
	_setup_intro_atmosphere()
	Bakunawa.deactivate_after_intro()
	$Characters/BakunawaSplash.burst_started.connect(Bakunawa.trigger_splash_shake)
	_load_language_setting()
	_setup_language_menu()
	_setup_lobby_buttons()
	_setup_pause_menu()
	_refresh_lobby_language()
	$Screen/CanvasLayer/Skip.hide()
	$Screen/CanvasLayer/Skip.pressed.connect(_on_skip_pressed)
	if Player and "mobile_mode" in Player:
		Player.mobile_mode = mobile_mode
	_setup_island_barriers()
	_setup_water_ripple()
	_setup_rescue_tracking()
	if get_tree().has_meta(CHECKPOINT_RETRY_META):
		_resume_checkpoint.call_deferred()
	#_replace_monsters_with_corrupted_villagers()

	_initialize_cinematic_camera()

func begin_final_encounter() -> void:
	if "the_bakunawa" not in completed_quests:
		$BakunawaEncounter.begin_encounter()

func _setup_rescue_tracking() -> void:
	for candidate in get_tree().get_nodes_in_group("enemy"):
		if is_ancestor_of(candidate) and (candidate.has_signal("converted") or candidate.has_signal("restored")):
			register_rescue_candidate(candidate)

func register_rescue_candidate(candidate: Node3D) -> void:
	var identity := str(candidate.get_meta("rescue_id", str(get_path_to(candidate))))
	candidate.set_meta("rescue_id", identity)
	if not rescue_records.has(identity):
		rescue_records[identity] = "pending"
	if not _rescue_candidates.has(candidate):
		_rescue_candidates.append(candidate)
	for signal_name in ["converted", "restored"]:
		if candidate.has_signal(signal_name) and not candidate.is_connected(signal_name, _record_rescue_saved):
			candidate.connect(signal_name, _record_rescue_saved)

func _record_rescue_saved(candidate: Node3D) -> void:
	rescue_records[str(candidate.get_meta("rescue_id", str(get_path_to(candidate))))] = "saved"
	_save_game_data()

func get_rescue_summary() -> Dictionary:
	var saved := 0
	var lost := 0
	for result in rescue_records.values():
		saved += 1 if result == "saved" else 0
		lost += 1 if result == "lost" else 0
	return {"saved": saved, "lost": lost, "total": rescue_records.size(), "ratio": float(saved) / maxi(1, rescue_records.size())}

func get_island_6_saved_count() -> int:
	var count := 0
	for identity in rescue_records:
		if (str(identity).begins_with("Island_6/") or str(identity).begins_with("legacy_island_6/")) and rescue_records[identity] == "saved":
			count += 1
	return count

func _update_rescue_hazards(delta: float) -> void:
	if not GAME_START or game_over_running:
		return
	_rescue_check_time += delta
	if _rescue_check_time < 0.5:
		return
	_rescue_check_time = 0.0
	var retained: Array[Node3D] = []
	for candidate in _rescue_candidates:
		if not is_instance_valid(candidate):
			continue
		var identity := str(candidate.get_meta("rescue_id", ""))
		if rescue_records.get(identity, "") != "pending":
			continue
		if candidate.get("isReady") != true or candidate.get("is_dead") == true or candidate.global_position.y > -5.0:
			retained.append(candidate)
			continue
		rescue_records[identity] = "lost"
		var parent := candidate.get_parent()
		while parent != null and parent != self:
			if parent.has_method("on_villager_lost"):
				parent.on_villager_lost(candidate)
				break
			if parent.has_method("Die"):
				parent.Die()
				break
			parent = parent.get_parent()
		candidate.queue_free()
		_save_game_data()
	_rescue_candidates = retained

func _setup_intro_atmosphere() -> void:
	# Keep the authored density, energy, and distance settings in this environment.
	env = env.duplicate()
	$WorldEnvironment.environment = env
	_original_fog_color = env.fog_light_color
	_original_volumetric_fog_albedo = env.volumetric_fog_albedo
	$IntroWeather.setup(env, post_intro_fog_tint, post_intro_fog_tint_strength)
	for light in get_tree().get_nodes_in_group("post_intro_fire_lights"):
		if is_ancestor_of(light):
			_fire_light_visibility[light] = light.visible
	_set_post_intro_fog(false)
	_set_island_fires_active(false)

func _set_post_intro_fog(after_intro: bool) -> void:
	env.fog_enabled = true
	var weather := get_node_or_null("IntroWeather")
	if weather != null:
		weather.set_storm_immediate(after_intro)
		return
	var amount := post_intro_fog_tint_strength if after_intro else 0.0
	env.fog_light_color = _original_fog_color.lerp(post_intro_fog_tint, amount)
	env.volumetric_fog_albedo = _original_volumetric_fog_albedo.lerp(post_intro_fog_tint, amount)

func _set_island_fires_active(active: bool) -> void:
	var fires := get_node_or_null("Fires") as Node3D
	if fires != null:
		fires.visible = active
	for fire in get_tree().get_nodes_in_group("island_fire_effects"):
		if is_ancestor_of(fire):
			fire.set_intro_complete(active)
	# These two authored torch lights sit beside, rather than inside, fire scenes.
	for light in _fire_light_visibility:
		if is_instance_valid(light):
			light.visible = active and _fire_light_visibility[light]

func _get_cinematic_target(segment: int) -> Node3D:
	if segment >= 0 and segment < target_points.size() and is_instance_valid(target_points[segment]):
		return target_points[segment]
	var fallback := get_node_or_null("Island_1/Island_1_Target") as Node3D
	return fallback if is_instance_valid(fallback) else Player

func _look_at_cinematic_target(target: Node3D) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(target):
		return
	var direction := target.global_position - camera.global_position
	if direction.length_squared() <= 0.000001:
		return
	var up := Vector3.FORWARD if absf(direction.normalized().dot(Vector3.UP)) > 0.999 else Vector3.UP
	camera.look_at(target.global_position, up)

func _initialize_cinematic_camera() -> void:
	if not is_instance_valid(camera) or movement_points.is_empty() or not is_instance_valid(movement_points[0]):
		return
	camera.global_position = movement_points[0].global_position
	_look_at_cinematic_target(_get_cinematic_target(0))

func _setup_lobby_buttons() -> void:
	for child in $Screen/CanvasLayer/Screen/Buttons.get_children():
		if child is Button:
			PAPER.button(child)
	var load_button := $Screen/CanvasLayer/Screen/Buttons/Load as Button
	var exit_button := $Screen/CanvasLayer/Screen/Buttons/Exit as Button
	profile_migration_failed = not profile_saves.migrate_legacy_save()
	load_button.visible = _has_saved_profiles()
	if not get_viewport().size_changed.is_connected(_layout_lobby_buttons):
		get_viewport().size_changed.connect(_layout_lobby_buttons)
	_layout_lobby_buttons()
	_setup_profile_menu()
	if not load_button.pressed.is_connected(_on_load_pressed):
		load_button.pressed.connect(_on_load_pressed)
	if not exit_button.pressed.is_connected(_on_exit_pressed):
		exit_button.pressed.connect(_on_exit_pressed)

func _layout_lobby_buttons() -> void:
	var menu := $Screen/CanvasLayer/Screen/Buttons
	var buttons: Array[Button] = []
	for name in ["Load", "Play", "Language", "Exit"]:
		var button := menu.get_node_or_null(name) as Button
		if button and button.visible:
			buttons.append(button)
	var viewport_size := get_viewport().get_visible_rect().size
	var width := minf(viewport_size.x - 48, 320)
	var height := 60.0 if viewport_size.y >= 500 else 48.0
	var total_height := buttons.size() * (height + 10) - 10
	var top := maxf(16, minf(viewport_size.y * 0.48, viewport_size.y - total_height - 24))
	for index in range(buttons.size()):
		var button := buttons[index]
		button.set_anchors_preset(Control.PRESET_TOP_LEFT)
		button.position = Vector2((viewport_size.x - width) / 2, top + index * (height + 10)) - menu.global_position
		button.size = Vector2(width, height)
		button.add_theme_font_size_override("font_size", 32 if viewport_size.x >= 480 else 28)

func _setup_profile_menu() -> void:
	profile_overlay = ColorRect.new()
	profile_overlay.name = "ProfileMenu"
	profile_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	profile_overlay.color = Color(0.01, 0.015, 0.025, 0.92)
	profile_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	profile_overlay.z_index = 150
	$Screen/CanvasLayer/Screen.add_child(profile_overlay)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 16.0
	scroll.offset_top = 16.0
	scroll.offset_right = -16.0
	scroll.offset_bottom = -16.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	profile_overlay.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var panel := PanelContainer.new()
	PAPER.panel(panel)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	profile_content = VBoxContainer.new()
	profile_content.add_theme_constant_override("separation", 14)
	margin.add_child(profile_content)
	profile_overlay.resized.connect(_resize_profile_menu)
	_resize_profile_menu()
	profile_overlay.hide()

func _resize_profile_menu() -> void:
	profile_content.custom_minimum_size.x = clampf(profile_overlay.size.x - 88.0, 220.0, 520.0)
	var grid := profile_content.get_node_or_null("Profiles") as GridContainer
	if grid:
		grid.columns = 1 if profile_overlay.size.x < 480.0 else 2

func _profile_label(text: String, font_size: int = 18) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	PAPER.label(label)
	return label

func _profile_button(text: String, action: Callable) -> Button:
	var button := _create_pause_menu_button("ProfileAction", Vector2.ZERO)
	button.text = text
	button.custom_minimum_size = Vector2(0, 62)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(action)
	return button

func _clear_profile_menu(title: String, detail: String = "") -> void:
	for child in profile_content.get_children():
		profile_content.remove_child(child)
		child.queue_free()
	profile_content.add_child(_profile_label(title, 28))
	if not detail.is_empty():
		profile_content.add_child(_profile_label(detail))

func _show_profile_menu(load_only: bool = false) -> void:
	if intro_active or GAME_START:
		return
	profile_load_only = load_only
	profile_migration_failed = not profile_saves.migrate_legacy_save()
	_clear_profile_menu(localize("Select Profile"), localize("Load Game") if load_only else localize("New Game"))
	var grid := GridContainer.new()
	grid.name = "Profiles"
	grid.columns = 1 if profile_overlay.size.x < 480.0 else 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	profile_content.add_child(grid)
	for profile_id in range(1, PROFILE_SAVES.MAX_PROFILES + 1):
		var data := _read_save_data(profile_id)
		var occupied: bool = profile_saves.has_profile(profile_id)
		var unavailable := (occupied and data.is_empty()) or (profile_id == 1 and profile_migration_failed)
		var summary := localize("Empty") if not occupied else _profile_summary(data)
		if unavailable:
			summary = localize("Save unavailable")
		var button := _profile_button((localize("Profile %d") % profile_id) + "\n" + summary, _on_profile_selected.bind(profile_id))
		button.name = "Profile%d" % profile_id
		button.custom_minimum_size.y = 100.0
		button.add_theme_font_size_override("font_size", 16)
		button.clip_text = true
		button.disabled = unavailable or (load_only and data.is_empty())
		grid.add_child(button)
	if profile_migration_failed:
		profile_content.add_child(_profile_label(localize("Your previous save could not be copied to Profile 1. It has been kept safe."), 16))
	profile_content.add_child(_profile_button(localize("Back"), _close_profile_menu))
	profile_overlay.show()

func _profile_summary(data: Dictionary) -> String:
	var completed: Array = data.get("completed_quests", [])
	var last_completed := 0
	for quest_id in ISLAND_MISSION_IDS:
		if quest_id not in completed:
			break
		last_completed += 1
	if last_completed > 0:
		return localize("Island %d completed") % last_completed
	return localize("Island %d in progress") % int(data.get("current_island", 1))

func _on_profile_selected(profile_id: int) -> void:
	var data := _read_save_data(profile_id)
	if data.is_empty():
		if not profile_load_only and not profile_saves.has_profile(profile_id):
			_start_new_profile(profile_id)
		return
	if profile_load_only:
		_continue_profile(profile_id)
	else:
		_show_saved_profile(profile_id)

func _show_saved_profile(profile_id: int) -> void:
	var data := _read_save_data(profile_id)
	_clear_profile_menu(localize("Profile %d") % profile_id, _profile_summary(data))
	profile_content.add_child(_profile_button(localize("Continue"), _continue_profile.bind(profile_id)))
	profile_content.add_child(_profile_button(localize("Restart"), _confirm_profile_restart.bind(profile_id)))
	profile_content.add_child(_profile_button(localize("Back"), _show_profile_menu.bind(profile_load_only)))

func _confirm_profile_restart(profile_id: int) -> void:
	_clear_profile_menu(localize("Restart Profile %d?") % profile_id, localize("This will replace this profile's progress with a new game."))
	profile_content.add_child(_profile_button(localize("Start New Game"), _start_new_profile.bind(profile_id, true)))
	profile_content.add_child(_profile_button(localize("Cancel"), _show_saved_profile.bind(profile_id)))

func _start_new_profile(profile_id: int, replace_existing: bool = false) -> void:
	if intro_active or GAME_START or profile_id < 1 or profile_id > PROFILE_SAVES.MAX_PROFILES:
		return
	if profile_saves.has_profile(profile_id) and not replace_existing:
		_show_saved_profile(profile_id)
		return
	active_profile_id = profile_id
	if not _create_new_game_save():
		active_profile_id = 0
		_clear_profile_menu(localize("Could not save profile"), localize("Your game could not be saved. Please try again."))
		profile_content.add_child(_profile_button(localize("Back"), _show_profile_menu.bind(false)))
		return
	loading_saved_game = false
	_test_start_after_load = false
	if "test_start_applied" in Player:
		Player.test_start_applied = false
	pending_load_data.clear()
	_close_profile_menu()
	_begin_intro()

func _continue_profile(profile_id: int) -> void:
	if intro_active or GAME_START:
		return
	var data := _read_save_data(profile_id)
	if data.is_empty():
		_show_profile_menu(profile_load_only)
		return
	active_profile_id = profile_id
	loading_saved_game = true
	_test_start_after_load = "start_island" in Player and int(Player.start_island) > 1
	pending_load_data = data
	_close_profile_menu()
	_begin_intro()

func _close_profile_menu() -> void:
	profile_overlay.hide()

func _setup_pause_menu() -> void:
	var settings_button := $Screen/CanvasLayer/Screen/GameUI/Settings as BaseButton
	if not settings_button.pressed.is_connected(_show_pause_menu):
		settings_button.pressed.connect(_show_pause_menu)

	pause_overlay = ColorRect.new()
	pause_overlay.set_script(preload("res://Scenes/UI/pause_menu.gd"))
	pause_overlay.game = self
	pause_overlay.name = "PauseMenu"
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.color = Color(0.01, 0.015, 0.025, 0.84)
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.z_index = 200
	$Screen/CanvasLayer/Screen.add_child(pause_overlay)

	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -210.0
	panel.offset_top = -165.0
	panel.offset_right = 210.0
	panel.offset_bottom = 165.0
	PAPER.panel(panel)
	pause_overlay.add_child(panel)

	var title := Label.new()
	title.name = "Title"
	title.position = Vector2(30, 30)
	title.size = Vector2(360, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	PAPER.label(title)
	panel.add_child(title)

	var resume_button := _create_pause_menu_button("Resume", Vector2(70, 120))
	resume_button.name = "Resume"
	resume_button.pressed.connect(_resume_game)
	panel.add_child(resume_button)

	var main_menu_button := _create_pause_menu_button("MainMenu", Vector2(70, 210))
	main_menu_button.pressed.connect(_on_pause_main_menu_pressed)
	panel.add_child(main_menu_button)

	_refresh_pause_menu_language()
	pause_overlay.hide()

func _create_pause_menu_button(button_name: String, button_position: Vector2) -> Button:
	var button := Button.new()
	button.name = button_name
	button.position = button_position
	button.size = Vector2(280, 64)
	button.add_theme_font_size_override("font_size", 24)
	PAPER.button(button)
	return button

func _show_pause_menu() -> void:
	if not GAME_START or not pause_overlay or game_over_running:
		return
	if Player.has_method("_on_close_pressed"):
		Player._on_close_pressed()
	if "inventory_ui" in Player and is_instance_valid(Player.inventory_ui):
		Player.inventory_ui.close()
	pause_overlay.show()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true

func _resume_game() -> void:
	get_tree().paused = false
	pause_overlay.hide()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if mobile_mode else Input.MOUSE_MODE_CAPTURED)

func _on_pause_main_menu_pressed() -> void:
	if not GAME_START or game_over_running:
		return
	_save_game_data()
	if get_tree().has_meta(CHECKPOINT_RETRY_META):
		get_tree().remove_meta(CHECKPOINT_RETRY_META)
	get_tree().paused = false
	GAME_START = false
	pause_overlay.hide()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var error := _reload_game_scene()
	if error != OK:
		GAME_START = true
		pause_overlay.show()
		get_tree().paused = true
		push_error("Could not return to the main menu: %s" % error)

func _refresh_pause_menu_language() -> void:
	if not pause_overlay:
		return
	var panel := pause_overlay.get_child(0)
	panel.get_node("Title").text = localize("Game Paused")
	panel.get_node("Resume").text = localize("Resume Game")
	panel.get_node("MainMenu").text = localize("Main Menu")

func _has_saved_profiles() -> bool:
	for profile_id in range(1, PROFILE_SAVES.MAX_PROFILES + 1):
		if not profile_saves.read_profile(profile_id).is_empty():
			return true
	return false

func _read_save_data(profile_id: int = 0) -> Dictionary:
	return profile_saves.read_profile(active_profile_id if profile_id == 0 else profile_id)

func _write_save_data(data: Dictionary) -> bool:
	var saved: bool = profile_saves.write_profile(active_profile_id, data)
	if not saved:
		push_error("Could not save Profile %d." % active_profile_id)
	return saved

func _get_current_island() -> int:
	for index in range(ISLAND_MISSION_IDS.size()):
		if ISLAND_MISSION_IDS[index] not in completed_quests:
			return index + 1
	return ISLAND_MISSION_IDS.size()

func _get_current_quest() -> String:
	for quest_id in ISLAND_MISSION_IDS:
		if quest_id not in completed_quests:
			return quest_id
	return ""

func _build_save_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"player_level": maxi(int(Player.Level), 1),
		"player_xp": maxi(int(Player.XP), 0),
		"inventory": Player.inventory.to_save_data() if "inventory" in Player else [],
		"current_island": _get_current_island(),
		"current_quest": _get_current_quest(),
		"completed_quests": completed_quests.duplicate(),
		"language": current_language,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"rescue_records": rescue_records.duplicate(),
		"final_ending": final_ending,
	}

func _save_game_data() -> void:
	if not is_instance_valid(Player) or active_profile_id == 0 or loading_saved_game or game_over_running:
		return
	_write_save_data(_build_save_data())

func _create_new_game_save() -> bool:
	var data := _build_save_data()
	data["player_level"] = 1
	data["player_xp"] = 0
	data["current_island"] = 1
	data["current_quest"] = ISLAND_MISSION_IDS[0]
	data["completed_quests"] = []
	data["inventory"] = []
	data["rescue_records"] = {}
	data["final_ending"] = ""
	if not _write_save_data(data):
		return false
	active_quests.clear()
	completed_quests.clear()
	final_ending = ""
	for identity in rescue_records:
		rescue_records[identity] = "pending"
	Player.Level = 1
	Player.XP = 0
	if Player.has_method("restore_inventory"):
		Player.restore_inventory([])
	return true

func localize(source: Variant) -> String:
	return LOCALIZATION.translate(source, current_language)

func set_narration_text(source: Variant) -> void:
	_narration_source = source
	narration_label.text = localize(source)
	_queue_narration_layout()

func _setup_narration_layout() -> void:
	_narration_layout_ready = true
	narration_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	narration_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	narration_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	narration_label.add_theme_font_override("font", preload("res://Assets/Fonts/Montserrat-SemiBold.ttf"))
	narration_label.minimum_size_changed.connect(_queue_narration_layout)
	get_viewport().size_changed.connect(_queue_narration_layout)
	_queue_narration_layout()

func _queue_narration_layout() -> void:
	if _narration_layout_ready and not _narration_layout_queued:
		_narration_layout_queued = true
		_layout_narration.call_deferred()

func _layout_narration() -> void:
	_narration_layout_queued = false
	var view := get_viewport().get_visible_rect().size
	var window := Vector2(get_window().size)
	var scale_factor := minf(view.x / maxf(window.x, 1.0), view.y / maxf(window.y, 1.0))
	narration_label.add_theme_font_size_override("font_size", maxi(1, roundi((22.0 if window.x < 600 else 26.0) * scale_factor)))
	narration_label.add_theme_constant_override("line_spacing", roundi(4.0 * scale_factor))
	narration_label.size.x = minf(1000.0, window.x - 48.0) * scale_factor
	narration_label.size.y = narration_label.get_minimum_size().y
	var bottom_margin := 190.0 if window.x < 600 and Player.GAME_STARTED else 88.0
	narration_label.position = Vector2((view.x - narration_label.size.x) * 0.5, view.y - bottom_margin * scale_factor - narration_label.size.y)

func _queue_quest_layout() -> void:
	if not _quest_layout_queued:
		_quest_layout_queued = true
		_layout_quest_dialogue.call_deferred()

func _layout_quest_dialogue() -> void:
	_quest_layout_queued = false
	var view := get_viewport().get_visible_rect().size
	var window := Vector2(get_window().size)
	var pixel_scale := minf(view.x / maxf(window.x, 1.0), view.y / maxf(window.y, 1.0))
	quest_ui_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var compact := window.x < 600
	var width := minf(530.0, window.x - 32.0) if window.x >= 900 or compact else window.x - 302.0
	quest_ui_label.size.x = width * pixel_scale
	quest_ui_label.add_theme_font_size_override("font_size", maxi(1, roundi((16.0 if window.x < 600 else 18.0) * pixel_scale)))
	if not is_equal_approx(_quest_style_scale, pixel_scale):
		_quest_style_scale = pixel_scale
		var style := QUEST_DIALOGUE_STYLE.duplicate() as StyleBoxFlat
		style.content_margin_left = 18.0 * pixel_scale
		style.content_margin_right = 18.0 * pixel_scale
		style.content_margin_top = 12.0 * pixel_scale
		style.content_margin_bottom = 12.0 * pixel_scale
		quest_ui_label.add_theme_stylebox_override("normal", style)
	quest_ui_label.size.y = quest_ui_label.get_minimum_size().y
	var left: float = (view.x - quest_ui_label.size.x) * 0.5 if window.x >= 900 or compact else 286.0 * pixel_scale
	quest_ui_label.position = Vector2(left, (196.0 if compact else 76.0) * pixel_scale)
	quest_ui_label.self_modulate.a = 0.0 if quest_ui_label.text.is_empty() else 1.0
	var mission := get_node_or_null("Screen/CanvasLayer/Screen/GameUI/GameMission/Label") as Label
	if mission != null:
		mission.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		mission.size.x = minf(420.0, window.x - 48.0) * pixel_scale
		mission.add_theme_font_size_override("font_size", maxi(1, roundi(18.0 * pixel_scale)))
		mission.size.y = mission.get_minimum_size().y
		mission.position = Vector2(24.0 * pixel_scale, 36.0 * pixel_scale)

func _load_language_setting() -> void:
	var config := ConfigFile.new()
	if config.load(LANGUAGE_SETTINGS_PATH) != OK:
		return
	var saved_language := str(config.get_value("display", "language", LOCALIZATION.TAGALOG))
	if saved_language in [LOCALIZATION.TAGALOG, LOCALIZATION.ENGLISH]:
		current_language = saved_language

func _save_language_setting() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "language", current_language)
	config.save(LANGUAGE_SETTINGS_PATH)

func _setup_language_menu() -> void:
	var language_button := $Screen/CanvasLayer/Screen/Buttons/Language as Button
	if not language_button.pressed.is_connected(_show_language_menu):
		language_button.pressed.connect(_show_language_menu)

	language_overlay = ColorRect.new()
	language_overlay.name = "LanguageMenu"
	language_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	language_overlay.color = Color(0.01, 0.015, 0.025, 0.88)
	language_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	language_overlay.z_index = 100
	$Screen/CanvasLayer/Screen.add_child(language_overlay)

	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -190.0
	panel.offset_top = -135.0
	panel.offset_right = 190.0
	panel.offset_bottom = 135.0
	PAPER.panel(panel)
	language_overlay.add_child(panel)

	var title := Label.new()
	title.position = Vector2(20, 25)
	title.size = Vector2(340, 50)
	title.text = "Pumili ng Wika"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	PAPER.label(title)
	panel.add_child(title)

	var tagalog_button := _create_language_option("Tagalog", Vector2(35, 100))
	tagalog_button.pressed.connect(_select_language.bind(LOCALIZATION.TAGALOG))
	panel.add_child(tagalog_button)
	var english_button := _create_language_option("English", Vector2(200, 100))
	english_button.pressed.connect(_select_language.bind(LOCALIZATION.ENGLISH))
	panel.add_child(english_button)
	language_overlay.hide()

func _create_language_option(label_text: String, button_position: Vector2) -> Button:
	var button := Button.new()
	button.position = button_position
	button.size = Vector2(145, 75)
	button.text = label_text
	button.add_theme_font_size_override("font_size", 22)
	PAPER.button(button)
	return button

func _show_language_menu() -> void:
	language_overlay.show()

func _select_language(language: String) -> void:
	current_language = language
	_save_language_setting()
	_refresh_lobby_language()
	_refresh_pause_menu_language()
	set_narration_text(_narration_source)
	language_changed.emit(language)
	language_overlay.hide()

func _refresh_lobby_language() -> void:
	$Screen/CanvasLayer/Screen/Buttons/Play.text = localize("New Game")
	$Screen/CanvasLayer/Screen/Buttons/Load.text = localize("Load Game")
	$Screen/CanvasLayer/Screen/Buttons/Exit.text = localize("Exit")
	$Screen/CanvasLayer/Screen/Buttons/Language.text = (
		"Wika: Tagalog" if current_language == LOCALIZATION.TAGALOG
		else "Language: English"
	)
	$Screen/CanvasLayer/Skip.text = localize("SKIP INTRO")
	$Screen/CanvasLayer/Screen/UI/Label2.text = localize("KALAYA: TAGABANTAY NG PITONG BUWAN")
	$Screen/CanvasLayer/Screen/GameUI/Book/Label.text = localize("Libro ng Liwanag")
	if is_instance_valid(Player):
		Player._refresh_ability_book()

func _setup_island_barriers() -> void:
	for island_number in range(1, PHYSICAL_ISLAND_COUNT + 1):
		_set_island_barrier_active(island_number, true)

func _set_island_barrier_active(island_number: int, active: bool) -> void:
	var barrier := get_node_or_null("Island_%d/Barrier" % island_number) as StaticBody3D
	if not barrier:
		push_warning("Island_%d needs a StaticBody3D named Barrier." % island_number)
		return
	for child in barrier.find_children("*", "CollisionShape3D", true, false):
		var collision_shape := child as CollisionShape3D
		collision_shape.set_deferred("disabled", not active)

func _open_completed_island_and_next(quest_id: String) -> void:
	var mission_index := ISLAND_MISSION_IDS.find(quest_id)
	if mission_index < 0:
		return
	# Keep every completed island and the newly unlocked quest island open.
	# Only islands beyond the current progression remain blocked.
	_set_barrier_progression(mini(mission_index + 2, ISLAND_MISSION_IDS.size()))

func _set_barrier_progression(unlocked_through_island: int) -> void:
	for island_number in range(1, PHYSICAL_ISLAND_COUNT + 1):
		_set_island_barrier_active(island_number, island_number > unlocked_through_island)

func prepare_barrier_for_test_start(island_number: int) -> void:
	if island_number < 1 or island_number > ISLAND_MISSION_IDS.size():
		return
	_set_barrier_progression(island_number)
	
func _process(delta):
	_update_rescue_hazards(delta)
	_update_water_ripple()
	if current_shake_priority > 0.005:
		# Gradually reduce the shake intensity over time
		current_shake_priority = lerp(current_shake_priority, 0.0, shake_fade * delta)
		is_shaking = true
		# Apply random offset to the camera
		camera.h_offset = randf_range(-current_shake_priority, current_shake_priority)
		camera.v_offset = randf_range(-current_shake_priority, current_shake_priority)
	else:
		# Reset camera to center when shake is over
		camera.h_offset = 0
		camera.v_offset = 0
		if is_shaking and not EarthQuakeDone:
			_on_shake_finished()

func _setup_water_ripple() -> void:
	if not water_mesh or not water_mesh.material_override is ShaderMaterial:
		push_warning("Water ripple requires a ShaderMaterial on Water/Water.")
		return

	water_material = water_mesh.material_override as ShaderMaterial
	water_material.set_shader_parameter("ripple_strength", ripple_strength)
	water_material.set_shader_parameter("ripple_radius", ripple_radius)
	water_material.set_shader_parameter("ripple_frequency", ripple_frequency)
	water_material.set_shader_parameter("ripple_speed", ripple_speed)
	water_material.set_shader_parameter("ripple_sharpness", ripple_sharpness)
	water_material.set_shader_parameter("ripple_color", ripple_color)

func _update_water_ripple() -> void:
	if not water_material or not Player:
		return

	water_material.set_shader_parameter("ripple_position", Player.global_position)
	var horizontal_speed := Vector2(Player.velocity.x, Player.velocity.z).length()

	# The player's origin is at her feet. Detect proximity to the rendered water
	# surface as well as the swimming state so shallow shoreline steps ripple too.
	var water_half_height := water_mesh.global_transform.basis.y.length() * 0.5
	var water_surface_y := water_mesh.global_position.y + water_half_height
	var player_feet_y := Player.global_position.y
	var touching_shallow_water := (
		player_feet_y <= water_surface_y + ripple_shallow_contact_height
		and player_feet_y >= water_surface_y - ripple_max_visible_depth
	)
	var touches_water = Player.is_swimming or touching_shallow_water
	var activity := clampf(horizontal_speed / 2.5, 0.0, 1.0) if touches_water else 0.0
	water_material.set_shader_parameter("ripple_activity", activity)
		
func _on_shake_finished():
	if not intro_active:
		return
	if not EarthQuakeDone:
		Bakunawa.activate_for_intro()
		EarthQuakeDone = true
		camera.look_at($MOONS/Moon_1.global_position)
		# go To Watch
		var tw = _create_intro_tween()
		tw.tween_property(camera, "global_position", $CinematicPoints/Watch.global_position, 1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		# 1. Teleport to start of segment (This creates the 'Cut' effect)
		tw.tween_callback(func(): 
			camera.global_position = $CinematicPoints/Watch.global_position
			camera.look_at($MOONS/Moon_1.global_position)
			Bakunawa.fly_to_first_moon($MOONS/Moon_1.global_position, moon_vanish)
			$Characters/BakunawaSplash.arm_emergence()
		)
		
		
func start_tutorial_phase():
	tutorial_step = 0
	if mobile_mode:
		key_labels = [
			"Move the Joystick Up to move forward",
			"Move the Joystick Left to move left",
			"Move the Joystick Down to move backward",
			"Move the Joystick Right to move right",
			"Press the Attack Button to Attack"
		]
		$Screen/CanvasLayer/Screen/Tutorial/Control.visible = false
	else:
		$Screen/CanvasLayer/Screen/Tutorial/Control.visible = true
	update_tutorial_ui()
	$Sounds/Ambient.play()
	$Screen/CanvasLayer/Screen/GameUI/Moons.visible = true
	
func update_tutorial_ui():
	narration_label.modulate.a = 1.0
	set_narration_text(key_labels[tutorial_step])


func _input(event):
	if game_over_running:
		return
	# Only run if we are in the tutorial phase (steps 0 to 4)
	if GAME_START:
		if tutorial_step < required_keys.size():
			var action_to_check = required_keys[tutorial_step]
				
			if event.is_action_pressed(action_to_check):
					
				var key = $Screen/CanvasLayer/Screen/Tutorial/Control.get_node(required_keys[tutorial_step])
				if key:
					key.color = Color(0.569, 0.569, 0.569, 0.586)
				advance_tutorial()
			
			
func advance_tutorial():
	
	tutorial_step += 1
	
	# Create a quick "Success" flash effect on the text
	var flash = create_tween()
	flash.tween_property(narration_label, "modulate", Color.GREEN, 0.1)
	flash.tween_property(narration_label, "modulate", Color.WHITE, 0.1)
	
	if tutorial_step < required_keys.size():
		update_tutorial_ui()
	else:
		finish_tutorial()
		$Screen/CanvasLayer/Screen/Tutorial.visible = false
		$Screen/CanvasLayer/Screen/GameUI.visible = true
		$Characters/Kalaya.showUI()
		# second quest test
		#add_quest("ancestral_land", "Help Fishermen back to Normal")
		add_quest("find_elder", "Hanapin ang Nakatatanda malapit sa Sagradong Toldang Pamunuan.")
#		# HERE START QUEST 1

func finish_tutorial():
	set_narration_text("Nawa'y ikaw ay Magwagi, Kalaya.")
	var t = create_tween()
	t.tween_interval(2.0)
	t.tween_property(narration_label, "modulate:a", 0.0, 1.0)
	# Here you can enable enemy AI or actual gameplay mechanics
	
func start_cinematic() -> void:
	if not is_instance_valid(camera):
		return
	var tween: Tween = null
	
	# We loop through pairs: (Point 0 -> 1), (Point 2 -> 3), etc.
	# Or if you want a continuous path, change the step to 1.
	# For your "Cut" style (A to B, then jump C to D), we step by 2.
	for i in range(0, movement_points.size() - 1, 2):
		var start_p = movement_points[i]
		var end_p = movement_points[i+1]
		if not is_instance_valid(start_p) or not is_instance_valid(end_p):
			continue
		
		# Get the target for this specific pair (Segment 0, 1, 2...)
		var segment := floori(i / 2.0)
		var current_target := _get_cinematic_target(segment)
		if not is_instance_valid(current_target):
			continue
		if tween == null:
			tween = _create_intro_tween()
		# Get speed for this segment, or default to 4.0 if not enough speeds in array
		var current_speed = segment_speeds[segment] if segment < segment_speeds.size() else 4.0

		# 1. Teleport to start of segment (This creates the 'Cut' effect)
		tween.tween_callback(func(): 
			if is_instance_valid(start_p):
				camera.global_position = start_p.global_position
			_look_at_cinematic_target(current_target)
		)

		# 2. Move to end of segment
		tween.tween_property(camera, "global_position", end_p.global_position, current_speed)\
			.set_trans(Tween.TRANS_SINE)\
			.set_ease(Tween.EASE_IN_OUT)
		
		# 3. Keep looking at the target during the move
		tween.parallel().tween_method(
			func(_val): _look_at_cinematic_target(current_target), 
			0.0, 1.0, current_speed
		)
		
		# 4. Add pause before the next cut (unless it's the last one)
		if i + 2 < movement_points.size():
			tween.tween_interval(pause_between_segments)
	
	if tween:
		tween.finished.connect(StartShake)
	
func StartShake():
	if not intro_active:
		return
	current_shake_priority = 0.8
	var weather := get_node_or_null("IntroWeather")
	if weather != null:
		weather.begin_storm()
	
func _on_cinematic_finished() -> void:
	camera.current = false
	var player_cam = Player.get_node_or_null("Camera")
	if player_cam:
		player_cam.make_current()

# Play Game
func _on_play_pressed() -> void:
	_show_profile_menu(false)

func _on_load_pressed() -> void:
	_show_profile_menu(true)

func _begin_intro() -> void:
	intro_active = true
	$Screen/CanvasLayer/Screen/Buttons.hide()
	$Screen/CanvasLayer/Screen/UI.hide()
	if Player.start_island > 1 and not Player.test_start_applied:
		_finish_intro(true)
		return
	first_moon_swallowing = false
	waiting_for_first_moon_narration = false
	_set_post_intro_fog(false)
	_set_island_fires_active(false)
	PlaySound.play()
	$Screen/CanvasLayer/Screen/Fade.show()
	$Screen/CanvasLayer/Screen/Fade/Black.show()
	$Screen/CanvasLayer/Skip.show()
	await get_tree().create_timer(1.0).timeout
	if not intro_active:
		return
	start_cinematic()
	start_narration()
	var transition := _create_intro_tween()
	StorySound.play()
	transition.tween_property($Screen/CanvasLayer/Screen/Fade/Black, "modulate:a", 0.0, 4.0)
	transition.tween_callback(fadeout)

func _on_exit_pressed() -> void:
	if GAME_START:
		_save_game_data()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if GAME_START:
			_save_game_data()
		if get_tree():
			get_tree().quit()
		
func fadeout():
	
	$Screen/CanvasLayer/Screen/Fade.visible = false
	$Screen/CanvasLayer/Screen/Fade/Black.visible = false
func _create_intro_tween() -> Tween:
	var tween := create_tween()
	intro_tweens.append(tween)
	return tween

func _on_skip_pressed() -> void:
	if intro_active:
		_finish_intro(true)

func _finish_intro(skipped: bool = false) -> void:
	if not intro_active or GAME_START:
		return
	if skipped:
		$Screen/CanvasLayer/Screen/Fade.show()
		$Screen/CanvasLayer/Screen/Fade/Black.show()
		$Screen/CanvasLayer/Screen/Fade/Black.modulate.a = 1.0
	intro_active = false
	waiting_for_first_moon_narration = false
	first_moon_swallowing = false
	GAME_START = true
	for tween in intro_tweens:
		if tween.is_valid():
			tween.kill()
	intro_tweens.clear()
	$Characters/BakunawaSplash.cancel_emergence()
	Bakunawa.deactivate_after_intro()
	StorySound.stop()
	$Sounds/Tragedy.stop()
	current_shake_priority = 0.0
	is_shaking = false
	EarthQuakeDone = true
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	MOON_EATENS = maxi(MOON_EATENS, 1)
	_update_moon_ui()
	_set_post_intro_fog(true)
	_set_island_fires_active(true)
	$Screen/CanvasLayer/Skip.hide()
	$Screen/CanvasLayer/Screen/GameUI.show()
	$Characters/Kalaya.get_node("Camera").make_current()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if mobile_mode else Input.MOUSE_MODE_CAPTURED)
	if loading_saved_game or (Player.start_island > 1 and not Player.test_start_applied):
		tutorial_step = required_keys.size()
		$Screen/CanvasLayer/Screen/Tutorial.hide()
		narration_label.modulate.a = 0.0
		$Sounds/Ambient.play()
		$Screen/CanvasLayer/Screen/GameUI/Moons.show()
	else:
		start_tutorial_phase()
		$Screen/CanvasLayer/Screen/Tutorial.show()
	if loading_saved_game:
		# Restore the profile first; an explicit test start is applied afterwards.
		Player.test_start_applied = true
	Player.StartGame()
	if loading_saved_game:
		_restore_loaded_game.call_deferred()
	if skipped:
		var transition := create_tween()
		transition.tween_property($Screen/CanvasLayer/Screen/Fade/Black, "modulate:a", 0.0, 1.0)
		transition.tween_callback(fadeout)
	else:
		fadeout()

func _restore_loaded_game() -> void:
	var data := pending_load_data.duplicate(true)
	if data.is_empty():
		loading_saved_game = false
		return

	completed_quests.clear()
	for saved_quest in data.get("completed_quests", []):
		var quest_id := str(saved_quest)
		if quest_id in ISLAND_MISSION_IDS and quest_id not in completed_quests:
			completed_quests.append(quest_id)
	active_quests.clear()

	var current_island := clampi(int(data.get("current_island", _get_current_island())), 1, ISLAND_MISSION_IDS.size())
	var current_quest := str(data.get("current_quest", _get_current_quest()))
	if current_quest not in ISLAND_MISSION_IDS or current_quest in completed_quests:
		current_quest = _get_current_quest()
		current_island = _get_current_island()

	Player.Level = maxi(int(data.get("player_level", 1)), 1)
	Player.XP = maxi(int(data.get("player_xp", 0)), 0)
	if Player.has_method("restore_inventory"):
		Player.restore_inventory(data.get("inventory", []))
	Player._refresh_stat_hud()
	if current_island > 2:
		Player.Libro = true
	if current_island > 3:
		Player.UnlockMoonDash(false)
	if current_island > 4:
		Player.UnlockSpiritSight(false)
	Player._refresh_ability_book()
	final_ending = str(data.get("final_ending", ""))
	var saved_records: Dictionary = data.get("rescue_records", {})
	for identity in saved_records:
		rescue_records[identity] = saved_records[identity]
	# Earlier saves required every villager to be restored to finish each island.
	if not data.has("rescue_records"):
		for identity in rescue_records:
			for number in range(1, 7):
				if str(identity).begins_with("Island_%d/" % number) and ISLAND_MISSION_IDS[number - 1] in completed_quests:
					rescue_records[identity] = "saved"
		if "waves_of_undead" in completed_quests:
			for index in range(12):
				rescue_records["legacy_island_6/%d" % index] = "saved"

	MOON_EATENS = mini(1 + _count_completed_moon_quests(), 6)
	if final_ending != "":
		MOON_EATENS = 0 if final_ending == "good" else 7
	_update_moon_ui()
	_set_barrier_progression(current_island)
	if not current_quest.is_empty():
		active_quests.append(current_quest)
		update_quest_ui(ISLAND_MISSION_DESCRIPTIONS[current_quest])
	else:
		update_quest_ui("")

	# Resume at the last completed island; Island 1 is the initial checkpoint.
	var spawn_island := _get_checkpoint_island()
	var target := get_node_or_null("Island_%d/Spawn_%d_Target" % [spawn_island, spawn_island]) as Marker3D
	if target:
		Player.velocity = Vector3.ZERO
		Player.global_position = target.global_position + Vector3.UP * 0.15
	elif spawn_island > 1:
		push_warning("Missing Spawn_%d_Target; loaded at the existing player position." % spawn_island)

	loading_saved_game = false
	pending_load_data.clear()
	if _test_start_after_load:
		_test_start_after_load = false
		Player.test_start_applied = false
		Player._apply_test_start_island()
		return
	if "waves_of_undead" in completed_quests:
		if "the_bakunawa" in completed_quests and final_ending != "":
			$BakunawaEncounter.show_recorded_ending.call_deferred(final_ending)
		else:
			begin_final_encounter.call_deferred()

func _count_completed_moon_quests() -> int:
	var count := 0
	for quest_id in MOON_QUESTS:
		if quest_id in completed_quests:
			count += 1
	return count

func start_narration() -> void:
	# Ensure the label starts invisible
	narration_label.modulate.a = 0.0
	process_narration_line(0)
	
var Tragedy = false

func process_narration_line(index: int) -> void:
	if not intro_active:
		return
	# Let the flight finish before claiming that the first moon has been swallowed.
	if index == 4 and MOON_EATENS < 1:
		waiting_for_first_moon_narration = true
		return
	if index >= INTRO_STORY.size():
		_finish_intro()
		return

	if not Tragedy and index == 2:
		$Sounds/Story.volume_db = -10
		var tw = _create_intro_tween()
		tw.tween_property($Sounds/Tragedy, "volume_db", -3,5)
		var tww = _create_intro_tween()
		tww.tween_property($Sounds/Story, "volume_db", -30,3)
		Tragedy = true
		$Sounds/Tragedy.play()
		
		
	# 2. Get data for this line
	var data = INTRO_STORY[index]
	set_narration_text(data["dialog"])
	
	# 3. Create the fade sequence
	var t = _create_intro_tween()
	
	# Fade In
	t.tween_property(narration_label, "modulate:a", 1.0, 1.0)
	
	# Wait for the duration defined in the dictionary
	t.tween_interval(data["duration"])
	
	# Fade Out
	t.tween_property(narration_label, "modulate:a", 0.0, 1.0)
	
	# 4. Once this specific line finishes fading out, call the next index
	t.finished.connect(func(): process_narration_line(index + 1))

func eatmoon() -> void:
	# The intro consumes moon 1; Islands 2–6 consume moons 2–6.
	# Preserve the last moon for the final battle, including when testing past the intro.
	if MOON_EATENS >= 6:
		return
	ShowCenterText("Quest Completed!")
	await get_tree().create_timer(1.5, false).timeout
	MOON_EATENS = maxi(MOON_EATENS, 1) + 1
	var ordinals := ["1st", "2nd", "3rd", "4th", "5th", "6th", "7th"]
	ShowCenterText(localize("Bakunawa ate the %s moon") % ordinals[MOON_EATENS - 1], true)
	_update_moon_ui()

func _update_moon_ui() -> void:
	for index in range(1, 8):
		var eaten: bool = index <= MOON_EATENS
		var icon := get_node_or_null("Screen/CanvasLayer/Screen/GameUI/Moons/Moon_%d" % index) as CanvasItem
		if icon:
			icon.modulate = Color(0.6965, 0.218, 0.0702, 0.315) if eaten else Color.WHITE
		var moon := get_node_or_null("MOONS/Moon_%d" % index) as Node3D
		if moon:
			moon.visible = not eaten

func moon_vanish():
	if not intro_active or first_moon_swallowing or MOON_EATENS >= 1:
		return
	first_moon_swallowing = true
	var moon := $MOONS/Moon_1 as Node3D
	var start_position := moon.global_position
	var start_scale := moon.scale
	# Keep the bite shot active while the visible moon is pulled into the mouth.
	var swallow := _create_intro_tween()
	swallow.tween_method(func(weight: float):
		moon.global_position = start_position.lerp(Bakunawa.get_mouth_position(), weight)
		moon.scale = start_scale.lerp(Vector3.ONE * 0.001, weight),
		0.0, 1.0, 1.1
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	swallow.finished.connect(_on_first_moon_swallowed)

func _on_first_moon_swallowed() -> void:
	if not intro_active:
		return
	first_moon_swallowing = false
	MOON_EATENS = maxi(MOON_EATENS, 1)
	_update_moon_ui()
	Bakunawa.stop_intro_flight()
	camera.make_current()
	Bakunawa.start_post_moon_flight()
	current_shake_priority = maxf(current_shake_priority, 0.25)
	if waiting_for_first_moon_narration:
		waiting_for_first_moon_narration = false
		process_narration_line(4)
	
	await get_tree().create_timer(2.3).timeout
	if not intro_active:
		return

	# 2. Travel to Watch3 while CONSTANTLY looking at Kalaya
	var tw1 = _create_intro_tween()
	
	# Move the position
	tw1.tween_property(camera, "global_position", $CinematicPoints/Watch3.global_position, 4.0)\
		.set_trans(Tween.TRANS_SINE)\
		.set_ease(Tween.EASE_IN_OUT)
	
	# Keep looking at Kalaya every frame during the 4-second travel
	tw1.parallel().tween_method(
		func(_val): camera.look_at($Characters/Kalaya.global_position), 
		0.0, 1.0, 4.0
	)
	
	# Optional: Stop shake when arriving at Kalaya
	tw1.finished.connect(func(): current_shake_priority = 0)

#swim
func _on_water_body_entered(body: Node3D) -> void:
	print(body)
	if body is Area3D and body.name == "Probe":
		body.get_parent().Swim()
		print("swminng")


func _on_water_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		body.get_parent().unSwim()


func _on_water_area_entered(area: Area3D) -> void:
	if area is Area3D and area.name == "Probe":
		area.get_parent().Swim()


func _on_water_area_exited(area: Area3D) -> void:
	if area is Area3D and area.name == "Probe":
		area.get_parent().unSwim()
func ShowCenterText(text, moon_announcement: bool = false):
	if moon_announcement_active and not moon_announcement:
		return
	if center_text_tween and center_text_tween.is_valid():
		center_text_tween.kill()
	moon_announcement_active = moon_announcement
	var label: Label = $Screen/CanvasLayer/Screen/GameUI/CenterText
	label.text = localize(text)
	center_text_tween = create_tween()
	center_text_tween.tween_property(label, "modulate:a", 1.0, 0.3)
	center_text_tween.tween_interval(2.2)
	center_text_tween.tween_callback(func():
		label.modulate.a = 0.0
		moon_announcement_active = false
	)
func HideMission():
	$Screen/CanvasLayer/Screen/GameUI/GameMission.visible = false
func ShowIslandMission(txt):
	$Screen/CanvasLayer/Screen/GameUI/GameMission.visible = true
	$Screen/CanvasLayer/Screen/GameUI/GameMission/Label.text = localize(txt)
	_queue_quest_layout()
