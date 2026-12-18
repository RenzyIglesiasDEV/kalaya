extends "res://tests/profile_menu_test.gd"

class RescueVillager extends Node3D:
	signal converted(villager: Node3D)
	var isReady := true
	var is_dead := false

class RescueWave extends Node3D:
	var lost_count := 0
	func on_villager_lost(_villager: Node3D) -> void:
		lost_count += 1

func run() -> void:
	var directory := "res://.godot/rescue_progress_test_%d" % Time.get_ticks_usec()
	assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
	var island := fixture(directory)
	island.GAME_START = true
	island.active_profile_id = 1
	var wave := attach(island.get_node("Island_6"), RescueWave.new(), "monsters") as RescueWave
	var saved := attach(wave, RescueVillager.new(), "SavedVillager") as RescueVillager
	var lost := attach(wave, RescueVillager.new(), "LostVillager") as RescueVillager
	var inactive := attach(wave, RescueVillager.new(), "InactiveVillager") as RescueVillager
	inactive.isReady = false
	for villager in [saved, lost, inactive]:
		island.register_rescue_candidate(villager)
		island.register_rescue_candidate(villager)
	assert(island.rescue_records.size() == 3 and island._rescue_candidates.size() == 3)
	saved.converted.emit(saved)
	saved.global_position.y = -8.0
	lost.global_position.y = -8.0
	inactive.global_position.y = -8.0
	island._update_rescue_hazards(0.6)
	await process_frame
	var summary := island.get_rescue_summary()
	assert(summary.saved == 1 and summary.lost == 1 and summary.total == 3)
	assert(is_equal_approx(summary.ratio, 1.0 / 3.0))
	assert(is_instance_valid(saved) and is_instance_valid(inactive))
	assert(wave.lost_count == 1 and island.get_island_6_saved_count() == 1)
	island._update_rescue_hazards(0.6)
	assert(wave.lost_count == 1, "A lost villager must only be counted once")
	var persisted := island.profile_saves.read_profile(1)
	assert(persisted.rescue_records == island.rescue_records)
	island.queue_free()
	await process_frame
	# New records survive reload, including losses and still-pending objectives.
	island = fixture(directory)
	island.rescue_records["Island_1/ExistingVillager"] = "pending"
	island.pending_load_data = persisted
	island.loading_saved_game = true
	island._restore_loaded_game()
	assert(island.rescue_records["Island_6/monsters/SavedVillager"] == "saved")
	assert(island.rescue_records["Island_6/monsters/LostVillager"] == "lost")
	island.queue_free()
	await process_frame
	# Earlier saves had no rescue ledger and required all objectives to be restored.
	island = fixture(directory)
	island.rescue_records["Island_1/OldVillager"] = "pending"
	island.rescue_records["Island_5/OldVillager"] = "pending"
	island.pending_load_data = {
		"version": 1,
		"current_island": 6,
		"completed_quests": island.ISLAND_MISSION_IDS.slice(0, 6),
		"player_level": 8,
	}
	island.loading_saved_game = true
	island._restore_loaded_game()
	await process_frame
	assert(island.rescue_records["Island_1/OldVillager"] == "saved")
	assert(island.rescue_records["Island_5/OldVillager"] == "saved")
	assert(island.get_island_6_saved_count() == 12)
	assert(is_equal_approx(island.get_rescue_summary().ratio, 1.0))
	assert(island.final_encounter_started and island._get_checkpoint_island() == 6)
	island.queue_free()
	await process_frame
	assert(DirAccess.remove_absolute(directory.path_join("kalaya_profile_1.json")) == OK)
	assert(DirAccess.remove_absolute(directory) == OK)
	print("PASS: Rescue signals persist; hazard losses count once; saved and inactive villagers remain safe; legacy Island 6 saves resume the final encounter with their community.")
	quit()
