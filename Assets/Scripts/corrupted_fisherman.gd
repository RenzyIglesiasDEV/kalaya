extends CharacterBody3D
class_name Fisherman
signal restored(fisherman: Node3D)
enum State { WANDER, CHASE, ATTACK }
const GROUND_PATHFINDER = preload("res://Assets/Scripts/ground_pathfinder.gd")
var _pathfinder = GROUND_PATHFINDER.new()

@export var SPEED = 0.8
@export var WANDER_SPEED = 0.6
@export var DETECTION_RANGE = 8.0
@export var ATTACK_RANGE = 1.0
@export var ROTATION_SPEED = 10.0
@export var ATTACK_COOLDOWN = 3.0
@export var KNOCKBACK_FORCE = 1.6
@export var KNOCKBACK_DURATION = 0.25
@export var WANDER_RADIUS = 4.0
@export var WANDER_REACHED_DISTANCE = 0.4
@export var WALK_ANIMATION = "Villager_Walk"
@export var ATTACK_ANIMATION = "Village_Attack"
@export var DEATH_ANIMATION = "Villager_Die"
@export var HURT_ANIMATION = "HURT"
@export var IDLE_ANIMATION = "Idle"

var current_state = State.WANDER
var target_player : CharacterBody3D = null
@export var isReady = true
@onready var anim_tree: AnimationPlayer = $AnimationPlayer

@onready var undead_mesh: MeshInstance3D = $Skeleton3D/undead
@onready var alive_mesh: MeshInstance3D  = $Skeleton3D/alive
@onready var fade_particles: CPUParticles3D = $fade

var HP = 100
var spawn_position := Vector3.ZERO
var wander_target := Vector3.ZERO
var attack_cooldown_timer = 0.0
var knockback_timer = 0.0
var knockback_velocity := Vector3.ZERO
var is_dead = false
var is_hurting = false
var is_freed = false
var freed_target := Vector3.ZERO
var freed_walk_timer := 0.0
@export var FREED_WALK_DURATION = 4.0  # seconds to walk before disappearing
const PLAYER_HIT_DAMAGE := 3.0
const PLAYER_HIT_DELAY := 0.32


func _ready() -> void:
	_pathfinder.setup(self)
	_capture_spawn.call_deferred()
	_register_with_rescue_ledger.call_deferred()
	add_to_group("enemy")
	# Must be on layer 2 — same as CorruptedVillager — so Kalaya's AttackArea detects us
	collision_layer = 2
	collision_mask = 1
	spawn_position = global_position
	_pick_wander_target()
	_play_animation(WALK_ANIMATION)

	# Make sure alive mesh is hidden at start — undead is the default form
	alive_mesh.visible = false
	undead_mesh.visible = true

func _capture_spawn() -> void:
	spawn_position = global_position
	_pathfinder.setup(self)
	_pick_wander_target()

func _register_with_rescue_ledger() -> void:
	if is_freed or is_queued_for_deletion():
		return
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor.has_method("register_rescue_candidate"):
			ancestor.register_rescue_candidate(self)
			return
		ancestor = ancestor.get_parent()


func _physics_process(delta: float) -> void:
	# Freed fisherman just walks away — bypass all other guards
	if is_freed:
		_freed_walk_state(delta)
		return

	# Block movement while hurt, dead, or not ready
	if not isReady or is_dead or is_hurting:
		return

	attack_cooldown_timer = max(attack_cooldown_timer - delta, 0.0)

	if knockback_timer > 0.0:
		knockback_timer -= delta
		velocity.x = knockback_velocity.x
		velocity.z = knockback_velocity.z
		if not is_on_floor():
			velocity += get_gravity() * delta
		move_and_slide()
		return

	if not is_instance_valid(target_player) or global_position.distance_to(target_player.global_position) > DETECTION_RANGE:
		target_player = null
		current_state = State.WANDER

	if not is_on_floor():
		velocity += get_gravity() * delta

	match current_state:
		State.WANDER:
			_wander_state(delta)
		State.CHASE:
			_chase_state(delta)
		State.ATTACK:
			_attack_state(delta)

	move_and_slide()


# --- STATE LOGIC ---

