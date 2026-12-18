extends Node3D

var Entered = false
@onready var main_node = get_tree().root.get_node("Island")
@onready var Kalaya = get_tree().root.get_node("Island").get_node("Characters").get_node("Kalaya")

var kalaya_dialogue = ["Hm... Parang wala akong nakikitang Libro..", "Imposibleng wala iyon dito.", "..Huh!? ano iyon?"]
@onready var kl

var Thanks = ["Babaylan: Maraming Salamat Sa pagligtas sa Akin!!","Kalaya: Walang Anuman, Babaylan", "Kalaya: Matanong ko lang, nasaan ang libro?","Babae: Ito ang libro, ito ay aking pinrotektahan", "Babaylan: Laban sa mga masamama.","Babaylan: ngunit may isang pahinang importante ang nawalala, Kalya.", "Kalaya: Ha? anong pahina?", "Babaylan: ang Pahinang tutulong matalo ang Bakunawa", "Babaylan: Kailangan mo itong hanapin, Kalaya", "Kalaya: Maraming salamat Babaylan"]

func _ready():
	if main_node:
		kl = main_node.get_node_or_null("Kalaya")
		
func GiveBook():
	main_node.complete_quest("find_book")
	await get_tree().create_timer(1).timeout
	main_node.narration_label.modulate.a = 0.0
	main_node.get_node("Screen").get_node("CanvasLayer").get_node("Screen").get_node("GameUI").get_node("Book").visible = true
	main_node.add_quest("find_pages", "Hanapin ang nawawalang Pahina")
	main_node.HideMission()
	main_node.ShowCenterText("Quest Completed!")

func Die():
	$Lady.get_node("AnimationPlayer").play("Talking")
	$"../Sounds/fighitng".stop()
	await get_tree().create_timer(2).timeout
	for i in Thanks:
		main_node.set_narration_text(i)
		main_node.narration_label.modulate.a = 1.0
		await get_tree().create_timer(2.5).timeout
	
	GiveBook()
	main_node.ShowIslandMission("Get Book from Babaylan")
	Kalaya.LibroUnlocked()

	
func _on_area_3d_body_entered(body: Node3D) -> void:
	if body is Kalaya:
		if not Entered:
		
			if "find_book" in main_node.active_quests:
				Entered = true
				main_node.ShowCenterText("The Shore of Sorrow")
				
				await get_tree().create_timer(1).timeout
				
				for line in kalaya_dialogue:
					main_node.set_narration_text(line)
					main_node.narration_label.modulate.a = 1.0
					await get_tree().create_timer(2.5).timeout
			
				$"../Sounds/fighitng".play()
				await get_tree().create_timer(1).timeout
				main_node.set_narration_text("TULONG!!! TULONG!!!!")
				main_node.narration_label.modulate.a = 1.0
				await get_tree().create_timer(1).timeout
				var cam = main_node.get_node("EnvCamera")
				cam.current = true
				var tw = create_tween()
				$CorruptedVillager.isReady = true
				cam.global_position = $Start.global_position
				cam.look_at($Lady.position)
				tw.tween_property(cam, "position", $End.global_position, 3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				
		# 3. Keep looking at the target during the move
				tw.parallel().tween_method(
					func(_val): cam.look_at($Lady.global_position), 
					0.0, 1.0, 3
				)
				tw.tween_callback(func(): 
					kl = main_node.get_node("Characters").get_node("Kalaya")
					if kl:
						kl.get_node("Camera").current = true
						main_node.ShowIslandMission("Help Babaylan, Defeat the Monster")
					)
				
