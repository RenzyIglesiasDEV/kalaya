extends CharacterBody3D
class_name  Kalaya
signal moon_dash_announcement_finished
signal spirit_sight_announcement_finished
const INVENTORY_DATA = preload("res://Assets/Scripts/inventory_data.gd")
const PAPER = preload("res://Assets/Scripts/parchment_ui.gd")
const DAMAGE_FEEDBACK = preload("res://Assets/Scripts/damage_feedback.gd")
const HEALING_BURST = preload("res://Scenes/fx/HealingBurst.tscn")
var damage_feedback: CanvasLayer
var inventory = INVENTORY_DATA.new()
@onready var inventory_ui = $InventoryLayer/Inventory
const SPEED = 2.5
const BREAKABLE_ATTACK_RANGE := 1.2
const ATTACK_SPEED = 0.8  # Slow movement while attacking
const JUMP_VELOCITY = 3.5
const ROTATION_SPEED = 10.0
var is_swimming = false # Track swimming state
@export_group("Water Climb")
@export var water_climb_speed: float = 2.2
@export var water_climb_probe_distance: float = 0.8
@export var water_climb_probe_height: float = 0.65
@export var water_climb_push_threshold: float = 0.15
var is_water_climbing: bool = false
# Camera settings
const CAMERA_OFFSET = Vector3(0, 3, 2)
const CAMERA_LOOK_OFFSET = Vector3(0, 1, 0)
var GAME_STARTED = false
var ending_active := false
var encounter_camera_offset := Vector3.ZERO
var encounter_input_locked := false
var encounter_dash_active := false
var encounter_shake_time := 0.0
var _encounter_shake_duration := 1.0
var _encounter_shake_strength := 0.0
@onready var camera = $Camera
@onready var AnimPlayer = $Node3D/AnimationPlayer
@onready var AnimTree = $Node3D/AnimationTree
@onready var AttackArea: Area3D = $Node3D/Area3D
var swosh_audio: AudioStreamPlayer
@onready var dmgsound: AudioStreamPlayer = $VFx/dmg


var Libro = false
@export_group("Ability Toggles")
@export var passive_mana_regen_unlocked: bool = false



var Enemies = []
var skillopened = false

var MaxHP = 100

# Mobile Controls Variables
var mobile_mode = false
@onready var mobile_ui: CanvasLayer = $MobileControls
@onready var joystick_base: Panel = $MobileControls/Joystick
@onready var joystick_knob: Panel = $MobileControls/Joystick/Knob
@onready var attack_button: Button = $MobileControls/AttackButton
@onready var jump_button: Button = $MobileControls/JumpButton
@onready var dash_button: Button = $AbilityUI/MoonDashButton

var joystick_active = false
var joystick_touch_id = -1
var joystick_center = Vector2.ZERO
var max_joystick_dist = 50.0
var joystick_vector = Vector2.ZERO

var HP = 100
var is_dead: bool = false
var XP = 0
var Level = 1
var Mana: float = 100.0
const MAX_MANA: float = 100.0
const MANA_RECOVERY_RATE: float = 4.0
const MOON_DASH_MANA_COST: float = 15.0
const SPIRIT_SIGHT_MANA_COST: float = 25.0

# Combo Variables
var combo_step = 0
var combo_timer = 0.0
var is_attacking = false
var can_attack = true
var queued_next = false
var combo_waiting = false
const COMBO_WINDOW = 1.0
const ATTACK_COOLDOWN = 0.5

var is_jumping = false

# Moon Dash Variables
@export var moon_dash_unlocked: bool = false
var is_dashing = false
var dash_timer = 0.0
const DASH_DURATION = 0.13       # short burst duration
const DASH_SPEED = 9.0          # burst speed
const DASH_COOLDOWN_TIME = 1.5
var dash_cooldown = 0.0
var dash_direction = Vector3.ZERO
var dash_cooldown_bar: ProgressBar = null   # 2D cooldown fill bar
var dash_cooldown_canvas: CanvasLayer = null

@export_group("Dash Afterimage")
@export var dash_afterimage_enabled: bool = true
@export_range(4, 7) var dash_afterimage_count: int = 6
@export_range(0.1, 2.0) var dash_afterimage_lifetime: float = 0.4125
@export var dash_afterimage_color: Color = Color(0.32, 0.82, 1.0, 0.38)
@export_range(0.0, 16.0) var dash_afterimage_glow: float = 3.5

# Spirit Sight Variabless
@export var spirit_sight_unlocked: bool = false
var spirit_sight_active: bool = false
var spirit_sight_active_timer: float = 0.0
var spirit_sight_cooldown: float = 0.0
const SPIRIT_SIGHT_DURATION: float = 13.0
const SPIRIT_SIGHT_COOLDOWN_TIME: float = 15.0
const SPIRIT_SIGHT_OUTRO_LEAD_TIME: float = 2.0
const SPIRIT_SIGHT_HEAL_AMOUNT: int = 3
const SPIRIT_SIGHT_HEAL_INTERVAL: float = 0.5
const SPIRIT_SIGHT_SPEED_MULTIPLIER: float = 1.3
const SPIRIT_SIGHT_RENDER_LAYER: int = 1 << 19
@export_group("Spirit Sight Visual")
@export_range(0.0, 1.0) var spirit_grayscale_strength: float = 1.0
@export var spirit_gray_tint: Color = Color(0.78, 0.84, 0.88, 1.0)
@export var spirit_transition_white: Color = Color(1.0, 1.0, 1.0, 0.72)
@export var spirit_transition_gray: Color = Color(0.55, 0.58, 0.62, 0.58)
@export_range(0.05, 2.0) var spirit_transition_duration: float = 0.15
@onready var spirit_sight_button: Button = $AbilityUI/SpiritSightButton
var spirit_sight_status_label: Label = null
var spirit_sight_canvas: CanvasLayer = null
var spirit_grayscale_layer: CanvasLayer = null
var spirit_grayscale_rect: ColorRect = null
var spirit_player_layer: CanvasLayer = null
var spirit_player_viewport: SubViewport = null
var spirit_player_camera: Camera3D = null
var spirit_player_texture: TextureRect = null
var spirit_transition_layer: CanvasLayer = null
var spirit_transition_rect: ColorRect = null
var spirit_transition_tween: Tween = null
var spirit_sight_audio: AudioStreamPlayer = null
var spirit_sight_stinger_audio: AudioStreamPlayer = null
var spirit_sight_outro_played: bool = false
var spirit_sight_heal_timer: float = 0.0

@export_group("Beta Test")
## Start at this island with all earlier missions complete. 1 uses normal progression.
@export_range(1, 6, 1) var start_island: int = 1
var test_start_applied: bool = false

# Camera zoom-out during dash
var camera_zoom_offset: Vector3 = Vector3.ZERO
const DASH_ZOOM_OUT = Vector3(0, 0.48, 1.0)  # extra offset while dashing (60% reduced)
const DASH_ZOOM_IN_SPEED  = 7.2              # how fast it zooms OUT (60% reduced)
const DASH_ZOOM_OUT_SPEED = 3.6             # how fast it snaps back (60% reduced)
const HIT_SHAKE_DURATION := 0.12
const HIT_SHAKE_STRENGTH := 0.13
var hit_shake_time := 0.0

var weapon_node: Node3D = null
var weapon_back_node: Node3D = null

