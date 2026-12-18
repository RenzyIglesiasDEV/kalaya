extends SceneTree

const ISLAND_SCRIPT = preload("res://Scenes/Island/island_6.gd")
const LOCALIZATION = preload("res://Assets/Scripts/localization.gd")

class SightPlayer extends "res://Assets/Scripts/kalaya.gd":
	func _ready() -> void:
		pass
	func _physics_process(_delta: float) -> void:
		pass

class QuestHost extends Node3D:
	signal quest_completed_animation_done
	var active_quests: Array = []
	var completed_quests: Array = []
	var completion_count := 0
	var beta_completion_count := 0
	var final_encounter_count := 0
	func begin_final_encounter() -> void:
		final_encounter_count += 1
	func localize(source: Variant) -> String:
		return LOCALIZATION.translate(source, "en")
	func show_beta_test_complete() -> void:
		beta_completion_count += 1
	func add_quest(id: String, description: String) -> void:
		assert(not description.is_empty())
		if id == "the_bakunawa":
			assert(description == "Defeat the bakunawa to restore the moons eaten.")
		active_quests.append(id)
	func complete_quest(id: String) -> void:
		active_quests.erase(id)
		completed_quests.append(id)
		completion_count += 1
		await get_tree().create_timer(0.01).timeout
		quest_completed_animation_done.emit()
	func ShowCenterText(_text: String) -> void:
		pass
	func update_quest_ui(_text: String) -> void:
		pass
	func ShowIslandMission(_text: String) -> void:
		pass
	func PlayDrum() -> void:
		pass

func _initialize() -> void:
	run.call_deferred()

func wait_for_cleansing(villagers: Array) -> void:
	for attempt in range(100):
		var all_saved := true
		for villager in villagers:
			all_saved = all_saved and villager.is_converted
		if all_saved:
			return
		await create_timer(0.05).timeout
	assert(false, "Cleansing must finish and convert every defeated villager")

