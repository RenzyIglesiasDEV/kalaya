extends Camera3D

@export var mouse_sensitivity: float = 0.002
@export var base_speed: float = 5.0
@export var sprint_multiplier: float = 2.0

var pitch: float = 0.0
var yaw: float = 0.0

func _ready() -> void:
	# Capture the mouse cursor so it doesn't leave the game window
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	
	# Initialize rotation based on the camera's starting orientation in the editor
	var current_rotation = rotation
	pitch = current_rotation.x
	yaw = current_rotation.y

func _input(event: InputEvent) -> void:
	if not current:
		return
	# Handle mouse movement for looking around
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * mouse_sensitivity
		pitch -= event.relative.y * mouse_sensitivity
		
		# Clamp the pitch so you can't flip upside down (breaks the camera neck)
		pitch = clamp(pitch, -PI/2, PI/2)
		
		rotation.x = pitch
		rotation.y = yaw

	# Press 'Escape' to free the mouse cursor, or click back in to capture it
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			
	if event is InputEventMouseButton and event.pressed and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _process(delta: float) -> void:
	if not current:
		return
	# Only allow movement if the mouse is captured
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return

	var input_dir := Vector3.ZERO
	
	# Using direct key checks so you don't have to manually set up an Input Map in Project Settings
	if Input.is_key_pressed(KEY_W): input_dir.z -= 1
	if Input.is_key_pressed(KEY_S): input_dir.z += 1
	if Input.is_key_pressed(KEY_A): input_dir.x -= 1
	if Input.is_key_pressed(KEY_D): input_dir.x += 1
	
	# Optional: E/Q to fly directly up and down
	if Input.is_key_pressed(KEY_E): input_dir.y += 1
	if Input.is_key_pressed(KEY_Q): input_dir.y -= 1

	# Normalize the vector so moving diagonally isn't artificially faster
	if input_dir.length() > 0:
		input_dir = input_dir.normalized()
	
	# Hold Shift to move faster
	var current_speed = base_speed
	if Input.is_key_pressed(KEY_SHIFT):
		current_speed *= sprint_multiplier

	# Move the camera relative to where it is currently looking
	translate(input_dir * current_speed * delta)