func _ready() -> void:
	var start_with_moon_dash := moon_dash_unlocked
	var start_with_spirit_sight := spirit_sight_unlocked
	moon_dash_unlocked = false
	spirit_sight_unlocked = false
	# Ability buttons live in Kalaya.tscn and stay hidden until earned.
	dash_button.hide()
	spirit_sight_button.hide()
	dash_button.pressed.connect(_on_mobile_dash_pressed)
	spirit_sight_button.pressed.connect(_on_mobile_spirit_sight_pressed)
	camera.top_level = true
	AnimTree.active = true
	_refresh_stat_hud()
	_set_mana_ui_visible(false)
	if has_node("VFx/Attack_1"):
		$VFx/Attack_1.visible = false
	swosh_audio = AudioStreamPlayer.new()
	swosh_audio.stream = preload("res://Assets/Audio/swosh.mp3")
	add_child(swosh_audio)
	spirit_sight_audio = AudioStreamPlayer.new()
	spirit_sight_audio.stream = preload("res://Assets/Audio/Spirit.mp3")
	add_child(spirit_sight_audio)
	spirit_sight_stinger_audio = AudioStreamPlayer.new()
	add_child(spirit_sight_stinger_audio)
	set_weapon_mode(false)
	_setup_parchment_ui()
	damage_feedback = DAMAGE_FEEDBACK.new()
	add_child(damage_feedback)
	damage_feedback.setup(self)
	inventory_ui.setup(self)
	inventory.changed.connect(_on_inventory_changed)
	$CanvasLayer/Control/Stats/InventoryButton.pressed.connect(toggle_inventory)
	$CanvasLayer/Control/Stats/InventoryButton.visible = mobile_mode
	_initialize_exported_abilities.call_deferred(start_with_moon_dash, start_with_spirit_sight)

func _initialize_exported_abilities(enable_moon_dash: bool, enable_spirit_sight: bool) -> void:
	if enable_moon_dash:
		UnlockMoonDash(false)
	if enable_spirit_sight:
		UnlockSpiritSight(false)
	_refresh_ability_book()

func _localize(source: Variant) -> String:
	var island := get_tree().current_scene
	if island and island.has_method("localize"):
		return island.localize(source)
	return str(source)

func set_weapon_mode(attacking: bool) -> void:
	if not weapon_node or not is_instance_valid(weapon_node):
		weapon_node = find_child("Weapon", true, false)
	if not weapon_back_node or not is_instance_valid(weapon_back_node):
		weapon_back_node = find_child("WeaponBack", true, false)

	if weapon_node:
		weapon_node.visible = attacking
	if weapon_back_node:
		weapon_back_node.visible = not attacking

func _play_swosh():
	if swosh_audio:
		swosh_audio.play()

func StartGame():
	GAME_STARTED = true
	$CanvasLayer/Control/Stats/InventoryButton.visible = mobile_mode
	camera.current = true
	showUI()
	if mobile_mode and not mobile_ui.visible:
		setup_mobile_ui()
	if start_island > 1 and not test_start_applied:
		_apply_test_start_island.call_deferred()

func _apply_test_start_island() -> void:
	if test_start_applied or start_island <= 1:
		return
	var island := get_tree().current_scene
	if not island or island.loading_saved_game:
		return
	var target_island := clampi(start_island, 1, 6)
	var target_root := island.get_node_or_null("Island_%d" % target_island)
	if target_root == null:
		push_warning("Missing Island_%d for the test start." % target_island)
		return
	# Respect a designer's custom marker, then use the same authored spawn
	# marker as checkpoints. Area3D itself can be far below its collision shape.
	var destination := target_root.get_node_or_null("spawn") as Marker3D
	if destination == null:
		destination = target_root.get_node_or_null("Spawn_%d_Target" % target_island) as Marker3D
	if destination == null:
		push_warning("Island_%d needs a spawn marker for the test start." % target_island)
		return
	test_start_applied = true

	# Apply one coherent campaign state, including when an older or finished
	# profile was loaded. Do not replay quest rewards or moon cinematics.
	island.completed_quests = island.ISLAND_MISSION_IDS.slice(0, target_island - 1)
	island.active_quests.clear()
	island.final_ending = ""
	ending_active = false
	for identity in island.rescue_records:
		var restored := false
		for number in range(1, target_island):
			if str(identity).begins_with("Island_%d/" % number):
				restored = true
				break
		island.rescue_records[identity] = "saved" if restored else "pending"

	# Restore the abilities earned in the islands that were skipped.
	Libro = target_island > 2
	moon_dash_unlocked = false
	spirit_sight_unlocked = false
	dash_button.hide()
	spirit_sight_button.hide()
	if target_island > 3:
		UnlockMoonDash(false)
	if target_island > 4:
		UnlockSpiritSight(false)
	_refresh_ability_book()
	island.MOON_EATENS = mini(1 + island._count_completed_moon_quests(), 6)
	island._update_moon_ui()
	island.prepare_barrier_for_test_start(target_island)
	island.tutorial_step = island.required_keys.size()
	island.get_node("Screen/CanvasLayer/Screen/Tutorial").hide()
	island.narration_label.modulate.a = 0.0
	var quest_id: String = island.ISLAND_MISSION_IDS[target_island - 1]
	island.add_quest(quest_id, island.ISLAND_MISSION_DESCRIPTIONS[quest_id])

	velocity = Vector3.ZERO
	unSwim()
	global_position = destination.global_position + Vector3.UP * 0.15
	camera.global_position = global_position + CAMERA_OFFSET
	camera.look_at(global_position + CAMERA_LOOK_OFFSET)
	island._save_game_data()
	# Teleporting inside an Area3D does not always emit body_entered.
	if target_island == 6:
		target_root.call_deferred("_on_area_3d_body_entered", self)
func showUI():
	$CanvasLayer/Control.visible = true
