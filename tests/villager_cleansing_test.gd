extends SceneTree

const VILLAGER = preload("res://Scenes/Character/CorruptedVillager.tscn")
const FISHERMAN = preload("res://Scenes/Character/CorruptedFisherman.tscn")
const LOCALIZATION = preload("res://Assets/Scripts/localization.gd")

class Host extends Node3D:
	var language := "en"
	func localize(text: Variant) -> String:
		return LOCALIZATION.translate(text, language)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var host := Host.new()
	root.add_child(host)
	current_scene = host
	var fisherman := FISHERMAN.instantiate()
	var source_effect := fisherman.get_node("fade") as CPUParticles3D
	for language in ["en", "tl"]:
		host.language = language
		var villager := VILLAGER.instantiate() as Monster
		villager.isReady = false
		host.add_child(villager)
		var effect := villager.fade_particles
		assert(effect.scene_file_path == source_effect.scene_file_path)
		assert(effect.material_override == source_effect.material_override)
		assert(effect.amount == source_effect.amount and effect.lifetime == source_effect.lifetime)
		assert(effect.one_shot and not effect.emitting)
		var conversions := [0]
		villager.converted.connect(func(_saved): conversions[0] += 1)
		var corrupted_texture: Texture2D = villager.get_node("Skeleton3D/Boy").get_active_material(0).albedo_texture
		villager.TakeDamage(1000)
		assert(villager.is_cleansing and villager.is_dead and not villager.is_converted)
		assert(effect.emitting and not villager.get_node("Particle").emitting)
		assert(not villager.is_in_group("enemy"))
		assert(villager.get_node("Skeleton3D/Boy").get_active_material(0).albedo_texture == corrupted_texture)
		villager._die()
		villager.TakeDamage(1000)
		assert(conversions[0] == 0)
		for attempt in range(100):
			if villager.is_converted:
				break
			await create_timer(0.05).timeout
		assert(villager.is_converted and not villager.is_dead and not villager.is_cleansing)
		assert(conversions[0] == 1)
		assert(villager.get_node("damage").text == host.localize("Thank you Kalaya!"))
		assert(villager.get_node("damage").visible)
		villager.set_physics_process(false)
		assert_grounded_animations(villager)
		for mesh_name in ["Boy", "Girl"]:
			var normal: String = villager.NormalBoy if mesh_name == "Boy" else villager.NormalGirl
			assert(villager.get_node("Skeleton3D/" + mesh_name).get_active_material(0).albedo_texture.resource_path == normal)
		villager._die()
		assert(conversions[0] == 1)
		villager.queue_free()
		await process_frame
	# Restored checkpoint allies must use the same grounded walk and shrine poses.
	var restored := VILLAGER.instantiate() as Monster
	restored.isReady = false
	host.add_child(restored)
	restored.set_physics_process(false)
	restored.restore_as_ally(Vector3(2.0, 0.0, 0.0))
	restored._shrine_state(1.0 / 60.0)
	assert(restored.anim_tree.current_animation == "Idle", "Without walkable ground, a restored villager must not walk in place")
	assert_grounded_animations(restored)
	restored.queue_free()
	await process_frame
	# A checkpoint reload can remove a villager while its cleansing signal is pending.
	var interrupted := VILLAGER.instantiate() as Monster
	interrupted.isReady = false
	host.add_child(interrupted)
	interrupted.TakeDamage(1000)
	assert(interrupted.is_cleansing)
	interrupted.queue_free()
	await process_frame
	await create_timer(3.0).timeout
	fisherman.free()
	host.queue_free()
	await process_frame
	print("PASS: Villager cleansing, normal textures, grounded walk/idle/attack transitions, checkpoint allies, localized thanks, duplicate-hit protection, and cleanup")
	quit()

func assert_grounded_animations(villager: Monster) -> void:
	var skeleton := villager.get_node("Skeleton3D") as Skeleton3D
	var collider := villager.get_node("CollisionShape3D") as CollisionShape3D
	var capsule := collider.shape as CapsuleShape3D
	var floor_height := collider.position.y - capsule.height * 0.5
	# Test both directions: Normal_Walk has no hip-position track, so switching
	# from Idle used to retain its raised hips and lift the body off the floor.
	for animation_name in ["Normal_Walk", "Idle", "Normal_Walk", "Village_Attack", "Idle"]:
		villager._play_animation(animation_name, true)
		villager.anim_tree.advance(0.0)
		var animation := villager.anim_tree.get_animation(animation_name)
		for sample in range(12):
			villager.anim_tree.seek(animation.length * sample / 12.0, true)
			skeleton.force_update_all_bone_transforms()
			var foot_height := INF
			for bone_name in ["mixamorig_LeftFoot", "mixamorig_RightFoot", "mixamorig_LeftToeBase", "mixamorig_RightToeBase"]:
				var foot := skeleton.transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin
				foot_height = minf(foot_height, foot.y)
			assert(absf(foot_height - floor_height) < 0.15,
				"%s feet must stay near the collider floor (gap %.3f)" % [animation_name, foot_height - floor_height])
