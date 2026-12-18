extends Node3D

var Entered = false
@onready var main_node = get_tree().root.get_node("Island")
@onready var Kalaya = get_tree().root.get_node("Island").get_node("Characters").get_node("Kalaya")


var kalaya_dialogue = ["Andito dapat ang nawawalang pahina..", "Ano ang mga 'yan?", ""]
var kalaya_dialogue2 = ["Andami nila!", "kailangan ko silang talunin para makuha ang", "nawawalang pahina!"]
var MISSIONS = ["Find and turn the Golden Gong", "Deafeat All Monsters", "Light The Braziers in order to open the Cave"]

var GongRotation = Vector3(2.5,-174.9,-0.9)
var GongTargetRot = Vector3(36.3,148.6,-2.5)
var current_step = 0
const MAX_STEPS = 10
var LIGHT_BRAZIER = false
var BRAZIERS_LIT = 0

var canRotate = false
var lit = false

var Killed = 0
var spawncave = false
var brazier_ui: CanvasLayer
var brazier_btn: Button
var gong_btn: Button
var current_brazier_near: int = -1
var lit_status = [false, false, false, false, false, false, false]
var audio_player_fire: AudioStreamPlayer
var audio_player_play: AudioStreamPlayer
@onready var floating_page = $Cave/page/FloatingPage
var page_initial_y: float = 0.0
var page_acquired: bool = false
func _ready() -> void:
	brazier_ui = CanvasLayer.new()
	add_child(brazier_ui)
	
	audio_player_fire = AudioStreamPlayer.new()
	add_child(audio_player_fire)
	audio_player_play = AudioStreamPlayer.new()
	add_child(audio_player_play)
	
	brazier_btn = Button.new()
	brazier_ui.add_child(brazier_btn)
	brazier_btn.visible = false
	brazier_btn.pressed.connect(_on_brazier_btn_pressed)
	
	gong_btn = Button.new()
	brazier_ui.add_child(gong_btn)
	gong_btn.visible = false
	gong_btn.text = main_node.localize("Rotate Gong")
	gong_btn.pressed.connect(_on_gong_btn_pressed)
	var gong_area = get_node_or_null("gong/Area3D")
	if gong_area:
		if not gong_area.body_entered.is_connected(_on_area_3d_2_body_entered):
			gong_area.body_entered.connect(_on_area_3d_2_body_entered)
		if not gong_area.body_exited.is_connected(_on_area_3d_2_body_exited):
			gong_area.body_exited.connect(_on_area_3d_2_body_exited)

	

	if floating_page:
		page_initial_y = floating_page.position.y
		
	for i in range(1, 8):
		var fire = get_node_or_null("Brazier_Fire_" + str(i))
		if fire:
			fire.visible = false