func _physics_process(delta: float) -> void:
	# Combo window timer
	if not GAME_STARTED:
		return
	if encounter_input_locked:
		velocity.x = 0.0
		velocity.z = 0.0
		if not encounter_dash_active:
			if not is_on_floor():
				velocity += get_gravity() * delta
			move_and_slide()
			_update_animations(Vector3.ZERO)
		camera.global_position = global_position + CAMERA_OFFSET + encounter_camera_offset + _consume_hit_shake(delta)
		camera.look_at(global_position + CAMERA_LOOK_OFFSET)
		return
	if inventory_ui.visible:
		velocity.x = 0
		velocity.z = 0
		_update_animations(Vector3.ZERO)
		if not is_on_floor():
			velocity += get_gravity() * delta
		move_and_slide()
		return
	if combo_waiting:
		combo_timer -= delta
		if combo_timer <= 0:
			_reset_combo()
			combo_waiting = false
	if not is_attacking:
		# Restore mana while its passive regeneration is unlocked.
		if passive_mana_regen_unlocked:
			Mana = move_toward(Mana, MAX_MANA, MANA_RECOVERY_RATE * delta)
			_refresh_stat_hud()
	# Gravity
	if is_swimming and not is_jumping:
			# Option A: Zero gravity (Perfect hover)
		velocity.y = 0
			
			# Option B: Slow sink/float (If you want them to bob slightly)
			# velocity.y = lerp(velocity.y, 0.0, delta * 5.0) 
	else:
			# Standard Land Gravity
		if not is_on_floor():
			velocity += get_gravity() * delta

	# Jump logic
	if Input.is_action_just_pressed("tab"):
		if not skillopened:
			skillopened = true
			_on_button_pressed()
		else:
			skillopened = false
			_on_close_pressed()
		
	# Kalaya can jump from land or kick upward while swimming in open water.
	if Input.is_action_just_pressed("jump") and (is_on_floor() or is_swimming) and not is_attacking:
		velocity.y = JUMP_VELOCITY
		is_jumping = true

	# Moon Dash Input — Left Shift on PC
	if moon_dash_unlocked and not is_dashing and not is_swimming and dash_cooldown <= 0.0:
		if Input.is_action_just_pressed("dash"):
			_start_dash()

	# Dash cooldown tick
	if dash_cooldown > 0.0:
		dash_cooldown -= delta
		dash_cooldown = max(dash_cooldown, 0.0)
	
	# Update cooldown progress bar
	if dash_button:
		dash_button.update_state(dash_timer if is_dashing else dash_cooldown, DASH_DURATION if is_dashing else DASH_COOLDOWN_TIME, is_dashing, is_swimming)

	_update_spirit_sight(delta)
	if spirit_sight_unlocked and Input.is_action_just_pressed("spirit_sight"):
		_start_spirit_sight()

	# Dash physics
	if is_dashing:
		dash_timer -= delta
		velocity.x = dash_direction.x * DASH_SPEED
		velocity.z = dash_direction.z * DASH_SPEED
		if dash_timer <= 0.0:
			is_dashing = false
			dash_cooldown = DASH_COOLDOWN_TIME
		# Zoom camera OUT during dash
		camera_zoom_offset = camera_zoom_offset.lerp(DASH_ZOOM_OUT, DASH_ZOOM_IN_SPEED * delta)
		move_and_slide()
		camera.global_position = global_position + CAMERA_OFFSET + camera_zoom_offset + encounter_camera_offset + _consume_hit_shake(delta)
		camera.look_at(global_position + CAMERA_LOOK_OFFSET)
		return
	
	# Not dashing — ease camera back to normal
	camera_zoom_offset = camera_zoom_offset.lerp(Vector3.ZERO, DASH_ZOOM_OUT_SPEED * delta)

	# Attack Input — only on ground
	if Input.is_action_just_pressed("attack") and is_on_floor() and not is_jumping:
		# START FIRST ATTACK
		if not is_attacking and combo_step == 0 and can_attack:
			_play_attack(1)

		# BUFFER NEXT COMBO HIT
		elif is_attacking and combo_step < 3:
			queued_next = true

		# CONTINUE COMBO WINDOW
		elif combo_waiting and combo_step < 3:
			combo_waiting = false
			_play_attack(combo_step + 1)

	# Movement — always allowed, just slower when attacking
	var current_speed = SWIM_SPEED if is_swimming else (ATTACK_SPEED if is_attacking else SPEED)
	if spirit_sight_active:
		current_speed *= SPIRIT_SIGHT_SPEED_MULTIPLIER
	# Apply the animation bonus only during the active attack combo.
	AnimPlayer.speed_scale = SPIRIT_SIGHT_SPEED_MULTIPLIER if spirit_sight_active and is_attacking else 1.0

	var input_dir := Vector2.ZERO
	input_dir.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	input_dir.y = Input.get_action_strength("move_backward") - Input.get_action_strength("move_forward")
	input_dir = input_dir.normalized()
	var direction := Vector3(input_dir.x, 0, input_dir.y).normalized()

	# Climb island walls only while swimming and actively pushing into them.
	# A forward ray detects the shore immediately instead of depending on the
	# previous frame's is_on_wall() result.
	is_water_climbing = false
	if is_swimming and not is_on_floor() and direction != Vector3.ZERO:
		if _is_swimming_into_wall(direction):
			is_water_climbing = true
			velocity.y = water_climb_speed

	# Never keep elevating after Kalaya has reached walkable ground.
	if is_on_floor():
		is_water_climbing = false

	if direction:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
		var target_rotation = atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, target_rotation, ROTATION_SPEED * delta)
	else:
		velocity.x = move_toward(velocity.x, 0, current_speed)
		velocity.z = move_toward(velocity.z, 0, current_speed)

	if not is_attacking:
		_update_animations(direction)

	move_and_slide()

	# Check for landing after physics has updated the floor state. Doing this
	# before move_and_slide() cleared is_jumping on the same frame as takeoff.
	if is_jumping and velocity.y <= 0.0:
		if is_on_floor() or is_swimming:
			is_jumping = false
			if is_swimming:
				velocity.y = 0.0

	# Camera — apply zoom offset
	camera.global_position = global_position + CAMERA_OFFSET + camera_zoom_offset + encounter_camera_offset + _consume_hit_shake(delta)
	camera.look_at(global_position + CAMERA_LOOK_OFFSET)

func _play_hit_camera_shake() -> void:
	hit_shake_time = HIT_SHAKE_DURATION

func trigger_encounter_shake(duration: float, strength: float) -> void:
	_encounter_shake_duration = maxf(duration, encounter_shake_time)
	encounter_shake_time = _encounter_shake_duration
	_encounter_shake_strength = maxf(strength, _encounter_shake_strength)

func clear_encounter_shake() -> void:
	encounter_shake_time = 0.0
	_encounter_shake_strength = 0.0

func _consume_hit_shake(delta: float) -> Vector3:
	var shake := Vector3.ZERO
	var phase := Time.get_ticks_msec() * 0.055
	if hit_shake_time > 0.0:
		hit_shake_time = maxf(hit_shake_time - delta, 0.0)
		var fade := hit_shake_time / HIT_SHAKE_DURATION
		shake += Vector3(sin(phase), cos(phase * 1.7) * 0.65, 0.0) * HIT_SHAKE_STRENGTH * fade
	if encounter_shake_time > 0.0:
		encounter_shake_time = maxf(0.0, encounter_shake_time - delta)
		var weight := encounter_shake_time / _encounter_shake_duration
		shake += Vector3(sin(phase * 0.48), cos(phase * 0.73) * 0.75, sin(phase * 0.39) * 0.35) * _encounter_shake_strength * weight * weight
		if encounter_shake_time <= 0.0:
			_encounter_shake_strength = 0.0
	return shake

func _is_swimming_into_wall(direction: Vector3) -> bool:
	var probe_start := global_position + Vector3.UP * water_climb_probe_height
	var probe_end := probe_start + direction * water_climb_probe_distance
	var query := PhysicsRayQueryParameters3D.new()
	query.from = probe_start
	query.to = probe_end
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	query.collide_with_areas = false

	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false

	var wall_normal: Vector3 = hit["normal"]
	# Do not treat floors or gentle slopes as climbable walls.
	if wall_normal.y > 0.65:
		return false

	return direction.dot(-wall_normal) > water_climb_push_threshold

## --- Combo Logic ---

func _refresh_stat_hud() -> void:
	var stats := $CanvasLayer/Control/Stats
	stats.get_node("HPBar").value = HP
	stats.get_node("HPValue").text = "%d / %d" % [HP, MaxHP]
	stats.get_node("ManaBar").value = Mana
	stats.get_node("ManaValue").text = "%d / %d" % [roundi(Mana), roundi(MAX_MANA)]

func _set_mana_ui_visible(is_visible: bool) -> void:
	var stats := $CanvasLayer/Control/Stats
	stats.get_node("ManaPanel").visible = is_visible
	stats.get_node("ManaValue").visible = is_visible
	stats.get_node("ManaBar").visible = is_visible

func TakeDamage(amount: float, _source: Node3D = null) -> void:
	if is_dead or ending_active:
		return
	var damage := maxi(roundi(amount), 0)
	if damage == 0:
		return
	HP = maxi(HP - damage, 0)
	_refresh_stat_hud()
	if is_instance_valid(damage_feedback):
		damage_feedback.flash(damage)
	_play_hit_camera_shake()
	if HP <= 0:
		_die_from_damage()

