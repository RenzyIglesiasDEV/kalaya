extends CharacterBody3D


const SPEED = 5.0
const JUMP_VELOCITY = 4.5
var QuestStarted= false
var dialogue_count = 0
var elder_dialogue = [
	"Kalaya... nakikita mo rin ito, hindi ba? Ang langit na dumanak ng dugo...",
	"Ang Bakunawa ay hindi lamang isang simpleng halimaw; ito ang aninong isinilang mula sa ating mga nakalimutang ritwal.",
	"Nilalamon nito ang mga buwan upang ilubog ang mundo sa isang sinaunang katahimikan, kung saan ang 'Kawalan' lamang ang makakatili.",
	"Ang Sinaunang Tatak ay nagkaroon ng lamat dahil itinigil na natin ang pag-awit ng mga kanta para sa Pitong Buwan.",
	"Kapag naglaho ang huling buwan, tataas ang mga alon at aanurin ang Kalaya patungo sa kawalan.",
	"Hindi ka pa sapat na malakas para harapin ang Serpiyente, bata. Kailangan mo ang karunungan ng mga ninuno.",
	"Dapat mong tawirin ang Dakilang Bambang patungo sa susunod na isla.",
	"Hanapin mo ang Dambana ng mga Bulong. Nakatayo na ito simula pa noong pandayin ang unang buwan.",
	"Nakatago sa mga bato nito ang 'Libro ng Liwanag'.",
	"Ang mga pahina lamang nito ang makapagtuturo sa iyo ng Indayog ng Ikapitong Ritwal.",
	"Humayo ka na... bago pa maging itim ang kalangitan magpakailanman."
]


func _physics_process(delta: float) -> void:
	pass

func _on_interaction_area_body_entered(body):
	if body.name == "Kalaya" and not QuestStarted:
		QuestStarted = true
		# Only start dialogue if the quest is active
		var main_node = get_tree().root.get_node("Island") # Adjust path to your main node
		if "find_elder" in main_node.active_quests:
			start_elder_talk(main_node)

func start_elder_talk(main_node):
	# Loop through the dialogue lines
	for line in elder_dialogue:
		main_node.set_narration_text(line)
		main_node.narration_label.modulate.a = 1.0
		await get_tree().create_timer(3.0).timeout
	
	# After dialogue ends
	main_node.complete_quest("find_elder")
	await get_tree().create_timer(1).timeout
	main_node.narration_label.modulate.a = 0.0
	main_node.add_quest("find_book", "Hanapin ang Unang Kapiraso ng Buwan sa kailaliman ng mga Yungib.")


func _on_area_3d_body_entered(body: Node3D) -> void:
	_on_interaction_area_body_entered(body)
