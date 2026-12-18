extends Area3D

var encounter: Node3D
var exposed: bool = false


func set_exposed(active: bool) -> void:
	exposed = active
	visible = active
	collision_layer = 2 if active else 0
	if active:
		add_to_group("enemy")
	else:
		remove_from_group("enemy")


func TakeDamage(_amount: float) -> void:
	if exposed and is_instance_valid(encounter):
		encounter.show_hint("Approach the glowing throat and complete the gong rhythm!")