func _die_from_damage() -> void:
	if is_dead:
		return
	is_dead = true
	GAME_STARTED = false
	_attack_watchdog_id += 1
	_reset_combo()
	inventory_ui.close()
	velocity = Vector3.ZERO
	if mobile_ui:
		mobile_ui.hide()
	if mobile_mode:
		joystick_active = false
		joystick_touch_id = -1
		joystick_vector = Vector2.ZERO
		_simulate_joystick_actions(Vector2.ZERO)
		_set_action("attack", false)
		_set_action("jump", false)
	var island := get_tree().current_scene
	if island and island.has_method("show_game_over"):
		island.call_deferred("show_game_over")

var _attack_watchdog_id = 0

func _play_attack(step: int, boss_finisher: bool = false):
	if is_dead:
		return
	_attack_watchdog_id += 1
	var expected_id = _attack_watchdog_id
	
	# HARD LOCK
	is_attacking = true
	can_attack = false
	set_weapon_mode(true)

	combo_step = step
	queued_next = false
	combo_waiting = false

	
	_refresh_stat_hud()

	# RESET ALL ATTACK STATES
	AnimTree.set("parameters/conditions/isIdle", false)
	AnimTree.set("parameters/conditions/isRun", false)
	AnimTree.set("parameters/conditions/isJump", false)

	AnimTree.set("parameters/conditions/attack_1", false)
	AnimTree.set("parameters/conditions/attack_2", false)
	AnimTree.set("parameters/conditions/attack_3", false)

	# SMALL FRAME DELAY PREVENTS STATE CONFLICTS
	await get_tree().physics_frame
	if is_dead or _attack_watchdog_id != expected_id:
		return

	match step:
		1:
			AnimTree.set("parameters/conditions/attack_1", true)
			# VFX
			var vfx1 = get_node_or_null("VFx/Attack_1")
			if vfx1:
				await get_tree().create_timer(0.4).timeout
				if is_dead or _attack_watchdog_id != expected_id:
					return
				_play_swosh()
				vfx1.visible = true
				vfx1.rotation_degrees.y = 32
				var tw = create_tween()
			
				tw.tween_property(vfx1, "rotation_degrees:y", -123.0, 0.3)
				tw.tween_callback(func(): vfx1.visible = false)
			else:
				_play_swosh()

		2:
			AnimTree.set("parameters/conditions/attack_2", true)
			_play_swosh()
			# VFX
			var vfx2 = get_node_or_null("VFx/Attack_2")
			if vfx2:
				
				vfx2.visible = true
				vfx2.rotation_degrees.x = -18.2
				vfx2.rotation_degrees.y = -27.1
				vfx2.rotation_degrees.z = 148.6
				
				var tw = create_tween()
			
				tw.tween_property(vfx2, "rotation_degrees", Vector3(-18.2,56.6,148.6), 0.14)
				tw.tween_callback(func(): vfx2.visible = false)
		3:
			
			AnimTree.set("parameters/conditions/attack_3", true)
			_play_swosh()
			# VFX
			var vfx3 = get_node_or_null("VFx/Attack_3")
			if vfx3:
				if boss_finisher:
					_enlarge_finisher_slash(vfx3)
				
				vfx3.visible = true
				vfx3.rotation_degrees.x = 0
				vfx3.rotation_degrees.y = -49.0
				vfx3.rotation_degrees.z = 172.4
				
				var tw = create_tween()
			
				tw.tween_property(vfx3, "rotation_degrees", Vector3(0,129.2,172.4), 0.3)
				tw.tween_callback(func(): vfx3.visible = false)
	var dmg = 10
	if step == 2:
		dmg = 15
	elif step == 3:
		dmg = 20

	# DAMAGE
	if not boss_finisher:
		for i in _get_attack_targets():
			i.TakeDamage(dmg)
			dmgsound.play()
			_play_hit_camera_shake()

			if step == 3 and i.has_method("ApplyKnockback"):
				i.ApplyKnockback()

	# Clear stale enemies so the next attack only hits whoever is near at that moment
	Enemies.clear()

	# WATCHDOG FAILSAFE: If the animation fails to trigger the finish method,
	# this will force the combo to end after 1.2 seconds to prevent freezing.
	await get_tree().create_timer(1.2).timeout
	if is_attacking and combo_step == step and _attack_watchdog_id == expected_id:
		print("Watchdog triggered: missing animation track for step ", step)
		_on_attack_finished()

func _enlarge_finisher_slash(vfx: Node3D) -> void:
	var original_scale := vfx.scale
	vfx.scale = original_scale * 2.0
	var originals: Dictionary = {}
	for child in vfx.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var original := mesh.get_active_material(0)
		if original is BaseMaterial3D:
			originals[mesh] = mesh.material_override
			var glow := ShaderMaterial.new()
			glow.shader = preload("res://Assets/Scripts/bakunawa_slash.gdshader")
			glow.set_shader_parameter("mask_texture", original.albedo_texture)
			glow.set_shader_parameter("glow_energy", 7.0)
			mesh.material_override = glow
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 0.85, 1)
	light.light_energy = 3.0
	light.omni_range = 5.0
	vfx.add_child(light)
	var restore := create_tween()
	restore.tween_interval(0.42)
	restore.tween_callback(func():
		vfx.scale = original_scale
		for mesh in originals:
			if is_instance_valid(mesh):
				mesh.material_override = originals[mesh]
		light.queue_free())

func _on_attack_finished():
	if is_dead:
		return
	
	# TURN OFF ATTACK STATES
	AnimTree.set("parameters/conditions/attack_1", false)
	AnimTree.set("parameters/conditions/attack_2", false)
	AnimTree.set("parameters/conditions/attack_3", false)

	# NEXT COMBO ATTACK
	if queued_next and combo_step < 3:

		var next_step = combo_step + 1

		is_attacking = false
		can_attack = true
		queued_next = false

		_play_attack(next_step)
		return

	# FULL COMBO FINISHED
	if combo_step >= 3:

		_reset_combo()

		await get_tree().create_timer(ATTACK_COOLDOWN).timeout

		can_attack = true

		AnimTree.set("parameters/conditions/isIdle", true)
		return

	# ENTER COMBO WAITING STATE
	set_weapon_mode(false)
	is_attacking = false
	combo_waiting = true
	combo_timer = COMBO_WINDOW
	can_attack = true

	AnimTree.set("parameters/conditions/isIdle", true)

func _start_cooldown():
	can_attack = false
	await get_tree().create_timer(ATTACK_COOLDOWN).timeout
	can_attack = true

func _reset_combo():
	combo_step = 0
	combo_timer = 0.0

	queued_next = false
	combo_waiting = false

	is_attacking = false
	set_weapon_mode(false)

func _start_dash():
	if Mana < MOON_DASH_MANA_COST:
		return
	var move_dir = Vector3(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		0,
		Input.get_action_strength("move_backward") - Input.get_action_strength("move_forward")
	).normalized()
	# Use facing direction if no input
	if move_dir == Vector3.ZERO:
		move_dir = -global_transform.basis.z.normalized()
		move_dir.y = 0
		move_dir = move_dir.normalized()
	dash_direction = move_dir
	Mana -= MOON_DASH_MANA_COST
	_refresh_stat_hud()
	is_dashing = true
	dash_timer = DASH_DURATION
	if dash_afterimage_enabled:
		_spawn_dash_afterimages()

func _spawn_dash_afterimages() -> void:
	var copy_count := clampi(dash_afterimage_count, 4, 7)
	var spawn_interval := DASH_DURATION / float(maxi(copy_count - 1, 1))
	for index in range(copy_count):
		if not is_inside_tree():
			return
		_create_dash_afterimage()
		if index < copy_count - 1:
			await get_tree().create_timer(spawn_interval).timeout

