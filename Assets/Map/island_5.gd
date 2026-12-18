extends Node3D
@onready var main_node = get_tree().root.get_node("Island")
@onready var Kalaya = get_tree().root.get_node("Island").get_node("Characters").get_node("Kalaya")
var kalaya_dialogue = ["Bakit hindi sila namamatay?", "Ano ang Dahilan?"]

var Entered = false
const SPIRIT_SIGHT_RENDER_LAYER: int = 1 << 19
var monstersMax = 6
var monstersCount = 0

@export_group("Spirit Chains")
@export var chain_color: Color = Color(0.35, 0.95, 1.0, 0.85)
@export_range(0.005, 0.2) var chain_thickness: float = 0.025
@export_range(0.0, 3.0) var chain_elder_height: float = 1.25
@export_range(0.0, 16.0) var chain_emission_energy: float = 5.0
var spirit_chain_container: Node3D = null
var spirit_chains: Array[Dictionary] = []
var villagers_released_from_corruption: bool = false
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# Elder Spirits only exist visually while Kalaya's Spirit Sight is active.
	$Elders.add_to_group("spirit_sight_reveal")
	$Elders.visible = false
	# Keep only the direct Elder Spirit instances enabled. Do not recursively
	# show their model children: elder_spirits.gd hides the unchosen random model.
	for elder_node in $Elders.get_children():
		if elder_node is Node3D:
			elder_node.visible = true


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	_update_spirit_chains()
	
	if not "ancestral_land" in main_node.active_quests:
		return


func randomize_elder_spawns() -> void:
	var spawns_node := $Elders.get_node_or_null("Spawns")
	if not spawns_node:
		push_warning("Island_5/Elders/Spawns was not found.")
		return

	var spawn_points: Array[Node3D] = []
	for spawn_point in spawns_node.get_children():
		if spawn_point is Node3D:
			spawn_points.append(spawn_point)

	var elder_spirits: Array[Node3D] = []
	for elder in $Elders.get_children():
		if elder is Node3D and elder.has_method("set_spirit_sight_active"):
			if elder.has_method("is_defeated") and elder.call("is_defeated"):
				continue
			elder_spirits.append(elder)

	if spawn_points.size() < elder_spirits.size():
		push_warning("Not enough Elder spawn points for every Elder Spirit.")
		return

	# Shuffle once and take unique entries, so the two spirits never occupy the
	# same marker during one Spirit Sight activation.
	spawn_points.shuffle()
	for index in range(elder_spirits.size()):
		elder_spirits[index].global_position = spawn_points[index].global_position

	_create_spirit_chains(elder_spirits)


func set_spirit_chains_active(active: bool) -> void:
	if not active:
		_clear_spirit_chains()
	elif spirit_chain_container:
		spirit_chain_container.visible = true


func remove_spirit_chains_for_elder(elder: Node3D) -> void:
	# Iterate backward because matching chain records are removed in-place.
	for index in range(spirit_chains.size() - 1, -1, -1):
		var chain_data := spirit_chains[index]
		if chain_data["elder"] != elder:
			continue
		var chain: MeshInstance3D = chain_data["mesh"]
		if is_instance_valid(chain):
			chain.queue_free()
		spirit_chains.remove_at(index)


func on_elder_spirit_defeated(_defeated_elder: Node3D) -> void:
	if villagers_released_from_corruption:
		return

	# The dying Elder has already set is_dead before notifying Island 5.
	for elder in $Elders.get_children():
		if elder.has_method("is_defeated") and not elder.call("is_defeated"):
			return

	villagers_released_from_corruption = true
	for villager in $Monsters.get_children():
		if "IS_CORRUPTED" in villager:
			villager.IS_CORRUPTED = false

	print("All Elder Spirits defeated: corrupted villagers are now vulnerable.")


