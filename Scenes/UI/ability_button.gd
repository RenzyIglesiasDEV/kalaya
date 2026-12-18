extends Button
## Layout, colors, glyph and title are edited in each ability scene.

func update_state(remaining: float, duration: float, active: bool = false, unavailable: bool = false) -> void:
	disabled = active or remaining > 0.0 or unavailable
	$Status.text = ("ACTIVE " if active else "") + ("%.1fs" % remaining) if remaining > 0.0 else ("BLOCKED" if unavailable else "READY")
	$Meter.value = clampf(remaining / duration if active else 1.0 - remaining / duration, 0.0, 1.0) * 100.0