func _create_dash_afterimage() -> void:
	var ghost_root := Node3D.new()
	ghost_root.name = "DashAfterimage"
	get_tree().current_scene.add_child(ghost_root)

	var ghost_material := StandardMaterial3D.new()
	ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_material.albedo_color = dash_afterimage_color
	ghost_material.emission_enabled = true
	ghost_material.emission = Color(
		dash_afterimage_color.r,
		dash_afterimage_color.g,
		dash_afterimage_color.b,
		1.0
	)
	ghost_material.emission_energy_multiplier = dash_afterimage_glow

	# Copy only Kalaya's character/weapon meshes, excluding attack VFX and probes.
	for source_node in $Node3D.find_children("*", "MeshInstance3D", true, false):
		var source := source_node as MeshInstance3D
		if not source or not source.is_visible_in_tree() or not source.mesh:
			continue

		var ghost := MeshInstance3D.new()
		# Bake skinned meshes into a standalone ArrayMesh so this afterimage
		# preserves the exact animation pose from the frame it was spawned.
		var skeleton_node := _find_mesh_skeleton(source)
		if skeleton_node and source.skin != null and DisplayServer.get_name() != "headless":
			ghost.mesh = source.bake_mesh_from_current_skeleton_pose()
		else:
			ghost.mesh = source.mesh
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.material_override = ghost_material
		ghost.layers = source.layers
		ghost_root.add_child(ghost)
		ghost.global_transform = source.global_transform

	if ghost_root.get_child_count() == 0:
		ghost_root.queue_free()
		return

	var fade := create_tween()
	fade.set_parallel(true)
	fade.tween_property(
		ghost_material, "albedo_color:a", 0.0, dash_afterimage_lifetime
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fade.tween_property(
		ghost_material, "emission_energy_multiplier", 0.0, dash_afterimage_lifetime
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fade.set_parallel(false)
	fade.tween_callback(func(): ghost_root.queue_free())

func _find_mesh_skeleton(mesh_instance: MeshInstance3D) -> Skeleton3D:
	if not mesh_instance.skeleton.is_empty():
		var assigned := mesh_instance.get_node_or_null(mesh_instance.skeleton)
		if assigned is Skeleton3D:
			return assigned

	var ancestor := mesh_instance.get_parent()
	while ancestor:
		if ancestor is Skeleton3D:
			return ancestor
		ancestor = ancestor.get_parent()
	return null

## --- Unlock Moon Dash ---
func UnlockMoonDash(show_announcement: bool = true):
	moon_dash_unlocked = true
	UnlockManaRegen()
	_set_mana_ui_visible(true)
	dash_button.show()
	_refresh_ability_book()
	# Register the dash input action if not already present
	if not InputMap.has_action("dash"):
		InputMap.add_action("dash")
		var key_ev = InputEventKey.new()
		key_ev.keycode = KEY_SHIFT
		InputMap.action_add_event("dash", key_ev)
	# Add dash button to mobile UI if mobile mode is active
	if mobile_mode and mobile_ui and not dash_button:
		_add_mobile_dash_button()
	# Create the cooldown bar (works for both PC and mobile)
	if not dash_cooldown_bar:
		_create_dash_cooldown_bar()
	# Show the unlock announcement in HUD (screen is clear now)
	if show_announcement:
		_show_moon_dash_announcement()

func _show_moon_dash_announcement():
	var ann_layer = CanvasLayer.new()
	ann_layer.layer = 110
	add_child(ann_layer)
	
	# Title
	var title = Label.new()
	title.text = _localize("Moon Dash Unlocked!")
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(0.9, 0.85, 1.0))
	title.add_theme_color_override("font_shadow_color", Color(0.5, 0.2, 1.0, 1.0))
	title.add_theme_constant_override("shadow_outline_size", 10)
	title.modulate.a = 0.0
	title.position.y = -60
	ann_layer.add_child(title)
	
	# Subtitle
	var sub = Label.new()
	sub.text = _localize("Ability to dash forward and escape danger.")
	sub.set_anchors_preset(Control.PRESET_FULL_RECT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 28)
	sub.add_theme_color_override("font_color", Color(0.75, 0.65, 1.0))
	sub.modulate.a = 0.0
	sub.position.y = 40
	ann_layer.add_child(sub)
	
	# PC hint label
	var hint = Label.new()
	if mobile_mode:
		hint.text = _localize("Press DASH button to dash!")
	else:
		hint.text = _localize("Press  LEFT SHIFT  to dash!")
	hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0, 0.9))
	hint.modulate.a = 0.0
	hint.position.y = 85
	ann_layer.add_child(hint)
	
	# Animate — run as async without blocking the caller
	_animate_unlock_announcement.call_deferred(ann_layer, title, sub, hint)

func _animate_unlock_announcement(layer, title, sub, hint):
	# Fade in
	var tw_in = create_tween()
	tw_in.tween_property(title, "modulate:a", 1.0, 0.7)
	tw_in.parallel().tween_property(sub, "modulate:a", 1.0, 1.0)
	tw_in.parallel().tween_property(hint, "modulate:a", 1.0, 1.2)
	await tw_in.finished
	
	# Pulse title 3 times
	for _p in range(3):
		var pulse = create_tween()
		pulse.tween_property(title, "modulate", Color(1.0, 0.6, 1.0, 1.0), 0.35)
		pulse.tween_property(title, "modulate", Color(0.9, 0.85, 1.0, 1.0), 0.35)
		await pulse.finished
	
	await get_tree().create_timer(1.8).timeout
	
	# Fade out
	var tw_out = create_tween()
	tw_out.tween_property(title, "modulate:a", 0.0, 0.7)
	tw_out.parallel().tween_property(sub, "modulate:a", 0.0, 0.7)
	tw_out.parallel().tween_property(hint, "modulate:a", 0.0, 0.7)
	await tw_out.finished
	
	layer.queue_free()
	moon_dash_announcement_finished.emit()

func _create_dash_cooldown_bar():
	dash_cooldown_bar = dash_button.get_node("Meter")


func UnlockSpiritSight(show_announcement: bool = true) -> void:
	if spirit_sight_unlocked:
		return

	spirit_sight_unlocked = true
	spirit_sight_button.show()
	_refresh_ability_book()
	if not InputMap.has_action("spirit_sight"):
		InputMap.add_action("spirit_sight")
	for binding in InputMap.action_get_events("spirit_sight"):
		if binding is InputEventKey and (binding.physical_keycode in [KEY_E, KEY_Q] or binding.keycode in [KEY_E, KEY_Q]):
			InputMap.action_erase_event("spirit_sight", binding)
	var key_event := InputEventKey.new()
	key_event.physical_keycode = KEY_Q
	InputMap.action_add_event("spirit_sight", key_event)

	_create_spirit_sight_status()
	if mobile_mode and mobile_ui and not spirit_sight_button:
		_add_mobile_spirit_sight_button()
	if show_announcement:
		_show_spirit_sight_announcement()

func _start_spirit_sight() -> void:
	if not spirit_sight_unlocked or spirit_sight_active or spirit_sight_cooldown > 0.0:
		return
	if Mana < SPIRIT_SIGHT_MANA_COST:
		return

	Mana -= SPIRIT_SIGHT_MANA_COST
	_refresh_stat_hud()
	spirit_sight_active = true
	spirit_sight_active_timer = SPIRIT_SIGHT_DURATION
	spirit_sight_heal_timer = 0.0
	spirit_sight_outro_played = false
	_set_spirit_sight_visual(true)
	_play_spirit_sight_transition(true)
	if spirit_sight_audio:
		spirit_sight_audio.play()
	if spirit_sight_stinger_audio:
		spirit_sight_stinger_audio.stream = preload("res://Assets/Audio/intro.mp3")
		spirit_sight_stinger_audio.play()
	_update_spirit_sight_ui()