func _create_spirit_chains(elder_spirits: Array[Node3D]) -> void:
	_clear_spirit_chains()
	if elder_spirits.is_empty():
		return

	var villagers: Array[Node3D] = []
	for villager in $Monsters.get_children():
		if villager is Node3D:
			villagers.append(villager)
	villagers.shuffle()

	spirit_chain_container = Node3D.new()
	spirit_chain_container.name = "RuntimeSpiritChains"
	add_child(spirit_chain_container)

	var chain_material := StandardMaterial3D.new()
	chain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	chain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	chain_material.albedo_color = chain_color
	chain_material.emission_enabled = true
	chain_material.emission = Color(chain_color.r, chain_color.g, chain_color.b, 1.0)
	chain_material.emission_energy_multiplier = chain_emission_energy

	# With two Elders and six villagers this distributes exactly three targets
	# to each Elder. The modulo also keeps this safe if counts change later.
	for index in range(villagers.size()):
		var elder := elder_spirits[index % elder_spirits.size()]
		var villager := villagers[index]
		var chain_mesh := CylinderMesh.new()
		chain_mesh.height = 1.0
		chain_mesh.top_radius = chain_thickness
		chain_mesh.bottom_radius = chain_thickness
		chain_mesh.radial_segments = 8
		chain_mesh.rings = 1

		var chain := MeshInstance3D.new()
		chain.name = "SpiritChain_%d" % (index + 1)
		chain.mesh = chain_mesh
		chain.material_override = chain_material
		chain.layers |= SPIRIT_SIGHT_RENDER_LAYER
		spirit_chain_container.add_child(chain)
		spirit_chains.append({
			"elder": elder,
			"villager": villager,
			"mesh": chain,
		})

	_update_spirit_chains()


func _update_spirit_chains() -> void:
	for chain_data in spirit_chains:
		var elder: Node3D = chain_data["elder"]
		var villager: Node3D = chain_data["villager"]
		var chain: MeshInstance3D = chain_data["mesh"]
		if not is_instance_valid(elder) or not is_instance_valid(villager) or not is_instance_valid(chain):
			if is_instance_valid(chain):
				chain.visible = false
			continue
		if not elder.visible:
			chain.visible = false
			continue

		var lock_node := villager.get_node_or_null("lock") as Node3D
		var start_position := elder.global_position + Vector3.UP * chain_elder_height
		var end_position := lock_node.global_position if lock_node else villager.global_position
		var connection := end_position - start_position
		var distance := connection.length()
		if distance <= 0.001:
			chain.visible = false
			continue

		chain.visible = true
		var up := connection / distance
		var reference := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
		var right := reference.cross(up).normalized()
		var forward := up.cross(right).normalized()
		var chain_basis := Basis(right, up * distance, forward)
		chain.global_transform = Transform3D(chain_basis, (start_position + end_position) * 0.5)


func _clear_spirit_chains() -> void:
	spirit_chains.clear()
	if spirit_chain_container:
		spirit_chain_container.queue_free()
		spirit_chain_container = null

func Die():
	if monstersCount >= monstersMax:
		return
	monstersCount += 1
	main_node.ShowIslandMission(main_node.localize("Converted Villagers: %d/%d") % [monstersCount, monstersMax])
	if monstersCount == monstersMax:
		_clear_spirit_chains()
		main_node.complete_quest("ancestral_land")
		main_node.PlayDrum()
		main_node.ShowCenterText("Quest Completed!")
		$"../Sounds/fighitng".stop()

		await main_node.quest_completed_animation_done
		main_node.add_quest(
			"waves_of_undead",
			"Go to the last island and save its people."
		)
		main_node.ShowIslandMission("Go to the last island and save many people.")
	
func _on_area_3d_body_entered(body: Node3D) -> void:

	if body == Kalaya:
		if not Entered:
			if "ancestral_land" in main_node.active_quests:
				Entered = true
			
				main_node.ShowCenterText("Ancestral Land")
				for i in $Monsters.get_children():
					i.isReady = true
					i.get_node("Particle").emitting = true

				await get_tree().create_timer(8).timeout
				if monstersCount >= monstersMax:
					return
				$"../Sounds/fighitng".play()
				for line in kalaya_dialogue:
					if monstersCount >= monstersMax:
						main_node.narration_label.modulate.a = 0
						return
					main_node.set_narration_text(line)
					main_node.narration_label.modulate.a = 1.0
					await get_tree().create_timer(1.8).timeout
					
				main_node.narration_label.modulate.a = 0
				if monstersCount < monstersMax:
					main_node.ShowIslandMission("Use Spirit Sight to Know the Location of Elder Spirits")
