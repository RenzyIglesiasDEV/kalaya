extends SceneTree

const ITEMS = preload("res://Assets/Scripts/inventory_data.gd")
const VASE = preload("res://Scenes/Items/Vase.tscn")
const POTION = preload("res://Scenes/Items/HPPotion.tscn")
const LOCALIZATION = preload("res://Assets/Scripts/localization.gd")

class Host extends Node3D:
	var language := "en"
	var saves := 0
	func localize(source: Variant) -> String:
		return LOCALIZATION.translate(source, language)
	func _save_game_data() -> void:
		saves += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var data := ITEMS.new()
	assert(data.slots.size() == 20)
	assert(data.add_item("hp_potion", 100))
	assert(data.slots[0].quantity == 99 and data.slots[1].quantity == 1)
	var saved := data.to_save_data()
	data.restore(JSON.parse_string(JSON.stringify(saved)))
	assert(data.slots[1].quantity == 1)
	assert(data.add_item("hp_potion", 1880))
	assert(not data.add_item("hp_potion"))
	assert(data.slots[19].quantity == 99)
	assert(not data.add_item("unknown") and not data.add_item("hp_potion", -2))
	data.restore([{"item_id": "hp_potion", "quantity": -3}, {"item_id": "unknown", "quantity": 9}])
	assert(data.slots[0].is_empty() and data.slots[1].is_empty())
	data.restore(null)
	assert(data.slots.size() == 20 and data.slots[19].is_empty())

	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(960, 600)
	var host := Host.new()
	root.add_child(host)
	current_scene = host
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = BoxShape3D.new()
	floor_shape.shape.size = Vector3(40, 0.4, 40)
	floor_body.position.y = -0.2
	floor_body.add_child(floor_shape)
	host.add_child(floor_body)
	var player := (load("res://Scenes/Character/Kalaya.tscn") as PackedScene).instantiate()
	player.start_island = 1
	player.position = Vector3(0, 0.1, 0)
	host.add_child(player)
	player.StartGame()
	await create_timer(0.2).timeout
	assert(not player.get_node("CanvasLayer/Control/Stats/InventoryButton").visible)
	var vase := VASE.instantiate()
	vase.position = Vector3(0, 0, 1.0)
	host.add_child(vase)
	assert(vase.HP == 10)
	assert(player._get_attack_targets().has(vase), "Normal player attacks must find the vase")
	var distant_vase := VASE.instantiate()
	distant_vase.position = Vector3(0, 0, 2.5)
	host.add_child(distant_vase)
	# The same range must apply even if the vase is in the cached overlap list.
	player.Enemies.append(distant_vase)
	assert(not player._get_attack_targets().has(distant_vase), "Distant vases must not be hit")
	vase.TakeDamage(4)
	assert(vase.HP == 6 and get_nodes_in_group("dropped_items").is_empty())
	# Exercise the real sword attack, which applies its normal damage to breakables.
	player._play_attack(1)
	await create_timer(0.6).timeout
	assert(not is_instance_valid(vase), "Vase survived sword: HP %s, player %s, targets %s" % [vase.HP if is_instance_valid(vase) else 0, player.position, player._get_attack_targets()])
	assert(distant_vase.HP == 10, "Swinging must leave distant vases intact")
	assert(get_nodes_in_group("dropped_items").size() == 1)
	var potion = get_nodes_in_group("dropped_items")[0]
	var dust := host.get_node("VaseDust") as CPUParticles3D
	assert(dust.amount >= 2 and dust.amount <= 4 and dust.emitting)
	var rotation_before: float = potion.get_node("Visual").rotation.y
	var height_before: float = potion.get_node("Visual").position.y
	await create_timer(0.25).timeout
	assert(potion.get_node("Visual").rotation.y != rotation_before)
	assert(potion.get_node("Visual").position.y != height_before)
	assert(not potion.try_collect(player), "Pickup delay prevents instant collection")
	player.position = Vector3(0, 0.1, 1.3)
	for attempt in range(30):
		if potion.collecting:
			break
		await create_timer(0.02).timeout
	assert(potion.collecting and player.inventory.slots[0].quantity == 1)
	assert(not potion.try_collect(player), "Collection must not duplicate items")
	await create_timer(1.0).timeout
	assert(not is_instance_valid(potion) and not is_instance_valid(dust))
	assert(host.saves == 1)

	# B opens/closes the real inventory, and using a slot heals and consumes once.
	var key := InputEventKey.new()
	key.physical_keycode = KEY_B
	key.pressed = true
	assert(key.is_action_pressed("inventory"))
	player._unhandled_input(key)
	assert(player.inventory_ui.visible)
	assert(player.inventory_ui.grid.columns == 4 and player.inventory_ui.grid.get_child_count() == 20)
	assert(player.inventory_ui.slot_buttons[0].icon != null)
	player.HP = 50
	player.inventory_ui.slot_buttons[0].pressed.emit()
	assert(player.HP == 60 and player.inventory.slots[0].is_empty())
	assert(host.saves == 2)
	var healing: CPUParticles3D = get_nodes_in_group("healing_bursts")[0]
	assert(healing.emitting and healing.one_shot and healing.amount >= 7 and healing.amount <= 10)
	assert(not healing.local_coords and healing.global_basis.get_scale().is_equal_approx(Vector3.ONE))
	await create_timer(1.8).timeout
	assert(not is_instance_valid(healing) and get_nodes_in_group("healing_bursts").is_empty(), "Healing signs stop and clean up after one shot")
	player.add_inventory_item("hp_potion", 2)
	player.HP = player.MaxHP
	player.inventory_ui.slot_buttons[0].pressed.emit()
	assert(player.inventory.slots[0].quantity == 2)
	assert(get_nodes_in_group("healing_bursts").is_empty(), "Full health does not trigger a healing burst")
	player.HP -= 3
	player.inventory_ui.slot_buttons[0].pressed.emit()
	assert(player.HP == player.MaxHP and player.inventory.slots[0].quantity == 1)
	player._unhandled_input(key)
	assert(not player.inventory_ui.visible)

	# H consumes one potion per press, including a stack after an empty slot.
	player.inventory.restore([{}, {"item_id": "hp_potion", "quantity": 3}])
	player.HP = 50
	var potion_key := InputEventKey.new()
	potion_key.physical_keycode = KEY_H
	potion_key.pressed = true
	var bursts_before := get_nodes_in_group("healing_bursts").size()
	player._unhandled_input(potion_key)
	assert(player.HP == 60 and player.inventory.slots[1].quantity == 2)
	assert(get_nodes_in_group("healing_bursts").size() == bursts_before + 1, "H triggers the same healing burst as inventory use")
	potion_key.echo = true
	player._unhandled_input(potion_key)
	assert(player.HP == 60 and player.inventory.slots[1].quantity == 2)
	assert(get_nodes_in_group("healing_bursts").size() == bursts_before + 1, "Key repeat cannot duplicate healing particles")
	potion_key.echo = false
	player.encounter_input_locked = true
	player._unhandled_input(potion_key)
	assert(player.HP == 60 and player.inventory.slots[1].quantity == 2)
	player.encounter_input_locked = false
	player.HP = player.MaxHP
	player._unhandled_input(potion_key)
	assert(player.inventory.slots[1].quantity == 2)
	player.HP -= 3
	player._unhandled_input(potion_key)
	assert(player.HP == player.MaxHP and player.inventory.slots[1].quantity == 1)
	player.inventory.restore([])
	player.HP = 50
	player._unhandled_input(potion_key)
	assert(player.HP == 50)
	# Upgrade a stale E binding as well as a fresh action map.
	if not InputMap.has_action("spirit_sight"):
		InputMap.add_action("spirit_sight")
	var old_sight_key := InputEventKey.new()
	old_sight_key.physical_keycode = KEY_E
	InputMap.action_add_event("spirit_sight", old_sight_key)
	player.UnlockSpiritSight(false)
	assert(not potion_key.is_action_pressed("spirit_sight"))
	assert(not old_sight_key.is_action_pressed("spirit_sight"))
	var sight_key := InputEventKey.new()
	sight_key.physical_keycode = KEY_Q
	sight_key.pressed = true
	assert(sight_key.is_action_pressed("spirit_sight"))
	player.add_inventory_item("hp_potion")
	player._unhandled_input(sight_key)
	assert(player.HP == 50 and player.inventory.slots[0].quantity == 1, "Q remains Spirit Sight and cannot consume a potion")

	# Full inventory leaves the bottle available until a slot has room.
	player.inventory.restore([])
	assert(player.add_inventory_item("hp_potion", 1980))
	var extra := POTION.instantiate()
	extra.position = Vector3(0, 0, 1.3)
	host.add_child(extra)
	await create_timer(0.8).timeout
	assert(not extra.collecting and extra.get_node("FullHint").visible)
	player.HP -= 30
	assert(player.use_inventory_potion(0))
	await create_timer(0.6).timeout
	assert(not is_instance_valid(extra) and player.inventory.slots[0].quantity == 99)

	# Mobile entry point sits below Skill Tree; the modal covers touch controls.
	player.mobile_mode = true
	player.StartGame()
	var button: Button = player.get_node("CanvasLayer/Control/Stats/InventoryButton")
	assert(button.visible)
	assert(button.position.y > player.get_node("CanvasLayer/Control/Stats/Button").get_rect().end.y)
	assert(player.get_node("InventoryLayer").layer > player.mobile_ui.layer)
	player.joystick_active = true
	player.joystick_touch_id = 1
	player.joystick_vector = Vector2.ONE
	button.pressed.emit()
	assert(player.inventory_ui.visible and not player.joystick_active)
	assert(player.joystick_touch_id == -1 and player.joystick_vector == Vector2.ZERO)
	for language in ["en", "tl"]:
		host.language = language
		player._refresh_ability_book()
		assert(button.text == host.localize("Inventory"))
		assert(player.inventory_ui.title.text == host.localize("Inventory"))
		for viewport_size in [Vector2i(960, 600), Vector2i(360, 640), Vector2i(640, 360)]:
			root.size = viewport_size
			for frame in range(6):
				await process_frame
			var bounds: Rect2 = player.inventory_ui.panel.get_global_rect()
			assert(bounds.position.x >= 0 and bounds.position.y >= 0, "Panel overflows %s: %s" % [viewport_size, bounds])
			assert(bounds.end.x <= viewport_size.x and bounds.end.y <= viewport_size.y, "Panel overflows %s: %s" % [viewport_size, bounds])
			for slot in player.inventory_ui.slot_buttons:
				assert(bounds.encloses(slot.get_global_rect()))
	player.inventory_ui.close_button.pressed.emit()
	assert(not player.inventory_ui.visible)
	host.queue_free()
	await process_frame
	print("PASS: Vase sword damage, dust, floating pickup, inventory capacity, healing, autosave, B/mobile controls, localization and UI bounds")
	quit()