func _on_page_area_entered(body: Node3D) -> void:
	
	if body == Kalaya and not page_acquired:
		page_acquired = true
		floating_page.visible = false
		main_node.ShowCenterText("Missing Page Acquired")
		
		
		if main_node.has_method("add_quest"):
			main_node.add_quest("missing_page", "Missing Page Acquired")
			
		await get_tree().create_timer(1.0).timeout
		main_node.set_narration_text("Kailangan mong malaman ang alamat ni Bakunawa.")
		var tw = create_tween()
		tw.tween_property(main_node.narration_label, "modulate:a", 1.0, 0.5)
		await get_tree().create_timer(3.0).timeout
		var tw2 = create_tween()
		tw2.tween_property(main_node.narration_label, "modulate:a", 0.0, 1.0)
		
		await tw2.finished
		
		var cutscene_layer = CanvasLayer.new()
		cutscene_layer.layer = 120
		add_child(cutscene_layer)
		
		var bg = ColorRect.new()
		bg.color = Color(0, 0, 0, 0)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		cutscene_layer.add_child(bg)
		
		var img_rect = TextureRect.new()
		img_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		img_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img_rect.modulate.a = 0
		cutscene_layer.add_child(img_rect)

		var dialogue = Label.new()
		dialogue.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		dialogue.offset_left = -500.0
		dialogue.offset_top = -150.0
		dialogue.offset_right = 500.0
		dialogue.offset_bottom = -45.0
		dialogue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dialogue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dialogue.add_theme_font_override("font", preload("res://Assets/Fonts/Montserrat-SemiBold.ttf"))
		dialogue.add_theme_font_size_override("font_size", 26)
		dialogue.add_theme_color_override("font_color", Color(1.0, 0.9, 0.65, 1.0))
		dialogue.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 1.0))
		dialogue.add_theme_constant_override("shadow_outline_size", 8)
		dialogue.modulate.a = 0.0
		cutscene_layer.add_child(dialogue)

		var bakunawa_story := [
			"Noong unang panahon, nilikha ni Bathala ang pitong buwan upang gabayan ang mga tao sa dilim ng gabi.",
			"Nabighani si Bakunawa sa kanilang liwanag. Sa inggit at pagnanasa, nais niyang lamunin ang mga ito.",
			"Isa-isa niyang nilamon ang mga buwan, hanggang isang buwan na lamang ang naiwan sa kalangitan.",
			"Nagkaisa ang mga tao at gumawa ng ingay. Nainis si Bakunawa at pinakawalan niya ang mga buwan."
		]
		
		var fade_bg = create_tween()
		fade_bg.tween_property(bg, "color:a", 1.0, 1.5)
		await fade_bg.finished
		
		for i in range(1, 5):
			var path = "res://Assets/images/Bakunawa_" + str(i) + ".png"
			if ResourceLoader.exists(path):
				var tex = load(path)
				img_rect.texture = tex
				img_rect.modulate.a = 0.0
				dialogue.text = main_node.localize(bakunawa_story[i - 1])
				dialogue.modulate.a = 0.0
				
				var img_fade_in = create_tween()
				img_fade_in.tween_property(img_rect, "modulate:a", 1.0, 0.5)
				img_fade_in.parallel().tween_property(dialogue, "modulate:a", 1.0, 0.5)
				await img_fade_in.finished
				
				await get_tree().create_timer(3.0).timeout
				
				var img_fade_out = create_tween()
				img_fade_out.tween_property(img_rect, "modulate:a", 0.0, 0.5)
				img_fade_out.parallel().tween_property(dialogue, "modulate:a", 0.0, 0.5)
				await img_fade_out.finished
		
		# --- FADE OUT BLACK SCREEN ---
		var fade_bg_out = create_tween()
		fade_bg_out.tween_property(bg, "color:a", 0.0, 1.2)
		await fade_bg_out.finished
		
		cutscene_layer.queue_free()
		
		# Grant the Moon Dash ability to Kalaya
		# The unlock announcement will show AFTER the black screen is fully gone
		if Kalaya.has_method("UnlockMoonDash"):
			Kalaya.UnlockMoonDash()
			# Wait for the announcement to fully fade out before showing the new quest
			await Kalaya.moon_dash_announcement_finished
		
		# Complete old quest — wait for its gold fade-out animation to finish
		main_node.complete_quest("find_pages")
		await main_node.quest_completed_animation_done
		
		# Now show the new quest cleanly
		main_node.ShowCenterText("Quest Completed!")
		main_node.add_quest("help_fishermen", "Tulungan ang mga Mangingisda")
		main_node.HideMission()
		main_node.ShowIslandMission("Tulungan ang mga Mangingisda")
		
