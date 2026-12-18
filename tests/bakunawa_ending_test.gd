extends SceneTree
const ENDING = preload("res://Scenes/Island/bakunawa_ending.gd")
const LOCALIZATION = preload("res://Assets/Scripts/localization.gd")
var checks := 0
var failed := false
var returns := 0

class Host extends Node:
	signal language_changed(language: String)
	var language := "en"
	func localize(text: String) -> String:
		return LOCALIZATION.translate(text, language)

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed = true
		push_error(message)

func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var host := Host.new()
	root.add_child(host)
	for result in ["good", "bad"]:
		for language in ["en", "tl"]:
			host.language = language
			var ending := ENDING.new()
			host.add_child(ending)
			ending.setup(host, result, {"saved": 35, "total": 35})
			var title_key := "The Sevenfold Dawn" if result == "good" else "The Eternal Eclipse"
			var summary_key := "Together, you restored the balance of the seven moons." if result == "good" else "The last moon is gone. The Moonblade's light fades into darkness."
			check(ending._title.text == host.localize(title_key) and ending._summary.text == host.localize(summary_key) and ending.lobby_button.text == host.localize("BACK TO LOBBY"), "Both ending outcomes use %s" % language)
			check(ending.layer > 1000 and ending.background.color == Color.BLACK, "Ending is opaque black and above every game overlay")
			for window_size in [Vector2i(1597, 892), Vector2i(960, 700), Vector2i(640, 360), Vector2i(360, 640)]:
				root.size = window_size
				for frame in range(4):
					await process_frame
				var view := root.get_visible_rect().size
				check(ending.background.position == Vector2.ZERO and ending.background.size.is_equal_approx(view), "Black background fills %s" % window_size)
				var content := ending._column.get_global_rect()
				check(content.position.x >= 0 and content.position.y >= 0 and content.end.x <= view.x + 1 and content.end.y <= view.y + 1, "Ending content fits %s in %s" % [window_size, language])
				check(content.get_center().distance_to(view * 0.5) < 1.0, "Ending content remains centered")
				check(ending.lobby_button.size.y >= 46 and ending.find_children("*", "BaseButton", true, false).size() == 1, "Back to Lobby is the only button and remains touchable")
			root.content_scale_size = Vector2i(1152, 648)
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
			for frame in range(4):
				await process_frame
			check(ending.background.size.is_equal_approx(root.get_visible_rect().size), "Canvas stretch cannot leave an uncovered screen edge")
			host.language = "tl" if language == "en" else "en"
			host.language_changed.emit(host.language)
			check(ending._title.text == host.localize(title_key) and ending._summary.text == host.localize(summary_key), "Visible ending follows a language change")
			ending.return_to_lobby.connect(func(): returns += 1)
			var before := returns
			ending.lobby_button.pressed.emit()
			ending.lobby_button.pressed.emit()
			check(returns == before + 1, "Lobby action fires once, including repeated clicks")
			ending.queue_free()
			await process_frame
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			root.content_scale_size = Vector2i.ZERO
	host.queue_free()
	await process_frame
	if not failed:
		print("PASS: Both endings use a full-screen black canvas, centered styled content, one accessible lobby button, responsive layouts, localization, and canvas stretch (%d checks)." % checks)
	quit(1 if failed else 0)
