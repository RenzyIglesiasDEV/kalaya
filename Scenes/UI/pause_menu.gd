extends ColorRect

var game: Node

func _input(event: InputEvent) -> void:
	if not is_instance_valid(game) or game.mobile_mode or not game.GAME_START or game.game_over_running:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode != KEY_ESCAPE and event.physical_keycode != KEY_ESCAPE:
		return
	# This control processes while paused so Escape can also resume gameplay.
	if visible:
		game._resume_game()
	elif not get_tree().paused:
		game._show_pause_menu()
	else:
		return
	get_viewport().set_input_as_handled()