func _process(delta: float) -> void:
	
	
	if floating_page:
		floating_page.rotation_degrees.y += 25.0 * delta
		floating_page.position.y = page_initial_y + sin(Time.get_ticks_msec() / 1000.0 * 2.0) * 0.25
		
	if not LIGHT_BRAZIER:
		return
		
	var nearest = -1
	var min_dist = 2.0
	
	if is_instance_valid(Kalaya):
		for i in range(1, 8):
			var b = get_node_or_null("Brazier_" + str(i))
			if b:
				var dist = Kalaya.global_position.distance_to(b.global_position)
				if dist < min_dist and not lit_status[i-1]:
					nearest = i
					min_dist = dist
					
	current_brazier_near = nearest
	var previously_visible = brazier_btn.visible
	
	if current_brazier_near != -1:
		brazier_btn.text = main_node.localize("Light Brazier %d") % current_brazier_near
		brazier_btn.visible = true
		var cam = get_viewport().get_camera_3d()
		if cam:
			var b_node = get_node_or_null("Brazier_" + str(current_brazier_near))
			if b_node and not cam.is_position_behind(b_node.global_position):
				var screen_pos = cam.unproject_position(b_node.global_position)
				brazier_btn.position = screen_pos - brazier_btn.size / 2.0
				
		if not previously_visible and not main_node.mobile_mode:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		brazier_btn.visible = false
		if previously_visible and not main_node.mobile_mode:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			
	var gong_was_visible = gong_btn.visible


