extends CPUParticles3D

func _ready() -> void:
	amount = randi_range(2, 4)
	finished.connect(queue_free)
	restart()
	emitting = true