func _wander_state(delta):
	if not target_player:
		_find_player()
	if target_player:
		current_state = State.CHASE
		_chase_state(delta)
		return

	var flat_target = wander_target
	flat_target.y = global_position.y
	var distance = global_position.distance_to(flat_target)
	if distance <= WANDER_REACHED_DISTANCE:
		_pick_wander_target()
		return

	_move_toward(flat_target, WANDER_SPEED, delta)
	_play_animation(WALK_ANIMATION)


func _chase_state(delta):
	if target_player:
		var pos = target_player.global_position
		pos.y = global_position.y

		if global_position.distance_to(target_player.global_position) <= ATTACK_RANGE and _pathfinder.has_line_of_sight(target_player):
			_rotate_toward(pos, delta)
			velocity.x = 0.0
			velocity.z = 0.0
			current_state = State.ATTACK
			return

		_move_toward(pos, SPEED, delta)
		_play_animation(WALK_ANIMATION)
	else:
		current_state = State.WANDER


func _attack_state(_delta):
	velocity.x = 0
	velocity.z = 0
	if not target_player:
		current_state = State.WANDER
		return

	var pos = target_player.global_position
	pos.y = global_position.y
	_rotate_toward(pos, _delta)

	if global_position.distance_to(target_player.global_position) > ATTACK_RANGE * 1.15 or not _pathfinder.has_line_of_sight(target_player):
		current_state = State.CHASE
		return

	if attack_cooldown_timer <= 0.0:
		attack_cooldown_timer = ATTACK_COOLDOWN
		_play_animation(ATTACK_ANIMATION, true)
		_attempt_player_hit.call_deferred()

func _attempt_player_hit() -> void:
	await get_tree().create_timer(PLAYER_HIT_DELAY).timeout
	if is_dead or is_freed or current_state != State.ATTACK or not is_instance_valid(target_player):
		return
	if global_position.distance_to(target_player.global_position) > ATTACK_RANGE * 1.25:
		return
	if not _pathfinder.has_line_of_sight(target_player):
		return
	var to_player := target_player.global_position - global_position
	to_player.y = 0.0
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.normalized().dot(to_player.normalized()) < 0.25:
		return
	if target_player.has_method("TakeDamage"):
		target_player.TakeDamage(PLAYER_HIT_DAMAGE, self)


# --- MOVEMENT HELPERS ---

func _move_toward(pos: Vector3, speed: float, delta: float) -> void:
	var direction: Vector3 = _pathfinder.direction_to(pos, delta)
	if not direction.is_zero_approx():
		_rotate_toward(global_position + direction, delta)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed


func _rotate_toward(pos: Vector3, delta: float) -> void:
	var look_dir = global_position.direction_to(pos)
	if look_dir.length_squared() == 0.0:
		return
	var target_rotation = atan2(look_dir.x, look_dir.z) + PI
	global_rotation.y = lerp_angle(global_rotation.y, target_rotation, clampf(ROTATION_SPEED * delta, 0.0, 1.0))


func _pick_wander_target() -> void:
	var angle = randf() * TAU
	var distance = randf_range(WANDER_RADIUS * 0.35, WANDER_RADIUS)
	wander_target = spawn_position + Vector3(sin(angle) * distance, 0, cos(angle) * distance)


func _find_player() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if not player:
		player = get_tree().root.find_child("Kalaya", true, false)
	if player is CharacterBody3D and global_position.distance_to(player.global_position) <= DETECTION_RANGE:
		target_player = player


func _play_animation(animation_name: String, restart := false) -> void:
	if not anim_tree or not anim_tree.has_animation(animation_name):
		return
	if restart or anim_tree.current_animation != animation_name:
		anim_tree.play(animation_name)


# --- DETECTION (AREA3D SIGNALS) ---

func _on_area_3d_body_entered(body: Node3D) -> void:
	if is_dead or is_freed:
		return
	if body is Kalaya:
		target_player = body
		current_state = State.CHASE


func _on_area_3d_body_exited(body: Node3D) -> void:
	if body == target_player:
		target_player = null
		current_state = State.WANDER


# Called from AnimationPlayer at the end of Attack animation track
func _on_attack_finished():
	if target_player:
		current_state = State.CHASE
	else:
		current_state = State.WANDER


