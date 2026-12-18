extends Node3D

const VILLAGER_SCENE = preload("res://Scenes/Character/CorruptedVillager.tscn")
const ELDER_SCENE = preload("res://Scenes/Character/ElderSpirits.tscn")
const SPIRIT_SIGHT_RENDER_LAYER: int = 1 << 19
const QUEST_ID := "waves_of_undead"
const MAX_WAVES := 3
const WAVE_DELAY := 3.0
@export var spawn_radius: float = 5.0
@export var shrine_radius: float = 0.5


var Entered: bool = false
var current_wave: int = 0
var wave_total: int = 0
var wave_saved: int = 0
var wave_lost: int = 0
var wave_active: bool = false
var completed: bool = false
var wave_villagers: Array[Monster] = []
var shrine_spots: Array[Vector3] = []
var shrine_assignment_counts: Array[int] = [0, 0, 0]
var wave_elder: CharacterBody3D
var protected_villagers: Array[Monster] = []
var elders: Node3D
var spirit_chains: Array[Dictionary] = []

@onready var main_node = get_tree().root.get_node("Island")
@onready var player = main_node.get_node("Characters/Kalaya")
@onready var monsters: Node3D = $monsters
@onready var shrine: Node3D = $Shrine
@onready var shrines: Array[Node3D] = [$Shrine, $Shrine2, $Shrine3]

func _ready() -> void:
	elders = Node3D.new()
	elders.name = "Elders"
	elders.add_to_group("spirit_sight_reveal")
	elders.visible = false
	add_child(elders)
	$Area3D.collision_mask |= player.collision_layer
	if not $Area3D.body_entered.is_connected(_on_area_3d_body_entered):
		$Area3D.body_entered.connect(_on_area_3d_body_entered)

func _on_area_3d_body_entered(body: Node3D) -> void:
	if body != player or Entered or completed:
		return
	if not "ancestral_land" in main_node.completed_quests:
		return
	if QUEST_ID in main_node.completed_quests:
		completed = true
		return
	Entered = true
	main_node.add_quest(QUEST_ID, "Save undead every waves to use help against Bakunawa")
	main_node.update_quest_ui("Save the undead in every wave to gain help against Bakunawa.")
	await get_tree().create_timer(2.0, false).timeout
	if not $Area3D.overlaps_body(player):
		Entered = false
		return
	_start_wave.call_deferred()
	$"../Sounds/fighitng".play()

func _start_wave() -> void:
	if completed or wave_active or current_wave >= MAX_WAVES:
		return
	current_wave += 1
	wave_total = randi_range(4, 7)
	wave_saved = 0
	wave_lost = 0
	wave_villagers.clear()
	wave_active = true
	for index in range(wave_total):
		var villager := VILLAGER_SCENE.instantiate() as Monster
		villager.name = "Wave_%d_Villager_%d" % [current_wave, index + 1]
		villager.isReady = true
		villager.converted.connect(_on_villager_converted)
		wave_villagers.append(villager)
		monsters.add_child(villager)
		# Island_6 is scaled in the world. Keep spawned villagers at their
		# authored world size instead of inheriting that parent scale.
		villager.top_level = true
		villager.scale = Vector3.ONE
		villager.global_position = _random_ground_position(global_position, spawn_radius)
		if main_node.has_method("register_rescue_candidate"):
			main_node.register_rescue_candidate(villager)
		villager.get_node("Particle").emitting = true
	_spawn_wave_elder()
	main_node.ShowCenterText(main_node.localize("Wave %d/%d") % [current_wave, MAX_WAVES])
	_show_progress()

func _spawn_wave_elder() -> void:
	wave_elder = ELDER_SCENE.instantiate() as CharacterBody3D
	wave_elder.name = "Wave_%d_ElderSpirit" % current_wave
	elders.add_child(wave_elder)
	wave_elder.top_level = true
	wave_elder.scale = Vector3.ONE * 0.8
	wave_elder.global_position = _random_ground_position(global_position, spawn_radius)
	for visual in wave_elder.find_children("*", "VisualInstance3D", true, false):
		visual.layers |= SPIRIT_SIGHT_RENDER_LAYER
	protected_villagers.clear()
	var shuffled := wave_villagers.duplicate()
	shuffled.shuffle()
	# Round up for odd-sized waves so roughly half always require the Elder.
	for index in range(ceili(wave_total * 0.5)):
		var villager: Monster = shuffled[index]
		villager.protecting_elder = wave_elder
		villager.IS_CORRUPTED = true
		protected_villagers.append(villager)
		_create_spirit_chain(villager)
	set_spirit_chains_active(player.get("spirit_sight_active") == true)

func _process(_delta: float) -> void:
	_update_spirit_chains()

func set_spirit_chains_active(active: bool) -> void:
	elders.visible = active
	if is_instance_valid(wave_elder):
		wave_elder.set_spirit_sight_active(active)
	_update_spirit_chains()

func _create_spirit_chain(villager: Monster) -> void:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.35, 0.95, 1.0, 0.85)
	material.emission_enabled = true
	material.emission = Color(0.35, 0.95, 1.0)
	material.emission_energy_multiplier = 5.0
	var mesh := CylinderMesh.new()
	mesh.height = 1.0
	mesh.top_radius = 0.025
	mesh.bottom_radius = 0.025
	mesh.radial_segments = 8
	mesh.rings = 1
	var chain := MeshInstance3D.new()
	chain.name = "SpiritChain_%d" % (spirit_chains.size() + 1)
	chain.mesh = mesh
	chain.material_override = material
	chain.layers |= SPIRIT_SIGHT_RENDER_LAYER
	elders.add_child(chain)
	spirit_chains.append({"villager": villager, "mesh": chain})

