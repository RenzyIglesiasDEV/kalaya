extends CharacterBody3D
class_name Monster
signal converted(villager: Monster)
enum State { WANDER, CHASE, ATTACK }
const GROUND_PATHFINDER = preload("res://Assets/Scripts/ground_pathfinder.gd")
var _pathfinder = GROUND_PATHFINDER.new()

@export var SPEED: float = 0.8
@export var WANDER_SPEED: float = 0.6
@export var DETECTION_RANGE: float = 8.0
@export var ATTACK_RANGE: float = 1.0
@export var ROTATION_SPEED: float = 10.0
@export var ATTACK_COOLDOWN: float = 3.0
@export var KNOCKBACK_FORCE: float = 1.6
@export var KNOCKBACK_DURATION: float = 0.25
@export var WANDER_RADIUS: float = 4.0
@export var WANDER_REACHED_DISTANCE: float = 0.4
@export var WALK_ANIMATION: String = "Villager_Walk"
@export var ATTACK_ANIMATION: String = "Village_Attack"
@export var DEATH_ANIMATION: String = "Villager_Die"
@export var IS_CORRUPTED: bool = false
const CORRUPTED_DAMAGE_MULTIPLIER: float = 0.05

var NormalGirl = "res://Assets/Models/NPC/normal_girl.png"
var NormalBoy = "res://Assets/Models/NPC/normal_boy.png"

var current_state = State.WANDER
var target_player : CharacterBody3D = null
@export var isReady = true
@onready var anim_tree: AnimationPlayer = $AnimationPlayer
@onready var fade_particles: CPUParticles3D = $fade
@onready var _skeleton: Skeleton3D = $Skeleton3D
@onready var _skeleton_height: float = _skeleton.position.y
@onready var _hip_bone: int = _skeleton.find_bone("mixamorig_Hips")
@onready var _hip_position: Vector3 = _skeleton.get_bone_pose_position(_hip_bone)

var HP: float = 100.0
var spawn_position := Vector3.ZERO
var wander_target := Vector3.ZERO
var attack_cooldown_timer = 0.0
var knockback_timer = 0.0
var knockback_velocity := Vector3.ZERO
var is_dead = false
var is_converted = false
var is_cleansing = false
var protecting_elder: Node3D = null
var escape_direction := Vector3.ZERO
var escape_destination := Vector3.INF
var escape_time_left: float = 0.0
const ESCAPE_DURATION: float = 3.0
const ESCAPE_SPEED: float = 2.4
const PLAYER_HIT_DAMAGE := 5.0
const PLAYER_HIT_DELAY := 0.32
var has_shrine_destination: bool = false
var shrine_destination := Vector3.ZERO
var reached_shrine: bool = false
var community_performing: bool = false
var community_gong_position := Vector3.ZERO
var _gong_beat_clock: float = 0.0

func _ready() -> void:
	_pathfinder.setup(self)
	_capture_spawn.call_deferred()
	_register_with_rescue_ledger.call_deferred()
	add_to_group("enemy")
	floor_snap_length = 0.5
	spawn_position = global_position
	_pick_wander_target()
	_play_animation(WALK_ANIMATION)
	var ran = randi_range(0,1)
	var skin = ["Boy","Girl"]
	var body = $Skeleton3D.get_node(skin[ran])
	$Skeleton3D/Boy.visible = false
	$Skeleton3D/Girl.visible = false
	body.visible = true

func _capture_spawn() -> void:
	# Wave spawners set world position and scale immediately after add_child().
	spawn_position = global_position
	_pathfinder.setup(self)
	_pick_wander_target()

func _register_with_rescue_ledger() -> void:
	if is_converted or is_queued_for_deletion():
		return
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor.has_method("register_rescue_candidate"):
			ancestor.register_rescue_candidate(self)
			return
		ancestor = ancestor.get_parent()
	

func _physics_process(delta: float) -> void:
	if is_converted:
		_escape_state(delta)
		return
	if not isReady or is_dead:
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
	# Gravity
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
		pos.y = global_position.y # Wag tumingin sa taas/baba
		# Check kung malapit na para umatake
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
	if is_dead or is_converted or current_state != State.ATTACK or not is_instance_valid(target_player):
		return
	if global_position.distance_to(target_player.global_position) > ATTACK_RANGE * 1.25:
		return
	if not _pathfinder.has_line_of_sight(target_player):
		return
	var to_player := target_player.global_position - global_position
	to_player.y = 0.0
	var forward := global_transform.basis.z
	forward.y = 0.0
	if forward.normalized().dot(to_player.normalized()) < 0.25:
		return
	if target_player.has_method("TakeDamage"):
		target_player.TakeDamage(PLAYER_HIT_DAMAGE, self)

func _move_toward(pos: Vector3, speed: float, delta: float) -> void:
	var direction: Vector3 = _pathfinder.direction_to(pos, delta)
	if not direction.is_zero_approx():
		_rotate_toward(global_position + direction, delta)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