func _stop_spirit_sight() -> void:
	spirit_sight_active = false
	spirit_sight_active_timer = 0.0
	spirit_sight_heal_timer = 0.0
	AnimPlayer.speed_scale = 1.0
	spirit_sight_cooldown = SPIRIT_SIGHT_COOLDOWN_TIME
	_play_spirit_sight_transition(false)
	if spirit_sight_audio:
		spirit_sight_audio.stop()
	if spirit_sight_stinger_audio:
		spirit_sight_stinger_audio.stop()
	_update_spirit_sight_ui()

func _update_spirit_sight(delta: float) -> void:
	if not spirit_sight_unlocked:
		return

	if spirit_sight_active:
		spirit_sight_active_timer = maxf(spirit_sight_active_timer - delta, 0.0)
		spirit_sight_heal_timer += delta
		while spirit_sight_heal_timer >= SPIRIT_SIGHT_HEAL_INTERVAL:
			spirit_sight_heal_timer -= SPIRIT_SIGHT_HEAL_INTERVAL
			if HP < MaxHP:
				HP = mini(HP + SPIRIT_SIGHT_HEAL_AMOUNT, MaxHP)
				_refresh_stat_hud()
		_update_spirit_player_overlay()
		if not spirit_sight_outro_played and spirit_sight_active_timer <= SPIRIT_SIGHT_OUTRO_LEAD_TIME:
			spirit_sight_outro_played = true
			if spirit_sight_stinger_audio:
				spirit_sight_stinger_audio.stream = preload("res://Assets/Audio/outro.mp3")
				spirit_sight_stinger_audio.play()
		if spirit_sight_active_timer <= 0.0:
			_stop_spirit_sight()
	elif spirit_sight_cooldown > 0.0:
		spirit_sight_cooldown = maxf(spirit_sight_cooldown - delta, 0.0)

	_update_spirit_sight_ui()

func _create_spirit_sight_visual() -> void:
	if spirit_grayscale_layer:
		return

	# Draw after the 3D world but below the normal game UI.
	spirit_grayscale_layer = CanvasLayer.new()
	spirit_grayscale_layer.layer = -2
	add_child(spirit_grayscale_layer)
	spirit_grayscale_rect = ColorRect.new()
	spirit_grayscale_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	spirit_grayscale_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grayscale_material := ShaderMaterial.new()
	grayscale_material.shader = load("res://Assets/Shaders/spirit_sight_grayscale.gdshader")
	grayscale_material.set_shader_parameter("grayscale_strength", spirit_grayscale_strength)
	grayscale_material.set_shader_parameter("spirit_tint", spirit_gray_tint)
	spirit_grayscale_rect.material = grayscale_material
	spirit_grayscale_layer.add_child(spirit_grayscale_rect)

	# Give Kalaya's visual nodes an additional private render layer. The main
	# camera still sees them normally, while this viewport sees only Kalaya.
	for visual in find_children("*", "VisualInstance3D", true, false):
		visual.layers |= SPIRIT_SIGHT_RENDER_LAYER

	spirit_player_viewport = SubViewport.new()
	spirit_player_viewport.transparent_bg = true
	spirit_player_viewport.world_3d = get_viewport().world_3d
	spirit_player_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(spirit_player_viewport)

	spirit_player_camera = Camera3D.new()
	spirit_player_camera.cull_mask = SPIRIT_SIGHT_RENDER_LAYER
	spirit_player_viewport.add_child(spirit_player_camera)
	spirit_player_camera.current = true

	spirit_player_layer = CanvasLayer.new()
	spirit_player_layer.layer = -1
	add_child(spirit_player_layer)
	spirit_player_texture = TextureRect.new()
	spirit_player_texture.set_anchors_preset(Control.PRESET_FULL_RECT)
	spirit_player_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spirit_player_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spirit_player_texture.texture = spirit_player_viewport.get_texture()
	spirit_player_layer.add_child(spirit_player_texture)

	# This layer is intentionally above the HUD for a true fullscreen wash.
	spirit_transition_layer = CanvasLayer.new()
	spirit_transition_layer.layer = 120
	add_child(spirit_transition_layer)
	spirit_transition_rect = ColorRect.new()
	spirit_transition_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	spirit_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spirit_transition_rect.color = Color.TRANSPARENT
	spirit_transition_layer.add_child(spirit_transition_rect)

	_set_spirit_sight_visual(false)

func _set_spirit_sight_visual(enabled: bool) -> void:
	if not spirit_grayscale_layer:
		_create_spirit_sight_visual()
	spirit_grayscale_layer.visible = enabled
	spirit_player_layer.visible = enabled
	spirit_player_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	_set_spirit_sight_reveals(enabled)
	if enabled:
		_update_spirit_player_overlay()

func _set_spirit_sight_reveals(enabled: bool) -> void:
	var reveal_roots := get_tree().get_nodes_in_group("spirit_sight_reveal")
	# Fallback to the Island 5 path if the runtime group was not registered.
	if reveal_roots.is_empty():
		var island_5 := get_tree().current_scene.get_node_or_null("Island_5")
		if island_5:
			var elders := island_5.get_node_or_null("Elders")
			if elders:
				reveal_roots.append(elders)

	for reveal_root in reveal_roots:
		if not reveal_root is Node3D:
			continue
		if enabled:
			var reveal_owner := reveal_root.get_parent()
			if reveal_owner and reveal_owner.has_method("randomize_elder_spawns"):
				reveal_owner.call("randomize_elder_spawns")
		var chain_owner := reveal_root.get_parent()
		if chain_owner and chain_owner.has_method("set_spirit_chains_active"):
			chain_owner.call("set_spirit_chains_active", enabled)
		if reveal_root.has_method("set_spirit_sight_active"):
			reveal_root.call("set_spirit_sight_active", enabled)
		for reveal_node in reveal_root.find_children("*", "", true, false):
			if reveal_node.has_method("set_spirit_sight_active"):
				reveal_node.call("set_spirit_sight_active", enabled)

		# Add every Elder visual to the private full-color viewport used by
		# Kalaya, then reveal/hide the whole Elders container.
		if enabled:
			for visual in reveal_root.find_children("*", "VisualInstance3D", true, false):
				visual.layers |= SPIRIT_SIGHT_RENDER_LAYER
		reveal_root.visible = enabled

func _play_spirit_sight_transition(entering: bool) -> void:
	if not spirit_transition_rect:
		_create_spirit_sight_visual()
	if spirit_transition_tween and spirit_transition_tween.is_running():
		spirit_transition_tween.kill()

	spirit_transition_rect.color = Color.TRANSPARENT
	spirit_transition_tween = create_tween()
	spirit_transition_tween.set_trans(Tween.TRANS_SINE)
	spirit_transition_tween.set_ease(Tween.EASE_IN_OUT)

	if entering:
		# Soft white flash, cool gray bridge, then reveal Spirit Sight.
		spirit_transition_tween.tween_property(
			spirit_transition_rect, "color", spirit_transition_white,
			spirit_transition_duration
		)
		spirit_transition_tween.tween_property(
			spirit_transition_rect, "color", spirit_transition_gray,
			spirit_transition_duration
		)
		spirit_transition_tween.tween_property(
			spirit_transition_rect, "color", Color.TRANSPARENT,
			spirit_transition_duration * 1.35
		)
	else:
		# Cover the grayscale world, restore its colors underneath, then clear.
		spirit_transition_tween.tween_property(
			spirit_transition_rect, "color", spirit_transition_gray,
			spirit_transition_duration
		)
		spirit_transition_tween.tween_callback(
			func(): _set_spirit_sight_visual(false)
		)
		spirit_transition_tween.tween_property(
			spirit_transition_rect, "color", Color.TRANSPARENT,
			spirit_transition_duration * 1.5
		)

