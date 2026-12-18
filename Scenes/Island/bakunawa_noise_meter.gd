extends Control
## Brass gong and rising sound bars share one readable, animated noise display.

var value: float = 0.0:
	set(next):
		value = clampf(next, 0.0, 100.0)
		queue_redraw()
var _display: float = 0.0
var _beat: float = 0.0
var _pulse: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func strike() -> void:
	_pulse = 1.0

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_display = lerpf(_display, value, 1.0 - exp(-8.0 * delta))
	_beat += delta
	_pulse = maxf(0.0, _pulse - delta * 1.8)
	queue_redraw()

func _draw() -> void:
	var level := _display / 100.0
	var center := Vector2(32, size.y * 0.5)
	var radius := minf(27.0, size.y * 0.42)
	var gold := Color(0.95, 0.73, 0.32)
	var active := gold.lerp(Color(0.4, 0.95, 1.0), smoothstep(0.8, 1.0, level))
	draw_circle(center, radius, Color(0.24, 0.15, 0.08))
	draw_arc(center, radius, 0, TAU, 64, Color(0.5, 0.36, 0.17), 2.0, true)
	draw_arc(center, radius - 6, 0, TAU, 64, Color(0.64, 0.44, 0.19), 1.2, true)
	draw_circle(center, radius * 0.3, Color(0.72, 0.49, 0.19))
	draw_arc(center, radius + 2, -PI * 0.5, -PI * 0.5 + maxf(level * TAU, 0.001), 64, active, 3.0, true)
	if _pulse > 0.0:
		draw_arc(center, radius + 4 + (1.0 - _pulse) * 9.0, 0, TAU, 64, Color(active, _pulse * 0.6), 2.0, true)
	var start := 78.0
	var gap := 3.0
	var width := maxf(2.0, (size.x - start - 8.0) / 16.0 - gap)
	for index in range(16):
		var lit := level * 16.0 > index
		var motion := 0.5 + 0.5 * sin(_beat * 6.0 + index * 0.85)
		var height := 9.0 + (index % 4) * 4.0 + (9.0 * motion if lit else 0.0)
		var rect := Rect2(start + index * (width + gap), (size.y - height) * 0.5, width, height)
		draw_rect(rect, active if lit else Color(0.25, 0.23, 0.2))
	draw_line(Vector2(start, size.y - 6), Vector2(size.x - 8, size.y - 6), Color(0.42, 0.33, 0.18), 1.0)
