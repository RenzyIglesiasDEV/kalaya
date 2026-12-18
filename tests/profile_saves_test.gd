extends SceneTree

const PROFILE_SAVES = preload("res://Assets/Scripts/profile_saves.gd")

func _initialize() -> void:
	run.call_deferred()

func checkpoint(island: int, level: int = 1) -> Dictionary:
	var quests := ["find_elder", "find_book", "find_pages", "help_fishermen", "ancestral_land", "waves_of_undead"]
	return {
		"version": 1,
		"current_island": island,
		"current_quest": quests[island - 1],
		"completed_quests": quests.slice(0, island - 1),
		"player_level": level,
		"player_xp": level * 20,
	}

func run() -> void:
	var directory := "res://.godot/profile_saves_test_%d" % Time.get_ticks_usec()
	assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
	var saves = PROFILE_SAVES.new(directory)
	assert(saves.migrate_legacy_save())
	for profile_id in range(1, 5):
		assert(not saves.has_profile(profile_id))
		assert(saves.read_profile(profile_id).is_empty())
		assert(saves.write_profile(profile_id, checkpoint(profile_id + 1, profile_id)))
	for profile_id in range(1, 5):
		var data: Dictionary = saves.read_profile(profile_id)
		assert(int(data.profile_id) == profile_id)
		assert(int(data.current_island) == profile_id + 1)
		assert(int(data.player_level) == profile_id)
		assert(not FileAccess.file_exists(saves.profile_path(profile_id) + ".tmp"))

	# Replacing one slot must leave all other checkpoints intact, including on disk.
	assert(saves.write_profile(2, checkpoint(1)))
	var reopened = PROFILE_SAVES.new(directory)
	assert(int(reopened.read_profile(2).current_island) == 1)
	assert(reopened.read_profile(2).completed_quests.is_empty())
	assert(int(reopened.read_profile(1).current_island) == 2)
	assert(int(reopened.read_profile(3).current_island) == 4)
	assert(int(reopened.read_profile(4).current_island) == 5)
	assert(not saves.write_profile(0, checkpoint(1)))
	assert(not saves.write_profile(5, checkpoint(1)))
	assert(saves.read_profile(0).is_empty())
	assert(not saves.write_profile(1, {"version": 100}))
	var malformed := checkpoint(2)
	malformed["player_level"] = []
	assert(not saves.write_profile(1, malformed))
	assert(int(saves.read_profile(1).current_island) == 2)

	# The original single save migrates only when Profile 1 does not exist.
	var legacy_path := directory.path_join("kalaya_save.json")
	var legacy := FileAccess.open(legacy_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify(checkpoint(3, 8)))
	legacy.close()
	assert(saves.migrate_legacy_save())
	assert(int(saves.read_profile(1).current_island) == 2)
	assert(DirAccess.remove_absolute(saves.profile_path(1)) == OK)
	assert(saves.migrate_legacy_save())
	assert(int(saves.read_profile(1).current_island) == 3)
	assert(int(saves.read_profile(1).player_level) == 8)
	assert(FileAccess.file_exists(legacy_path), "Keep the legacy save as a backup")

	# Corrupt or unsupported files stay occupied and cannot be mistaken for empty slots.
	var corrupt := FileAccess.open(saves.profile_path(4), FileAccess.WRITE)
	corrupt.store_string("broken json")
	corrupt.close()
	assert(saves.has_profile(4) and saves.read_profile(4).is_empty())
	assert(saves.migrate_legacy_save())
	assert(DirAccess.remove_absolute(saves.profile_path(1)) == OK)
	legacy = FileAccess.open(legacy_path, FileAccess.WRITE)
	legacy.store_string("broken legacy json")
	legacy.close()
	assert(not saves.migrate_legacy_save())
	assert(not saves.has_profile(1))
	legacy = FileAccess.open(legacy_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify(checkpoint(3, 8)))
	legacy.close()
	assert(saves.migrate_legacy_save())
	var other_profile: Dictionary = saves.read_profile(3)
	assert(saves.delete_profile(1))
	assert(not saves.has_profile(1) and not FileAccess.file_exists(legacy_path))
	assert(saves.migrate_legacy_save() and not saves.has_profile(1), "Erased Profile 1 must not return through legacy migration")
	assert(saves.read_profile(3) == other_profile)
	assert(saves.delete_profile(2))
	assert(not saves.has_profile(2) and saves.has_profile(3) and saves.has_profile(4))
	assert(not saves.delete_profile(0) and not saves.delete_profile(5))
	var unavailable = PROFILE_SAVES.new(directory.path_join("missing_directory"))
	assert(not unavailable.write_profile(1, checkpoint(1)))

	for filename in DirAccess.get_files_at(directory):
		assert(DirAccess.remove_absolute(directory.path_join(filename)) == OK)
	assert(DirAccess.remove_absolute(directory) == OK)
	print("PASS: Four isolated profiles, checkpoint replacement, legacy migration, validation, and write failures")
	quit()