func _rotate_toward(pos: Vector3, delta: float) -> void:
	var look_dir = global_position.direction_to(pos)
	look_dir.y = 0.0
	if look_dir.length_squared() == 0.0:
		return
	var target_rotation = atan2(look_dir.x, look_dir.z)
	var rotation_weight := clampf(ROTATION_SPEED * delta, 0.0, 1.0)
	if is_converted:
		# Normal_Walk faces the skeleton's +Z, which is rotated inside this scene.
		# Use world rotation because islands can also rotate the villager's parent.
		target_rotation -= $Skeleton3D.rotation.y
		global_rotation.y = lerp_angle(global_rotation.y, target_rotation, rotation_weight)
		return
	# Corrupted villagers are children of differently rotated island roots. Rotate
	# in world space so the model's +Z forward axis always faces its destination.
	global_rotation.y = lerp_angle(global_rotation.y, target_rotation, rotation_weight)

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
		_align_animation_height(anim_tree.get_animation(animation_name))
		anim_tree.play(animation_name)

func _align_animation_height(animation: Animation) -> void:
	# Idle has an elevated hip track; Normal_Walk only animates rotations and
	# otherwise inherits that elevated pose. Keep each clip at the scene's height.
	var hip_position := _hip_position
	var hip_track := animation.find_track(NodePath("Skeleton3D:mixamorig_Hips"), Animation.TYPE_POSITION_3D)
	if hip_track >= 0 and animation.track_get_key_count(hip_track) > 0:
		hip_position = animation.track_get_key_value(hip_track, 0)
	_skeleton.position.y = _skeleton_height - (hip_position.y - _hip_position.y) * _skeleton.transform.basis.y.y
	_skeleton.set_bone_pose_position(_hip_bone, hip_position)

# --- DETECTION (AREA3D SIGNALS) ---

func _on_area_3d_body_entered(body: Node3D) -> void:
	if is_dead or is_converted:
		return
	if body is Kalaya: # Pangalan ng iyong Player node
		target_player = body
		current_state = State.CHASE

func _on_area_3d_body_exited(body: Node3D) -> void:
	if body == target_player:
		target_player = null
		current_state = State.WANDER

# Tawagin ito mula sa AnimationPlayer (Attack animation end)
func _on_attack_finished():
	if target_player:
		current_state = State.CHASE
	else:
		current_state = State.WANDER

func TakeDamage(dmg):
	if is_dead or is_converted:
		return
	# Corrupted monsters resist 95% of incoming damage.
	var damage_taken: float = float(dmg)
	if IS_CORRUPTED:
		damage_taken *= CORRUPTED_DAMAGE_MULTIPLIER

	# 1. Bawasan muna ang HP
	HP = maxf(HP - damage_taken, 1.0 if is_spirit_bound() else 0.0)
	print("Corrupted Villager HP: ", HP)
	_show_damage_text(damage_taken)
	_play_animation("HURT", true)
	
	# 3. Check kung patay na
	if HP <= 0:
		_die()

func ApplyKnockback() -> void:
	if is_dead or is_converted:
		return
	var source = target_player
	if not source:
		source = get_tree().root.find_child("Kalaya", true, false)

	if source is Node3D:
		var knockback_direction = source.global_position.direction_to(global_position)
		knockback_direction.y = 0
		if knockback_direction.length_squared() > 0.0:
			knockback_velocity = knockback_direction.normalized() * KNOCKBACK_FORCE
			knockback_timer = KNOCKBACK_DURATION

func is_spirit_bound() -> bool:
	return is_instance_valid(protecting_elder) and not protecting_elder.call("is_defeated")

func _die():
	if is_dead or is_converted or is_cleansing or is_spirit_bound():
		return
	# Stop combat immediately, then reveal the normal villager after cleansing.
	is_dead = true
	_pathfinder.reset()
	is_cleansing = true
	target_player = null
	remove_from_group("enemy")
	GROUND_PATHFINDER.make_non_blocking(self)
	knockback_timer = 0.0
	velocity = Vector3.ZERO
	$Area3D/CollisionShape3D.set_deferred("disabled", true)
	$Particle.emitting = false
	_play_animation("Idle", true)
	anim_tree.speed_scale = 1.0
	fade_particles.restart()
	fade_particles.emitting = true
	await fade_particles.finished
	is_cleansing = false
	is_converted = true
	is_dead = false
	IS_CORRUPTED = false
	HP = 100.0
	for mesh_name in ["Boy", "Girl"]:
		var body := $Skeleton3D.get_node(mesh_name) as MeshInstance3D
		# Duplicate materials so restoring one villager does not change the others.
		for surface in range(body.mesh.get_surface_count()):
			var material := body.get_active_material(surface).duplicate() as StandardMaterial3D
			material.albedo_texture = load(NormalBoy if mesh_name == "Boy" else NormalGirl)
			body.set_surface_override_material(surface, material)
	_show_saved_text()
	var angle := randf() * TAU
	escape_direction = Vector3(sin(angle), 0.0, cos(angle))
	escape_time_left = ESCAPE_DURATION
	escape_destination = Vector3.INF
	_pathfinder.reset()
	_play_animation("Normal_Walk", true)
	anim_tree.speed_scale = 2.0

	var pr = get_parent()
	if pr and pr.has_method("Die"):
		pr.Die()
	else:
		var prr = pr.get_parent()
		if prr and prr.has_method("Die"):
			prr.Die()
	converted.emit(self)

