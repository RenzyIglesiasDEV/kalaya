extends Control
## A hit ring outlives the rhythm target, including the fifth successful tap.

const DURATION := 0.6
var elapsed := 0.0
var radius := 38.0

func setup(center: Vector2, target_radius: float) -> void:
	radius = target_radius
	size = Vector2.ONE * radius * 6.0
	position = center - size * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 30
	add_to_group("gong_hit_ripples")
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var progress := clampf(elapsed / DURATION, 0.0, 1.0)
	var center := size * 0.5
	for index in range(3):
		var wave := clampf(progress * 1.4 - index * 0.15, 0.0, 1.0)
		if wave <= 0.0:
			continue
		var color := Color(1.0, 0.81, 0.38).lerp(Color(0.45, 1.0, 0.85), wave)
		color.a = (1.0 - wave) * (1.0 - progress)
		draw_arc(center, radius * (1.0 + wave * 1.8), 0.0, TAU, 72, color, 3.5 - wave * 2.0, true)
	if progress < 0.3:
		draw_circle(center, radius, Color(1.0, 0.85, 0.5, (1.0 - progress / 0.3) * 0.2))