func run() -> void:
	var host := QuestHost.new()
	host.name = "Island"
	var characters := Node3D.new()
	characters.name = "Characters"
	host.add_child(characters)
	var player := (load("res://Scenes/Character/Kalaya.tscn") as PackedScene).instantiate()
	player.set_script(SightPlayer)
	player.name = "Kalaya"
	player.collision_layer = 2
	characters.add_child(player)
	player.position = Vector3(100, 0, 100)
	var sounds := Node.new()
	sounds.name = "Sounds"
	host.add_child(sounds)
	var fighting := AudioStreamPlayer.new()
	fighting.name = "fighitng"
	sounds.add_child(fighting)
	var island := Node3D.new()
	island.name = "Island_6"
	island.set_script(ISLAND_SCRIPT)
	for node_name in ["monsters", "Shrine", "Shrine2", "Shrine3", "Island_3"]:
		var node := Node3D.new()
		node.name = node_name
		island.add_child(node)
	var area := Area3D.new()
	area.name = "Area3D"
	island.add_child(area)
	var area_collider := CollisionShape3D.new()
	var area_box := BoxShape3D.new()
	area_box.size = Vector3(20, 30, 20)
	area_collider.shape = area_box
	area.add_child(area_collider)
	var ground := StaticBody3D.new()
	ground.name = "StaticBody3D"
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	collider.shape = box
	ground.add_child(collider)
	ground.position.y = -0.5
	island.get_node("Island_3").add_child(ground)
	# Use the real island terrain and transforms without loading unrelated gameplay.
	var map_scene := load("res://Scenes/Island/Island.tscn") as PackedScene
	var map_state := map_scene.get_state()
	for node_index in range(map_state.get_node_count()):
		var path := str(map_state.get_node_path(node_index))
		for property_index in range(map_state.get_node_property_count(node_index)):
			var property_name := str(map_state.get_node_property_name(node_index, property_index))
			var value = map_state.get_node_property_value(node_index, property_index)
			if path == "Island_6" and property_name == "transform":
				island.transform = value
			elif path == "Island_6/Island_3" and property_name == "transform":
				island.get_node("Island_3").transform = value
			elif path == "Island_6/Island_3/StaticBody3D/CollisionShape3D" and property_name == "shape":
				collider.shape = value
				ground.position = Vector3.ZERO
			elif path in ["Island_6/Shrine", "Island_6/Shrine2", "Island_6/Shrine3"] and property_name == "transform":
				island.get_node(path.get_file()).transform = value
	host.add_child(island)
	root.add_child(host)
	await physics_frame
	await process_frame
	assert(area.collision_mask & player.collision_layer)
	area.body_entered.emit(player)
	assert(not island.Entered, "Island 5 must be completed first")
	player.global_position = island._random_ground_position(island.global_position, island.spawn_radius)
	await physics_frame
	await physics_frame
	host.completed_quests.append("ancestral_land")
	area.body_entered.emit(player)
	await create_timer(2.2).timeout
	assert(island.Entered and island.current_wave == 1)
	assert(host.active_quests.has("waves_of_undead"))
	var total_saved := 0
	for wave in range(1, 4):
		assert(island.current_wave == wave)
		assert(island.wave_total >= 4 and island.wave_total <= 7)
		assert(is_instance_valid(island.wave_elder) and not island.wave_elder.is_defeated())
		assert(island.protected_villagers.size() == ceili(island.wave_total * 0.5))
		assert(island.spirit_chains.size() == island.protected_villagers.size())
		assert(island.elders.visible == player.spirit_sight_active, "A new wave must respect Spirit Sight already being active")
		var elder: CharacterBody3D = island.wave_elder
		var protected: Array = island.protected_villagers.duplicate()
		var unprotected: Array = []
		for villager in island.wave_villagers:
			assert(villager.scale.is_equal_approx(Vector3.ONE))
			if not villager.is_spirit_bound():
				unprotected.append(villager)
		assert(unprotected.size() + protected.size() == island.wave_total)
		area.body_entered.emit(player)
		assert(island.current_wave == wave, "Re-entry must not start another wave")
		var villagers: Array = island.wave_villagers.duplicate()
		for villager in protected:
			villager.TakeDamage(1000000)
			assert(villager.HP == 1.0 and not villager.is_converted)
			villager._die()
			assert(not villager.is_converted, "Bound villagers cannot bypass the Elder requirement")
		for villager in unprotected:
			villager.TakeDamage(1000)
			assert(villager.is_cleansing and not villager.is_converted)
		await wait_for_cleansing(unprotected)
		for villager in unprotected:
			assert(villager.is_converted and not villager.is_cleansing)
		assert(island.wave_saved == unprotected.size() and island.wave_active)
		# Hidden Elders cannot be damaged. Spirit Sight reveals the Elder and chains.
		player.spirit_sight_active = false
		player._set_spirit_sight_reveals(false)
		var elder_hp: float = elder.HP
		elder.TakeDamage(1000)
		assert(elder.HP == elder_hp)
		assert(not island.elders.is_visible_in_tree())
		player.spirit_sight_active = true
		player._set_spirit_sight_reveals(true)
		assert(island.elders.is_visible_in_tree())
		for record in island.spirit_chains:
			assert(record.mesh.is_visible_in_tree())
		assert(elder.elder_model_1.visible != elder.elder_model_2.visible)
		elder.TakeDamage(1000)
		assert(elder.is_defeated())
		assert(island.protected_villagers.is_empty() and island.spirit_chains.is_empty())
		assert(island.wave_active, "Defeating the Elder unlocks villagers without converting them automatically")
		for villager in protected:
			assert(not villager.is_spirit_bound() and not villager.IS_CORRUPTED)
			assert(not villager.is_converted)
			villager.TakeDamage(10)
			assert(villager.is_cleansing and villager.fade_particles.emitting)
		await wait_for_cleansing(protected)
		for villager in villagers:
			var saved_count: int = island.wave_saved
			villager._die()
			assert(island.wave_saved == saved_count, "Repeated defeat must not count twice")
			assert(villager.is_converted and not villager.is_dead)
			assert(villager.has_shrine_destination)
			assert(not villager.is_in_group("enemy"))
			for mesh_name in ["Boy", "Girl"]:
				var mesh: MeshInstance3D = villager.get_node("Skeleton3D/" + mesh_name)
				var expected: String = villager.NormalBoy if mesh_name == "Boy" else villager.NormalGirl
				assert(mesh.get_active_material(0).albedo_texture.resource_path == expected)
			total_saved += 1
		assert(not island.wave_active)
		if wave < 3:
			if wave == 2:
				player.spirit_sight_active = false
				player._set_spirit_sight_reveals(false)
			await create_timer(2.8).timeout
			assert(island.current_wave == wave, "Next wave must wait three seconds")
			await create_timer(0.4).timeout
	assert(island.completed and host.completion_count == 1)
	assert(host.completed_quests.has("waves_of_undead"))
	await create_timer(10.0).timeout
	assert(host.beta_completion_count == 0 and host.final_encounter_count == 1)
	assert(not host.active_quests.has("waves_of_undead"))
	assert(island.get_node("monsters").get_child_count() == total_saved)
	for villager in island.get_node("monsters").get_children():
		assert(villager.reached_shrine, "Saved villager should reach shrine")
		assert(villager.anim_tree.current_animation == "Idle")
	for i in range(island.shrine_spots.size()):
		var near_shrine := false
		for shrine in island.shrines:
			var offset: Vector3 = island.shrine_spots[i] - shrine.global_position
			near_shrine = near_shrine or (absf(offset.x) <= 1.001 and absf(offset.z) <= 1.001)
		assert(near_shrine)
		for j in range(i):
			assert(island.shrine_spots[i] != island.shrine_spots[j])
	await create_timer(3.2).timeout
	assert(island.current_wave == 3 and host.completion_count == 1)
	# An unresolved villager lost to a hazard must not leave the final wave stuck.
	var lost_villager = load("res://Scenes/Character/CorruptedVillager.tscn").instantiate()
	lost_villager.isReady = false
	island.monsters.add_child(lost_villager)
	island.completed = false
	island.wave_active = true
	island.wave_saved = 0
	island.wave_lost = 0
	island.wave_total = 1
	island.wave_villagers.append(lost_villager)
	island.on_villager_lost(lost_villager)
	await create_timer(0.05).timeout
	assert(island.completed and not island.wave_active and island.wave_lost == 1)
	assert(host.final_encounter_count == 2, "Hazard losses still allow the wave to finish and launch the finale")
	lost_villager.queue_free()
	print("PASS: one Elder per wave, protected half, Spirit Sight, chains, Elder defeat, three waves, delay, conversion, and shrines")
	host.queue_free()
	await process_frame
	quit()