func _update_spirit_player_overlay() -> void:
	if not spirit_player_viewport or not spirit_player_camera:
		return

	var viewport_size := Vector2i(get_viewport().get_visible_rect().size)
	if spirit_player_viewport.size != viewport_size:
		spirit_player_viewport.size = viewport_size

	spirit_player_camera.global_transform = camera.global_transform
	spirit_player_camera.fov = camera.fov
	spirit_player_camera.near = camera.near
	spirit_player_camera.far = camera.far

func _create_spirit_sight_status() -> void:
	_update_spirit_sight_ui()


func _update_spirit_sight_ui() -> void:
	if spirit_sight_button:
		spirit_sight_button.update_state(spirit_sight_active_timer if spirit_sight_active else spirit_sight_cooldown, SPIRIT_SIGHT_DURATION if spirit_sight_active else SPIRIT_SIGHT_COOLDOWN_TIME, spirit_sight_active)


func _show_spirit_sight_announcement() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 111
	add_child(layer)
	var label := Label.new()
	label.text = _localize("Spirit Sight Unlocked!\nPress Q to activate") if not mobile_mode else _localize("Spirit Sight Unlocked!\nPress SIGHT to activate")
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 44)
	label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.85))
	label.modulate.a = 0.0
	layer.add_child(label)

	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.5)
	tween.tween_interval(2.5)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
	await tween.finished
	layer.queue_free()
	spirit_sight_announcement_finished.emit()

## --- Animation Controller ---

# Add these at the top with your other variables
const SWIM_SPEED = 1.2


func _update_animations(direction):
	if is_attacking:
		return

	# --- WATER ANIMATION LOGIC ---
	if is_swimming:
		# If there is movement input while in water
		if direction.length() > 0:
			AnimTree.set("parameters/conditions/isSwimming", true)  # Active swimming
			AnimTree.set("parameters/conditions/isSwim", false)     # Not idle
		else:
			AnimTree.set("parameters/conditions/isSwimming", false) # Not moving
			AnimTree.set("parameters/conditions/isSwim", true)      # Floating idle
		
		# Ensure land animations are off
		AnimTree.set("parameters/conditions/isJump", false)
		AnimTree.set("parameters/conditions/isRun", false)
		AnimTree.set("parameters/conditions/isIdle", false)
		return
	
	# --- LAND ANIMATION LOGIC ---
	# Ensure water animations are off when on land
	AnimTree.set("parameters/conditions/isSwim", false)
	AnimTree.set("parameters/conditions/isSwimming", false)

	if is_jumping or not is_on_floor():
		AnimTree.set("parameters/conditions/isJump", true)
		AnimTree.set("parameters/conditions/isRun", false)
		AnimTree.set("parameters/conditions/isIdle", false)
	elif direction:
		AnimTree.set("parameters/conditions/isJump", false)
		AnimTree.set("parameters/conditions/isRun", true)
		AnimTree.set("parameters/conditions/isIdle", false)
	else:
		AnimTree.set("parameters/conditions/isJump", false)
		AnimTree.set("parameters/conditions/isRun", false)
		AnimTree.set("parameters/conditions/isIdle", true)

func Swim():
	is_swimming = true
	is_water_climbing = false
	is_attacking = false 
	_reset_combo()
	print("i am asawe")
	# Initial state when touching water
	AnimTree.set("parameters/conditions/isSwim", true)
	AnimTree.set("parameters/conditions/isSwimming", false)
	
func unSwim():
	is_swimming = false
	is_water_climbing = false
	AnimTree.set("parameters/conditions/isSwim", false)
	AnimTree.set("parameters/conditions/isSwimming", false)


func _get_attack_targets() -> Array:
	var targets = []

	var forward_dir = global_transform.basis.z.normalized()

	# Vases require a close hit; enemies retain their existing attack range.
	var in_range = func(node: Node3D) -> bool:
		if not is_instance_valid(node):
			return false
		var dist = global_position.distance_to(node.global_position)
		var dir  = global_position.direction_to(node.global_position)
		var reach := BREAKABLE_ATTACK_RANGE if node.is_in_group("breakables") else 3.5
		return dist <= reach and forward_dir.dot(dir) > 0.0

	# Method 1 — enemy group scan
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy.has_method("TakeDamage") and in_range.call(enemy) and not targets.has(enemy):
			targets.append(enemy)
	for breakable in get_tree().get_nodes_in_group("breakables"):
		if breakable.has_method("TakeDamage") and in_range.call(breakable) and not targets.has(breakable):
			targets.append(breakable)

	# Method 2 — Enemies array (bodies that entered Kalaya's Area3D)
	for enemy in Enemies:
		if enemy.has_method("TakeDamage") and in_range.call(enemy) and not targets.has(enemy):
			targets.append(enemy)

	# Method 3 — AttackArea overlap (also range + facing checked)
	for body in AttackArea.get_overlapping_bodies():
		if body.has_method("TakeDamage") and in_range.call(body) and not targets.has(body):
			targets.append(body)

	return targets


func _on_area_3d_body_entered(body: Node3D) -> void:
	if body.has_method("TakeDamage"):
		if not Enemies.has(body):
			Enemies.append(body)

func _on_area_3d_body_exited(body: Node3D) -> void:
	if body.has_method("TakeDamage"):
		if Enemies.has(body):
			Enemies.erase(body)


func _on_button_pressed() -> void:
	if encounter_input_locked:
		return
	inventory_ui.close()
	skillopened = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_refresh_ability_book()
	$CanvasLayer/Control/Stats/Button.visible = false
	$"CanvasLayer/Control/Skill Tree".visible = true


func _on_close_pressed() -> void:
	skillopened = false
	$CanvasLayer/Control/Stats/Button.visible = true
	$"CanvasLayer/Control/Skill Tree".visible = false
	if GAME_STARTED and not is_dead:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if mobile_mode else Input.MOUSE_MODE_CAPTURED)

func toggle_inventory() -> void:
	if not GAME_STARTED or is_dead or encounter_input_locked:
		return
	if inventory_ui.visible:
		inventory_ui.close()
	else:
		_on_close_pressed()
		_reset_combo()
		can_attack = true
		joystick_active = false
		joystick_touch_id = -1
		joystick_vector = Vector2.ZERO
		if mobile_mode:
			joystick_knob.position = joystick_base.size / 2.0 - joystick_knob.size / 2.0
			_simulate_joystick_actions(Vector2.ZERO)
		inventory_ui.open()

func add_inventory_item(item_id: String, quantity: int = 1) -> bool:
	return inventory.add_item(item_id, quantity)

func restore_inventory(data: Variant) -> void:
	inventory.restore(data)

func use_inventory_potion(index: int) -> bool:
	if is_dead or ending_active or HP >= MaxHP or index < 0 or index >= INVENTORY_DATA.CAPACITY:
		return false
	var slot: Dictionary = inventory.slots[index]
	if slot.get("item_id", "") != INVENTORY_DATA.HP_POTION:
		return false
	HP = mini(HP + INVENTORY_DATA.HEAL_AMOUNT, MaxHP)
	inventory.remove_one(index)
	_refresh_stat_hud()
	_play_healing_particles()
	return true

func _play_healing_particles() -> void:
	var burst := HEALING_BURST.instantiate() as CPUParticles3D
	add_child(burst)
	burst.burst_at(global_position + Vector3.UP * 0.55)

func use_health_potion() -> bool:
	if not GAME_STARTED or is_dead or ending_active or encounter_input_locked or get_tree().paused:
		return false
	for index in range(INVENTORY_DATA.CAPACITY):
		if inventory.slots[index].get("item_id", "") == INVENTORY_DATA.HP_POTION:
			return use_inventory_potion(index)
	return false