func gather_at_shrine(destination: Vector3) -> void:
	has_shrine_destination = true
	shrine_destination = destination
	reached_shrine = false
	_pathfinder.reset()

func restore_as_ally(destination: Vector3) -> void:
	is_converted = true
	is_dead = false
	is_cleansing = false
	IS_CORRUPTED = false
	remove_from_group("enemy")
	GROUND_PATHFINDER.make_non_blocking(self)
	$Particle.emitting = false
	for mesh_name in ["Boy", "Girl"]:
		var body := $Skeleton3D.get_node(mesh_name) as MeshInstance3D
		for surface in range(body.mesh.get_surface_count()):
			var material := body.get_active_material(surface).duplicate() as StandardMaterial3D
			material.albedo_texture = load(NormalBoy if mesh_name == "Boy" else NormalGirl)
			body.set_surface_override_material(surface, material)
	gather_at_shrine(destination)

func _shrine_state(delta: float) -> void:
	var previous_position := global_position
	var horizontal_distance := Vector2(
		global_position.x - shrine_destination.x,
		global_position.z - shrine_destination.z
	).length()
	if horizontal_distance <= 0.25:
		reached_shrine = true
	if reached_shrine:
		velocity.x = 0.0
		velocity.z = 0.0
		anim_tree.speed_scale = 1.0
		if community_performing:
			_rotate_toward(community_gong_position, delta)
			_gong_beat_clock -= delta
			if _gong_beat_clock <= 0.0:
				_gong_beat_clock = 1.5 + randf_range(-0.1, 0.1)
				_play_animation(ATTACK_ANIMATION, true)
		else:
			_play_animation("Idle")
	else:
		var destination := shrine_destination
		destination.y = global_position.y
		_move_toward(destination, minf(ESCAPE_SPEED, horizontal_distance / delta), delta)
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = -0.1
	move_and_slide()
	if not reached_shrine:
		_update_restored_walk(previous_position, delta)

func _escape_state(delta: float) -> void:
	if has_shrine_destination:
		_shrine_state(delta)
		return
	escape_time_left -= delta
	if escape_time_left <= 0.0:
		queue_free()
		return
	if not is_on_floor():
		velocity += get_gravity() * delta
	var previous_position := global_position
	if not escape_destination.is_finite() or Vector2(global_position.x - escape_destination.x, global_position.z - escape_destination.z).length() < 0.3:
		_pick_escape_destination()
	_move_toward(escape_destination, ESCAPE_SPEED, delta)
	move_and_slide()
	_update_restored_walk(previous_position, delta)

func _pick_escape_destination() -> void:
	# Short, grounded hops avoid spending a full A* search on an off-island
	# destination for a villager who only remains in the scene for three seconds.
	var distance := minf(2.0, ESCAPE_SPEED * escape_time_left)
	for turn in [0, 1, -1, 2, -2, 3, -3, 4]:
		var direction := escape_direction.rotated(Vector3.UP, turn * PI / 4.0)
		var point: Vector3 = _pathfinder.walkable_destination(global_position + direction * distance)
		if point.is_finite():
			escape_direction = direction
			escape_destination = point
			return
	escape_destination = global_position + escape_direction * distance

func _update_restored_walk(previous_position: Vector3, delta: float) -> void:
	var movement := Vector2(global_position.x - previous_position.x, global_position.z - previous_position.z)
	var walking := movement.length() > maxf(delta, 0.0001) * 0.05
	anim_tree.speed_scale = 2.0 if walking else 1.0
	_play_animation("Normal_Walk" if walking else "Idle")

func _show_saved_text() -> void:
	var label := get_node_or_null("damage") as Label3D
	if not label:
		return
	var island := get_tree().current_scene
	label.text = island.localize("Thank you Kalaya!") if island and island.has_method("localize") else "Thank you Kalaya!"
	label.modulate.a = 1.0
	label.visible = true
	label.position = Vector3(0.0, 1.5, 0.0)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + 1.2, 2.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 2.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.set_parallel(false)
	tween.tween_callback(label.hide)

func _show_damage_text(dmg: float):
	var label = get_node_or_null("damage")
	if not label:
		return
		
	label.text = ("%.1f" % dmg).trim_suffix(".0")
	label.modulate.a = 1.0
	label.visible = true
	
	label.position = Vector3(randf_range(-0.2, 0.2), 1.2, randf_range(-0.2, 0.2))
	
	var tw = label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position:y", label.position.y + 0.5, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	
	tw.set_parallel(false)
	tw.tween_callback(label.hide)