# --- COMBAT ---

func TakeDamage(dmg):
	if is_dead or is_freed:
		return

	HP = max(HP - dmg, 0)
	_show_damage_text(dmg)

	if HP <= 0:
		_die()
		return

	# Only play HURT animation if not already playing — damage always applies
	if not is_hurting:
		_play_hurt()


func _play_hurt() -> void:
	if not anim_tree or not anim_tree.has_animation(HURT_ANIMATION):
		return
	is_hurting = true
	velocity.x = 0
	velocity.z = 0
	anim_tree.play(HURT_ANIMATION)
	await anim_tree.animation_finished
	is_hurting = false


func ApplyKnockback() -> void:
	var source = target_player
	if not source:
		source = get_tree().root.find_child("Kalaya", true, false)

	if source is Node3D:
		var knockback_direction = source.global_position.direction_to(global_position)
		knockback_direction.y = 0
		if knockback_direction.length_squared() > 0.0:
			knockback_velocity = knockback_direction.normalized() * KNOCKBACK_FORCE
			knockback_timer = KNOCKBACK_DURATION


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	_pathfinder.reset()
	is_hurting = false
	remove_from_group("enemy")
	target_player = null
	knockback_timer = 0.0
	GROUND_PATHFINDER.make_non_blocking(self)


	velocity = Vector3.ZERO

	

	# 1. Play Idle animation instead of death
	_play_animation(IDLE_ANIMATION)
	$Skeleton3D.position.y = -0.045

	# 2. Start the fade particle
	fade_particles.emitting = true
	await fade_particles.finished

	# 3. Reveal the live form
	undead_mesh.visible = false
	alive_mesh.visible  = true
	restored.emit(self)

	# 4. Show "Thank you Kalaya!"
	_show_saved_text()

	# Notify island_4 parent that a fisherman was freed
	var pr = get_parent()
	if pr and pr.has_method("Die"):
		pr.Die()
	else:
		var prr = pr.get_parent()
		if prr and prr.has_method("Die"):
			prr.Die()

	# 5. Walk away then destroy
	_start_freed_walk()


# --- FREED STATE (after redemption) ---

func _start_freed_walk() -> void:
	is_freed = true
	target_player = null
	remove_from_group("enemy")
	GROUND_PATHFINDER.make_non_blocking(self)

	# Re-enable the root body collider so the fisherman stands on the floor.
	# (Area3D detection collider stays disabled — we no longer need it.)
	var root_col = get_node_or_null("CollisionShape3D")
	if root_col:
		root_col.disabled = false

	# Pick a random direction to walk toward
	var angle = randf() * TAU
	freed_target = global_position + Vector3(sin(angle) * 30.0, 0.0, cos(angle) * 30.0)
	freed_walk_timer = FREED_WALK_DURATION
	# Re-enable physics so the walk loop runs
	set_physics_process(true)
	_play_animation("Normal_Walk")
	$Skeleton3D.position.y =0.86



func _freed_walk_state(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	freed_walk_timer -= delta
	if freed_walk_timer <= 0.0:
		queue_free()
		return

	_play_animation("Normal_Walk")
	$Skeleton3D/alive.position.y = -0.893
	_move_toward(freed_target, WANDER_SPEED, delta)
	move_and_slide()


func _show_saved_text() -> void:
	var label = get_node_or_null("damage")
	if not label:
		return

	var island := get_tree().current_scene
	label.text = island.localize("Thank you Kalaya!") if island and island.has_method("localize") else "Thank you Kalaya!"
	label.modulate.a = 1.0
	label.visible = true
	label.position = Vector3(0.0, 1.5, 0.0)

	var tw = label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position:y", label.position.y + 1.2, 2.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 2.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.set_parallel(false)
	tw.tween_callback(label.hide)


func _show_damage_text(dmg: int):
	var label = get_node_or_null("damage")
	if not label:
		return

	label.text = str(dmg)
	label.modulate.a = 1.0
	label.visible = true
	label.position = Vector3(randf_range(-0.2, 0.2), 1.2, randf_range(-0.2, 0.2))

	var tw = label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position:y", label.position.y + 0.5, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.set_parallel(false)
	tw.tween_callback(label.hide)
