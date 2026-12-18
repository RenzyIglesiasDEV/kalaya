extends Area3D

const ITEM_ID := "hp_potion"
@export var quantity := 1
@export var pickup_delay := 0.55
var elapsed := 0.0
var collecting := false
var pickup_target: Node3D
var collection_start := Vector3.ZERO
var scan_time := 0.0

func _ready() -> void:
	add_to_group("dropped_items")
	body_entered.connect(_on_body_entered)
	$Visual.scale = Vector3.ZERO
	create_tween().tween_property($Visual, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if collecting:
		return
	elapsed += delta
	$Visual.position.y = 0.45 + sin(elapsed * 2.6) * 0.07
	$Visual.rotation.y += delta * 1.5
	if elapsed < pickup_delay:
		return
	scan_time -= delta
	if scan_time <= 0:
		scan_time = 0.2
		for body in get_overlapping_bodies():
			if try_collect(body):
				break

func _on_body_entered(body: Node3D) -> void:
	try_collect(body)

func try_collect(body: Node3D) -> bool:
	if collecting or elapsed < pickup_delay or not is_instance_valid(body):
		return false
	if not body.has_method("add_inventory_item") or not body.get("GAME_STARTED") or body.get("is_dead"):
		return false
	if not body.add_inventory_item(ITEM_ID, quantity):
		$FullHint.text = _localize("Inventory full")
		$FullHint.show()
		return false
	collecting = true
	pickup_target = body
	collection_start = global_position
	$FullHint.hide()
	$CollisionShape3D.set_deferred("disabled", true)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_method(_fly_to_player, 0.0, 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property($Visual, "scale", Vector3.ONE * 0.05, 0.25)
	tween.set_parallel(false)
	tween.tween_callback(queue_free)
	return true

func _fly_to_player(weight: float) -> void:
	if is_instance_valid(pickup_target):
		global_position = collection_start.lerp(pickup_target.global_position + Vector3.UP * 0.8, weight)
	$Visual.rotation.y += 0.2

func _localize(text: String) -> String:
	var scene := get_tree().current_scene
	return scene.localize(text) if scene and scene.has_method("localize") else text