func _update_spirit_chains() -> void:
	for record in spirit_chains:
		var chain: MeshInstance3D = record["mesh"]
		var villager: Monster = record["villager"]
		if not is_instance_valid(chain):
			continue
		chain.visible = is_instance_valid(villager) and villager.is_spirit_bound()
		if not chain.visible:
			continue
		var lock := villager.get_node("lock") as Node3D
		var start := wave_elder.global_position + Vector3.UP * 1.25
		var end := lock.global_position
		var connection := end - start
		if connection.length() <= 0.001:
			chain.visible = false
			continue
		var up := connection.normalized()
		var reference := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
		var right := reference.cross(up).normalized()
		chain.global_transform = Transform3D(Basis(right, up * connection.length(), up.cross(right)), (start + end) * 0.5)

func remove_spirit_chains_for_elder(elder: Node3D) -> void:
	if elder != wave_elder:
		return
	for record in spirit_chains:
		var chain: MeshInstance3D = record["mesh"]
		if is_instance_valid(chain):
			chain.queue_free()
	spirit_chains.clear()

func on_elder_spirit_defeated(elder: Node3D) -> void:
	if elder != wave_elder or not elder.is_defeated():
		return
	for villager in protected_villagers:
		if is_instance_valid(villager):
			villager.protecting_elder = null
			villager.IS_CORRUPTED = false
	protected_villagers.clear()
	_show_progress()
	_try_complete_wave()

func _on_villager_converted(villager: Monster) -> void:
	if not wave_active or not wave_villagers.has(villager):
		return
	wave_villagers.erase(villager)
	villager.gather_at_shrine(_reserve_shrine_spot())
	wave_saved += 1
	_show_progress()
	_try_complete_wave()

func _try_complete_wave() -> void:
	if not wave_active or not wave_villagers.is_empty():
		return
	if is_instance_valid(wave_elder) and not wave_elder.is_defeated():
		return
	wave_active = false
	main_node.ShowCenterText(main_node.localize("Wave %d Complete!") % current_wave)
	if current_wave == MAX_WAVES:
		completed = true
		main_node.complete_quest(QUEST_ID)
		main_node.PlayDrum()
		main_node.ShowIslandMission("All 3 waves complete!")
		# Keep the completion banner, then continue into the final encounter.
		await main_node.quest_completed_animation_done
		main_node.begin_final_encounter()
		return
	main_node.ShowIslandMission(main_node.localize("Wave %d complete! Next wave in 3 seconds") % current_wave)
	await get_tree().create_timer(WAVE_DELAY, false).timeout
	_start_wave()

func on_villager_lost(villager: Node3D) -> void:
	if not wave_active or not wave_villagers.has(villager):
		return
	wave_villagers.erase(villager)
	protected_villagers.erase(villager)
	wave_lost += 1
	_show_progress()
	_try_complete_wave()

func _show_progress() -> void:
	var progress: String = main_node.localize("Wave %d/%d — Saved Villagers: %d/%d") % [current_wave, MAX_WAVES, wave_saved, wave_total]
	if wave_lost > 0:
		progress += " — " + main_node.localize("Lost: %d") % wave_lost
	if not protected_villagers.is_empty():
		progress += "\n" + (main_node.localize("An Elder Spirit protects %d villagers. Use Spirit Sight!") % protected_villagers.size())
	main_node.ShowIslandMission(progress)

func _ground_position(candidate: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 80.0, candidate + Vector3.DOWN * 80.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.collider != $Island_3/StaticBody3D:
		return Vector3.INF
	return hit.position + Vector3.UP * 0.05

func _random_ground_position(center: Vector3, radius: float) -> Vector3:
	for attempt in range(500):
		var offset := Vector3(randf_range(-radius, radius), 0, randf_range(-radius, radius))
		if offset.length() > radius:
			continue
		var candidate := _ground_position(center + offset)
		if not candidate.is_finite():
			continue
		var occupied := false
		for villager in monsters.get_children():
			if villager.global_position.distance_to(candidate) < 1.0:
				occupied = true
				break
		if not occupied:
			return candidate
	var fallback := _ground_position(shrine.global_position)
	return fallback if fallback.is_finite() else shrine.global_position

func _reserve_shrine_spot() -> Vector3:
	# Spread saved villagers evenly across all three shrines.
	var least_used: int = shrine_assignment_counts.min()
	var choices: Array[int] = []
	for index in shrine_assignment_counts.size():
		if shrine_assignment_counts[index] == least_used:
			choices.append(index)
	var shrine_index: int = choices.pick_random()
	shrine_assignment_counts[shrine_index] += 1
	var shrine_target := shrines[shrine_index]
	var destination := shrine_target.global_position
	var best_spacing := -1.0
	for attempt in range(32):
		# Keep the requested -1 to 1 X/Z variation around the chosen shrine.
		var candidate := shrine_target.global_position + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
		candidate = _ground_position(candidate)
		if not candidate.is_finite():
			continue
		var spacing := INF
		for spot in shrine_spots:
			spacing = minf(spacing, Vector2(spot.x, spot.z).distance_squared_to(Vector2(candidate.x, candidate.z)))
		if spacing > best_spacing:
			best_spacing = spacing
			destination = candidate
	shrine_spots.append(destination)
	return destination
