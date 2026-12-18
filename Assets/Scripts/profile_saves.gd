extends RefCounted

const MAX_PROFILES := 4
const SAVE_VERSION := 1
const ISLAND_COUNT := 7

var directory: String

func _init(save_directory: String = "user://") -> void:
	directory = save_directory

func profile_path(profile_id: int) -> String:
	return directory.path_join("kalaya_profile_%d.json" % profile_id)

func has_profile(profile_id: int) -> bool:
	return _valid_profile_id(profile_id) and FileAccess.file_exists(profile_path(profile_id))

func read_profile(profile_id: int) -> Dictionary:
	if not _valid_profile_id(profile_id):
		return {}
	var data := _read_file(profile_path(profile_id))
	if int(data.get("profile_id", profile_id)) != profile_id:
		return {}
	return data

func write_profile(profile_id: int, data: Dictionary) -> bool:
	if not _valid_profile_id(profile_id) or not _valid_save(data):
		return false
	var stored_data := data.duplicate(true)
	stored_data["profile_id"] = profile_id
	var path := profile_path(profile_id)
	# Finish writing a temporary file before replacing the previous checkpoint.
	var temporary_path := path + ".tmp"
	var save_file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if not save_file:
		return false
	save_file.store_string(JSON.stringify(stored_data, "\t"))
	save_file.flush()
	var write_error := save_file.get_error()
	save_file.close()
	if write_error != OK:
		return false
	return DirAccess.rename_absolute(temporary_path, path) == OK

func migrate_legacy_save() -> bool:
	var legacy_path := directory.path_join("kalaya_save.json")
	if has_profile(1) or not FileAccess.file_exists(legacy_path):
		return true
	var legacy_data := _read_file(legacy_path)
	if legacy_data.is_empty():
		return false
	# Keep the original file as a backup; never replace an existing Profile 1.
	return write_profile(1, legacy_data)

func delete_profile(profile_id: int) -> bool:
	if not _valid_profile_id(profile_id):
		return false
	var paths := [profile_path(profile_id) + ".tmp"]
	if profile_id == 1:
		# Remove the old Profile 1 backup so migration cannot revive an erased game.
		paths.append(directory.path_join("kalaya_save.json"))
	paths.append(profile_path(profile_id))
	for path in paths:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			return false
	return true

func _read_file(path: String) -> Dictionary:
	var save_file := FileAccess.open(path, FileAccess.READ)
	if not save_file:
		return {}
	var parser := JSON.new()
	if parser.parse(save_file.get_as_text()) != OK:
		return {}
	var parsed: Variant = parser.data
	if not (parsed is Dictionary) or not _valid_save(parsed):
		return {}
	return parsed

func _valid_profile_id(profile_id: int) -> bool:
	return profile_id >= 1 and profile_id <= MAX_PROFILES

func _valid_save(data: Dictionary) -> bool:
	for key in ["version", "current_island", "player_level", "player_xp", "profile_id"]:
		if data.has(key) and typeof(data[key]) not in [TYPE_INT, TYPE_FLOAT]:
			return false
	if int(data.get("version", 0)) != SAVE_VERSION:
		return false
	var island_number := int(data.get("current_island", 0))
	if island_number < 1 or island_number > ISLAND_COUNT:
		return false
	if not (data.get("completed_quests", []) is Array):
		return false
	if data.has("current_quest") and not (data["current_quest"] is String):
		return false
	for quest_id in data.get("completed_quests", []):
		if not (quest_id is String):
			return false
	if data.has("rescue_records"):
		if not (data.rescue_records is Dictionary):
			return false
		for identity in data.rescue_records:
			if not (identity is String) or data.rescue_records[identity] not in ["pending", "saved", "lost"]:
				return false
	if data.get("final_ending", "") not in ["", "good", "bad"]:
		return false
	return true
