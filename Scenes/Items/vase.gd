extends StaticBody3D

signal destroyed

const POTION = preload("res://Scenes/Items/HPPotion.tscn")
const DUST = preload("res://Scenes/fx/VaseDust.tscn")
@export var max_health: float = 10.0
var HP: float = 10.0
var is_destroyed := false

func _ready() -> void:
	HP = max_health
	add_to_group("breakables")

func TakeDamage(amount: float, _source: Node3D = null) -> void:
	if is_destroyed or amount <= 0:
		return
	HP = maxf(HP - amount, 0)
	if HP == 0:
		_destroy()

func _destroy() -> void:
	if is_destroyed:
		return
	is_destroyed = true
	remove_from_group("breakables")
	$Visual.hide()
	$CollisionShape3D.set_deferred("disabled", true)
	var dust := DUST.instantiate() as Node3D
	dust.top_level = true
	get_parent().add_child(dust)
	dust.global_position = global_position + Vector3.UP * 0.35
	var potion := POTION.instantiate() as Node3D
	potion.top_level = true
	get_parent().add_child(potion)
	potion.global_position = global_position + Vector3.UP * 0.12
	destroyed.emit()
	queue_free()
