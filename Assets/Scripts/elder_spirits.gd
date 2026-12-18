extends CharacterBody3D


const SPEED = 5.0
const JUMP_VELOCITY = 4.5

@export_group("Floating Effect")
@export_range(0.0, 1.0) var float_height: float = 0.12
@export_range(0.1, 5.0) var float_speed: float = 1.4

@export_group("Spirit Glow Overlay")
@export var glow_color: Color = Color(0.35, 0.85, 1.0, 0.45)
@export_range(0.0, 16.0) var glow_intensity: float = 4.0
@export_range(0.0, 0.1) var glow_outline_size: float = 0.025
@export_range(0.0, 1.0) var glow_pulse_amount: float = 0.2

@export_group("Spirit Sight Tracking")
@export_range(0.1, 20.0) var look_rotation_speed: float = 4.0
@export_range(-180.0, 180.0) var look_yaw_offset_degrees: float = 0.0

@export_group("Elder Health")
@export var MAX_HP: float = 100.0
@export_range(0.5, 10.0) var death_sink_duration: float = 3.0

@onready var spirit_visual: Node3D = $Elder
@onready var elder_model_1: Node3D = $Elder/Elder_1
@onready var elder_model_2: Node3D = $Elder/Elder_2
@onready var spirit_collision: CollisionShape3D = $CollisionShape3D
@onready var damage_label: Label3D = $damage
var spirit_visual_start_y: float = 0.0
var float_time: float = 0.0
var glow_overlay: StandardMaterial3D = null
var kalaya_target: Kalaya = null
var active_elder_model: Node3D = null
var HP: float = 250.0
var is_dead: bool = false


func _ready() -> void:
	HP = MAX_HP
	add_to_group("enemy")
	_select_random_elder_model()
	spirit_visual_start_y = spirit_visual.position.y
	# Give multiple Elder Spirits different phases so they do not bob in sync.
	float_time = randf() * TAU
	var player_node := get_tree().root.find_child("Kalaya", true, false)
	if player_node is Kalaya:
		kalaya_target = player_node
	_setup_glow_overlay()
	_update_health_text()
	set_spirit_sight_active(false)


func _select_random_elder_model() -> void:
	var use_first_model := randi_range(0, 1) == 0
	elder_model_1.visible = use_first_model
	elder_model_2.visible = not use_first_model
	active_elder_model = elder_model_1 if use_first_model else elder_model_2


func _process(delta: float) -> void:
	float_time += delta * float_speed
	spirit_visual.position.y = spirit_visual_start_y + sin(float_time) * float_height
	
	if glow_overlay:
		var pulse := 1.0 + sin(float_time * 1.35) * glow_pulse_amount
		glow_overlay.emission_energy_multiplier = glow_intensity * pulse

	if kalaya_target and kalaya_target.spirit_sight_active:
		_face_kalaya(delta)


func _face_kalaya(delta: float) -> void:
	var flat_direction := kalaya_target.global_position - global_position
	flat_direction.y = 0.0
	if flat_direction.length_squared() <= 0.0001:
		return

	var target_yaw := atan2(flat_direction.x, flat_direction.z)
	target_yaw += deg_to_rad(look_yaw_offset_degrees)
	global_rotation.y = lerp_angle(
		global_rotation.y,
		target_yaw,
		clampf(look_rotation_speed * delta, 0.0, 1.0)
	)


func set_spirit_sight_active(active: bool) -> void:
	# Collision changes are deferred so they are safe during physics callbacks.
	if spirit_collision:
		spirit_collision.set_deferred("disabled", not active or is_dead)
	if damage_label:
		damage_label.visible = active and not is_dead


func TakeDamage(dmg) -> void:
	# Elder Spirits are vulnerable only during Kalaya's Spirit Sight.
	if is_dead or not kalaya_target or not kalaya_target.spirit_sight_active:
		return

	HP = maxf(HP - float(dmg), 0.0)
	_update_health_text()
	if HP <= 0.0:
		_die()


func _update_health_text() -> void:
	if damage_label:
		damage_label.text = "HP: %d / %d" % [ceili(HP), ceili(MAX_HP)]


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	remove_from_group("enemy")
	set_spirit_sight_active(false)

	# Remove only the three chains controlled by this Elder.
	var island_5 := get_parent().get_parent()
	if island_5 and island_5.has_method("remove_spirit_chains_for_elder"):
		island_5.call("remove_spirit_chains_for_elder", self)
	if island_5 and island_5.has_method("on_elder_spirit_defeated"):
		island_5.call("on_elder_spirit_defeated", self)

	# Sink below the island before the Elder is finally removed.
	var sink_tween := create_tween()
	sink_tween.tween_property(self, "position:y", -10.0, death_sink_duration)\
		.set_trans(Tween.TRANS_SINE)\
		.set_ease(Tween.EASE_IN)
	await sink_tween.finished
	queue_free()


func is_defeated() -> bool:
	return is_dead


func _setup_glow_overlay() -> void:
	glow_overlay = StandardMaterial3D.new()
	glow_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_overlay.cull_mode = BaseMaterial3D.CULL_FRONT
	glow_overlay.albedo_color = glow_color
	glow_overlay.emission_enabled = true
	glow_overlay.emission = Color(glow_color.r, glow_color.g, glow_color.b, 1.0)
	glow_overlay.emission_energy_multiplier = glow_intensity
	glow_overlay.grow_enabled = glow_outline_size > 0.0
	glow_overlay.grow_amount = glow_outline_size
	if active_elder_model:
		for mesh in active_elder_model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = glow_overlay
