extends Node3D
## Gate every instance, including fires placed outside the main Fires container.

var _intro_complete: bool = true
var _requested_visible: bool = true

@onready var particles: GPUParticles3D = $GPUParticles3D
@onready var fire_audio: AudioStreamPlayer3D = $AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("island_fire_effects")
	_requested_visible = visible
	visibility_changed.connect(_sync_burning)
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor.has_method("_set_island_fires_active"):
			set_intro_complete(ancestor.GAME_START)
			return
		ancestor = ancestor.get_parent()
	_sync_burning()


func set_intro_complete(complete: bool) -> void:
	if complete == _intro_complete:
		_sync_burning()
		return
	if not complete:
		_requested_visible = visible
	_intro_complete = complete
	visible = _requested_visible if complete else false
	_sync_burning()


func _sync_burning() -> void:
	if not is_instance_valid(particles) or not is_instance_valid(fire_audio):
		return
	# Quest scripts can still light/extinguish individual braziers through visibility.
	if not _intro_complete and visible:
		_requested_visible = true
		hide()
	var burning := _intro_complete and is_visible_in_tree()
	particles.emitting = burning
	if burning and not fire_audio.playing:
		fire_audio.play()
	elif not burning and fire_audio.playing:
		fire_audio.stop()