func _on_inventory_changed() -> void:
	var island := get_tree().current_scene
	if GAME_STARTED and island and island.has_method("_save_game_data"):
		island._save_game_data()

func LibroUnlocked():
	if Libro:
		return
	Libro = true
	_refresh_ability_book()

func UnlockManaRegen() -> void:
	passive_mana_regen_unlocked = true
	_refresh_ability_book()

func _setup_parchment_ui() -> void:
	var book := $"CanvasLayer/Control/Skill Tree/bg"
	PAPER.panel(book)
	for name in ["Label", "UnlockItemLabel"]:
		PAPER.label(book.get_node(name))
	PAPER.button(book.get_node("close"), false)
	for name in ["DashCard", "ManaCard", "UltimateCard"]:
		var card: Panel = book.get_node(name)
		card.add_theme_stylebox_override("panel", PAPER.inset())
		PAPER.label(card.get_child(0).get_node("Label2"))
	for name in ["Button", "InventoryButton"]:
		PAPER.button($CanvasLayer/Control/Stats.get_node(name))

func _refresh_ability_book() -> void:
	$CanvasLayer/Control/Stats/InventoryButton.text = _localize("Inventory")
	inventory_ui.refresh()
	spirit_sight_button.tooltip_text = _localize("Spirit Sight [Q]") if not mobile_mode else _localize("Spirit Sight")
	var book := $"CanvasLayer/Control/Skill Tree/bg"
	$CanvasLayer/Control/Stats/Button.text = "✦  " + _localize("Skill Tree")
	book.get_node("Label").text = _localize("Skill Tree")
	book.get_node("Libro/Label2").text = _localize("Libro ng Liwanag")
	var libro_icon: TextureRect = book.get_node("Libro")
	var libro_label: Label = book.get_node("UnlockItemLabel")
	libro_icon.modulate.a = 1.0 if Libro else 0.28
	libro_label.text = _localize("LIBRO NG LIWANAG  •  UNLOCKED") if Libro else _localize("LIBRO NG LIWANAG  •  UNLOCK KEY")

	_set_ability_card(book.get_node("DashCard"), moon_dash_unlocked, Color(0.34, 0.18, 0.47))
	_set_ability_card(book.get_node("ManaCard"), passive_mana_regen_unlocked, Color(0.13, 0.34, 0.17))
	_set_ability_card(book.get_node("UltimateCard"), spirit_sight_unlocked, Color(0.44, 0.24, 0.06))

func _set_ability_card(card: Control, unlocked: bool, accent: Color) -> void:
	var icon: TextureRect = card.get_child(0)
	var state: Label = card.get_node("State")
	icon.modulate.a = 1.0
	icon.self_modulate.a = 1.0 if unlocked else 0.35
	state.text = _localize("READY") if unlocked else _localize("LOCKED")
	state.add_theme_color_override("font_color", accent if unlocked else PAPER.MUTED_INK)
func RotateGong(p):
	if p >= 100:
		showGongRotate(false)
		return
	$CanvasLayer/Control/Announce/Rotate.visible = true
	$CanvasLayer/Control/Announce/Rotate.text = _localize("Press R to rotate Gong (%d%%)") % p
	
func showGongRotate(g):
	$CanvasLayer/Control/Announce/Rotate.visible = g

# Mobile UI Implementation
func setup_mobile_ui():
	mobile_ui.show()
	joystick_center = joystick_base.get_global_rect().get_center()
	max_joystick_dist = joystick_base.size.x / 2.0
	attack_button.button_down.connect(_on_mobile_attack_down)
	attack_button.button_up.connect(_on_mobile_attack_up)
	jump_button.button_down.connect(_on_mobile_jump_down)
	jump_button.button_up.connect(_on_mobile_jump_up)

	# If Moon Dash was already unlocked before mobile UI was set up
	if moon_dash_unlocked:
		_add_mobile_dash_button()
	if spirit_sight_unlocked:
		_add_mobile_spirit_sight_button()

	# Remove left mouse button from attack action to prevent joystick touches from triggering attacks
	if InputMap.has_action("attack"):
		for ev in InputMap.action_get_events("attack"):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
				InputMap.action_erase_event("attack", ev)

	# Remove keyboard events from movement actions if in mobile mode
	var moves = ["move_forward", "move_backward", "move_left", "move_right"]
	for act in moves:
		if InputMap.has_action(act):
			for ev in InputMap.action_get_events(act):
				if ev is InputEventKey:
					InputMap.action_erase_event(act, ev)

func _unhandled_input(event: InputEvent) -> void:
	if not mobile_mode and event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_H or event.keycode == KEY_H):
		if GAME_STARTED and not is_dead and not ending_active:
			use_health_potion()
			get_viewport().set_input_as_handled()
		return
	if GAME_STARTED and not is_dead and event.is_action_pressed("inventory") and not event.is_echo():
		toggle_inventory()
		get_viewport().set_input_as_handled()
		return
	if inventory_ui.visible:
		if event.is_action_pressed("ui_cancel"):
			inventory_ui.close()
			get_viewport().set_input_as_handled()
		return
	if not mobile_mode or not GAME_STARTED:
		return
	
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		var is_pressed = event.pressed
		var pos = event.position
		var index = -1
		if event is InputEventScreenTouch:
			index = event.index
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			index = 99
		else:
			return

		if is_pressed:
			if pos.distance_to(joystick_center) < max_joystick_dist * 2.5:
				joystick_touch_id = index
				joystick_active = true
				_update_joystick(pos)
		else:
			if index == joystick_touch_id:
				joystick_touch_id = -1
				joystick_active = false
				joystick_vector = Vector2.ZERO
				joystick_knob.position = joystick_base.size / 2.0 - joystick_knob.size / 2.0
				_simulate_joystick_actions(Vector2.ZERO)
				
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		var pos = event.position
		var index = -1
		if event is InputEventScreenDrag:
			index = event.index
		elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			index = 99
		else:
			return

		if joystick_active and index == joystick_touch_id:
			_update_joystick(pos)

func _update_joystick(pos: Vector2):
	var dir = pos - joystick_center
	if dir.length() > max_joystick_dist:
		dir = dir.normalized() * max_joystick_dist
	joystick_knob.position = (joystick_base.size / 2.0 - joystick_knob.size / 2.0) + dir
	
	joystick_vector = dir / max_joystick_dist
	_simulate_joystick_actions(joystick_vector)

func _simulate_joystick_actions(vec: Vector2):
	var threshold = 0.3
	_set_action("move_right", vec.x > threshold)
	_set_action("move_left", vec.x < -threshold)
	_set_action("move_backward", vec.y > threshold)
	_set_action("move_forward", vec.y < -threshold)

func _set_action(action: String, pressed: bool):
	if Input.is_action_pressed(action) != pressed:
		var ev = InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)

func _on_mobile_attack_down():
	_set_action("attack", true)

func _on_mobile_attack_up():
	_set_action("attack", false)

func _on_mobile_jump_down():
	_set_action("jump", true)

func _on_mobile_jump_up():
	_set_action("jump", false)

func _add_mobile_dash_button():
	_create_dash_cooldown_bar()


func _on_mobile_dash_down():
	if moon_dash_unlocked and not is_dashing and not is_swimming and dash_cooldown <= 0.0:
		_start_dash()

func _on_mobile_dash_pressed():
	_on_mobile_dash_down()

func _on_mobile_spirit_sight_pressed():
	_start_spirit_sight()

func _on_mobile_dash_up():
	pass

func _add_mobile_spirit_sight_button() -> void:
	_create_spirit_sight_status()