func _on_brazier_btn_pressed() -> void:
	if current_brazier_near != -1:
		if current_brazier_near == BRAZIERS_LIT + 1:
			BRAZIERS_LIT += 1
			lit_status[current_brazier_near - 1] = true
			var fire = get_node_or_null("Brazier_Fire_" + str(current_brazier_near))
			if fire:
				fire.visible = true
			
			audio_player_fire.stream = preload("res://Assets/Audio/FireLit.mp3")
			audio_player_fire.play()
			
			if BRAZIERS_LIT == 7:
				var door = get_node_or_null("Cave/Door")
				$"../Sounds/caveopen".play()
				if door:
					var tw = create_tween()
					tw.tween_property(door, "position:y", 4.0, 1.0)
				
				audio_player_play.stream = preload("res://Assets/Audio/play.mp3")
				audio_player_play.play()
				main_node.ShowIslandMission("Get the Missing Page")
		else:
			main_node.ShowCenterText("Light them in order!")
			BRAZIERS_LIT = 0
			for i in range(7):
				lit_status[i] = false
				var fire = get_node_or_null("Brazier_Fire_" + str(i + 1))
				if fire:
					fire.visible = false
		
		brazier_btn.visible = false
		if not main_node.mobile_mode:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func RotateGong():
	current_step += 1
	current_step = clamp(current_step, 0, MAX_STEPS)
	# convert step into 0 → 1
	var t = float(current_step) / float(MAX_STEPS)
	# interpolate rotation
	$gong.rotation_degrees.x = lerp(GongRotation.x, GongTargetRot.x, t)
	$gong.rotation_degrees.y = lerp(GongRotation.y, GongTargetRot.y, t)
	$gong.rotation_degrees.z = lerp(GongRotation.z, GongTargetRot.z, t)
	
	if current_step == 10 and not lit:
		lit = true
		$light2.visible = true
		main_node.PlayDrum()
		$monsters.visible = true
		for i in $monsters.get_children():
			i.isReady = true
		$"../Sounds/fighitng".play()
		var cam = main_node.get_node("EnvCamera")
		cam.current = true
		$Fire12.visible = true
		var tw = create_tween()
		cam.global_position = $gong.global_position
		cam.look_at($center.position)
		tw.tween_property(cam, "position", $center3.global_position, 3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				
				# 3. Keep looking at the target during the move
		tw.parallel().tween_method(
			
			func(_val): cam.look_at($center.global_position + Vector3(0,3.5,0)), 
			0.0, 1.0, 3
		)
		tw.tween_callback(func(): 
			await get_tree().create_timer(1).timeout
			for line in kalaya_dialogue2:
				main_node.set_narration_text(line)
				main_node.narration_label.modulate.a = 1.0
				await get_tree().create_timer(0.5).timeout
				
			main_node.narration_label.modulate.a = 0
			await get_tree().create_timer(2).timeout
			Kalaya.get_node("Camera").current = true
			main_node.ShowIslandMission(MISSIONS[1])
		)
		
func _on_gong_btn_pressed() -> void:
	if canRotate and current_step < 10:
		RotateGong()
		if current_step >= 10:
			canRotate = false
			if main_node.mobile_mode:
				gong_btn.visible = false
			if Kalaya.has_method("showGongRotate"):
				Kalaya.showGongRotate(false)
		elif Kalaya.has_method("RotateGong"):
			Kalaya.RotateGong(current_step * 10)

func _input(event: InputEvent) -> void:
	if not main_node.mobile_mode and canRotate and current_step < 10:
		if event is InputEventKey and event.keycode == KEY_R and event.pressed and not event.echo:
			_on_gong_btn_pressed()
	
func _on_area_3d_body_entered(body: Node3D) -> void:
	if body == Kalaya:
		if not Entered:
		
			if "find_pages" in main_node.active_quests:
				Entered = true
				main_node.ShowCenterText("The Whispering Shrines")
				
				main_node.ShowIslandMission(MISSIONS[0])
				
				await get_tree().create_timer(1).timeout
				for line in kalaya_dialogue:
					main_node.set_narration_text(line)
					main_node.narration_label.modulate.a = 1.0
					await get_tree().create_timer(1).timeout
			
				# 
				await get_tree().create_timer(1).timeout
				var cam = main_node.get_node("EnvCamera")
				cam.current = true
				var tw = create_tween()
				
				cam.global_position = $Start.global_position
				cam.look_at($gong.position)
				tw.tween_property(cam, "position", $center2.global_position, 3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				
				# 3. Keep looking at the target during the move
				tw.parallel().tween_method(
					func(_val): cam.look_at($gong.global_position), 
					0.0, 1.0, 3
				)
				tw.tween_callback(func(): 
					
					Kalaya.get_node("Camera").current = true
					)


func _on_area_3d_2_body_entered(body: Node3D) -> void:
	if body == Kalaya and current_step < 10:
		canRotate = true
		if main_node.mobile_mode:
			gong_btn.text = main_node.localize("Rotate Gong")
			gong_btn.visible = true
			var screen_size = get_viewport().get_visible_rect().size
			gong_btn.position = Vector2(screen_size.x / 2 - gong_btn.size.x / 2, screen_size.y / 2 + 150)
		else:
			if Kalaya.has_method("showGongRotate"):
				Kalaya.showGongRotate(true)

func _on_area_3d_2_body_exited(body: Node3D) -> void:
	if body == Kalaya:
		canRotate = false
		if main_node.mobile_mode:
			gong_btn.visible = false
		else:
			if Kalaya.has_method("showGongRotate"):
				Kalaya.showGongRotate(false)

func Die():
	Killed += 1
	if Killed > 3 and not spawncave:
		spawncave = true
		var cam = main_node.get_node("EnvCamera")
		cam.current = true
		var tw = create_tween()
				
		cam.global_position = $center2.global_position
		cam.look_at($Cave.position)
		tw.tween_property(cam, "position", $center2.global_position, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				
		# 3. Keep looking at the target during the move
		tw.parallel().tween_method(
			func(_val): cam.look_at($Cave/Door.global_position), 
			0.222, -0.135, -0.941
		)
		$"../Sounds/fighitng".stop()
		$"../Sounds/ground".play()
		tw.tween_callback(func():

			var original_pos = cam.position

			var shake_tween = create_tween()
			var spawn_tween = create_tween()
			spawn_tween.tween_property($Cave, "position", Vector3(0.222,-0.039,-0.941),1.5)

			for i in range(12):

				var random_offset = Vector3(
					randf_range(-0.15, 0.15),
					randf_range(-0.15, 0.15),
					randf_range(-0.15, 0.15)
				)

				shake_tween.tween_property(
					cam,
					"position",
					original_pos + random_offset,
					0.03
				)

			# return camera
			shake_tween.tween_property(
				cam,
				"position",
				original_pos,
				0.05
			)
			
			shake_tween.tween_callback(func():
				await get_tree().create_timer(2).timeout
				main_node.ShowIslandMission(MISSIONS[2])
				Kalaya.get_node("Camera").current = true
				LIGHT_BRAZIER = true
				)

		)
		
