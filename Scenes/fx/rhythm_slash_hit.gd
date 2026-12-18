extends Node3D
## A short metal-on-metal spark spray and bright contact flare.
var sparks: CPUParticles3D
var flare: MeshInstance3D
var flash: OmniLight3D
var _age := 0.0

func burst(outward: Vector3) -> void:
	add_to_group("rhythm_slash_hits")
	sparks = CPUParticles3D.new()
	sparks.name = "SwordClashSparks"
	sparks.amount = 30
	sparks.lifetime = 0.42
	sparks.lifetime_randomness = 0.35
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.local_coords = false
	sparks.direction = outward.normalized()
	sparks.spread = 85.0
	sparks.gravity = Vector3(0, -6.0, 0)
	sparks.initial_velocity_min = 2.6
	sparks.initial_velocity_max = 5.5
	sparks.damping_min = 1.0
	sparks.damping_max = 2.0
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.3
	sparks.particle_flag_align_y = true
	var needle := BoxMesh.new()
	needle.size = Vector3(0.018, 0.16, 0.018)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	material.emission_enabled = true
	material.emission = Color(1, 0.72, 0.25)
	material.emission_energy_multiplier = 8.0
	needle.material = material
	sparks.mesh = needle
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.18, 0.65, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 0.85, 0.4, 1), Color(1, 0.4, 0.08, 0.7), Color(0.9, 0.2, 0.02, 0)])
	sparks.color_ramp = fade
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	sparks.restart()
	flare = MeshInstance3D.new()
	flare.name = "ContactFlare"
	var core := SphereMesh.new()
	core.radius = 0.09
	core.height = 0.18
	core.radial_segments = 8
	core.rings = 4
	flare.mesh = core
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.emission_enabled = true
	white.emission = Color(0.8, 0.95, 1)
	white.emission_energy_multiplier = 12.0
	flare.material_override = white
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flare)
	flash = OmniLight3D.new()
	flash.name = "HitFlash"
	flash.light_color = Color(1, 0.88, 0.6)
	flash.light_energy = 6.0
	flash.omni_range = 3.0
	add_child(flash)

func _process(delta: float) -> void:
	_age += delta
	if is_instance_valid(flare):
		flare.scale = Vector3.ONE * lerpf(0.7, 2.0, clampf(_age / 0.12, 0, 1))
		flare.transparency = clampf(_age / 0.16, 0.0, 1.0)
		flash.light_energy = 6.0 * pow(maxf(0, 1.0 - _age / 0.16), 2)
	if _age >= 0.75:
		queue_free()
