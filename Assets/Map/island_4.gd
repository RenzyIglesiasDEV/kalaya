extends Node3D

signal fisherman_converted(current: int, total: int)

var Entered = false
@export var TOTAL_CORRUPTED_FISHERMEN: int = 0
var converted_fishermen: int = 0

@onready var main_node = get_tree().root.get_node("Island")
@onready var Kalaya = get_tree().root.get_node("Island").get_node("Characters").get_node("Kalaya")
var kalaya_dialogue = ["Ano ang nangyayari sa kanila?","Kailangan kong mapalaya ang mga mangingisda"]


func _ready() -> void:
	
	TOTAL_CORRUPTED_FISHERMEN = $Fisherman.get_child_count()


func _process(delta: float) -> void:
	pass


# Called by corrupted_fisherman.gd whenever Kalaya restores one fisherman.
func Die() -> void:
	if converted_fishermen >= TOTAL_CORRUPTED_FISHERMEN:
		return

	converted_fishermen += 1
	fisherman_converted.emit(converted_fishermen, TOTAL_CORRUPTED_FISHERMEN)

	var counter_text: String = main_node.localize("Converted Fishermen: %d/%d") % [
		converted_fishermen,
		TOTAL_CORRUPTED_FISHERMEN
	]
	main_node.ShowIslandMission(counter_text)

	if converted_fishermen == TOTAL_CORRUPTED_FISHERMEN:
		main_node.complete_quest("help_fishermen")
		main_node.PlayDrum()
		main_node.ShowCenterText("Quest Completed!")
		await get_tree().create_timer(2.5).timeout
		$"../Sounds/fighitng".stop()
		if Kalaya.has_method("UnlockSpiritSight"):
			Kalaya.UnlockSpiritSight()
			main_node.PlayDrum()
		
		main_node.ShowIslandMission("Go to the Ancestral Grave Land")
		main_node.add_quest("ancestral_land", "Find and Defeat Corrupted Elder Spirits")

func get_converted_fishermen_count() -> int:
	return converted_fishermen


func _on_area_3d_body_entered(body: Node3D) -> void:

	if body == Kalaya and main_node:
		if not Entered:
			if "help_fishermen" in main_node.active_quests:
				Entered = true
				main_node.ShowCenterText("Mangrove Shadows")
				$"../Sounds/fighitng".play()
				main_node.ShowIslandMission(main_node.localize("Converted Fishermen: %d/%d") % [converted_fishermen, TOTAL_CORRUPTED_FISHERMEN])
				await get_tree().create_timer(8).timeout
				for line in kalaya_dialogue:
					main_node.set_narration_text(line)
					main_node.narration_label.modulate.a = 1.0
					await get_tree().create_timer(1.5).timeout
			
				main_node.narration_label.modulate.a = 0.0
				await get_tree().create_timer(1).timeout
				
