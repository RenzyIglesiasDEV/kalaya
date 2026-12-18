extends Control
## Keeps active-quest enemies visible through a 2D edge-of-screen locator.

const QUEST_ISLANDS := {
	"find_book": "Island_2",
	"find_pages": "Island_3",
	"help_fishermen": "Island_4",
	"ancestral_land": "Island_5",
	"waves_of_undead": "Island_6",
}
const MISSION_TARGETS := {
	"find_elder": "Island_1/Island_1_Target",
	"find_book": "Island_2/Island_2_Target",
	"find_pages": "Island_3/Island_3_Target",
	"help_fishermen": "Island_4/Island_4_Target",
	"ancestral_land": "Island_5/Island_5_Target",
	"waves_of_undead": "Island_6/Island_6_Target",
}
const MISSION_ORDER := [
	"find_elder",
	"find_book",
	"find_pages",
	"help_fishermen",
	"ancestral_land",
	"waves_of_undead",
]
const EDGE_MARGIN := 42.0
const MARKER_SIZE := Vector2(15, 15)
const MISSION_MARKER_SIZE := Vector2(24, 24)
const MISSION_REACHED_DISTANCE := 6.0

var markers: Dictionary = {}
var mission_marker: Control
var reached_mission_targets: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	var island := get_tree().current_scene
	if not island or not "active_quests" in island:
		_hide_mission_marker()
		_clear_markers()
		return
	var camera := get_viewport().get_camera_3d()
	_update_mission_marker(island, camera)
	var island_name := _get_active_island_name(island.active_quests)
	if island_name.is_empty() or not camera:
		_clear_markers()
		return

	var live_ids: Dictionary = {}
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not _is_trackable_enemy(enemy, island_name):
			continue
		var id := enemy.get_instance_id()
		live_ids[id] = true
		var marker: Control = markers.get(id)
		if not is_instance_valid(marker):
			marker = _create_marker()
			markers[id] = marker
		_update_marker(marker, camera, enemy.global_position)

	for id in markers.keys():
		if not live_ids.has(id):
			var old_marker: Control = markers[id]
			if is_instance_valid(old_marker):
				old_marker.queue_free()
			markers.erase(id)

func _get_active_island_name(active_quests: Array) -> String:
	for quest_id in active_quests:
		if QUEST_ISLANDS.has(quest_id):
			return QUEST_ISLANDS[quest_id]
	return ""

func _is_trackable_enemy(enemy: Node, island_name: String) -> bool:
	if not is_instance_valid(enemy) or not enemy is Node3D:
		return false
	if "isReady" in enemy and not enemy.isReady:
		return false
	if enemy.get("is_dead") == true or enemy.get("is_converted") == true or enemy.get("is_freed") == true:
		return false
	var ancestor: Node = enemy
	while ancestor:
		if ancestor.name == island_name:
			return true
		ancestor = ancestor.get_parent()
	return false

func _create_marker() -> Control:
	var marker := Panel.new()
	marker.size = MARKER_SIZE
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var circle := StyleBoxFlat.new()
	circle.bg_color = Color(0.78, 0.06, 0.09, 0.94)
	circle.border_width_left = 2
	circle.border_width_top = 2
	circle.border_width_right = 2
	circle.border_width_bottom = 2
	circle.border_color = Color(1.0, 0.72, 0.68, 1.0)
	circle.set_corner_radius_all(8)
	circle.shadow_color = Color(0.1, 0.0, 0.0, 0.8)
	circle.shadow_size = 4
	marker.add_theme_stylebox_override("panel", circle)

	add_child(marker)
	return marker

func _update_mission_marker(island: Node, camera: Camera3D) -> void:
	if not camera or ("GAME_START" in island and not island.GAME_START):
		_hide_mission_marker()
		return
	var mission_id := _get_navigation_mission_id(island)
	if mission_id.is_empty() or reached_mission_targets.has(mission_id):
		_hide_mission_marker()
		return
	var target := island.get_node_or_null(MISSION_TARGETS[mission_id]) as Marker3D
	var player := island.get_node_or_null("Characters/Kalaya") as Node3D
	if not target or not player:
		_hide_mission_marker()
		return
	if player.global_position.distance_to(target.global_position) <= MISSION_REACHED_DISTANCE:
		reached_mission_targets[mission_id] = true
		_hide_mission_marker()
		return
	if not is_instance_valid(mission_marker):
		mission_marker = _create_mission_marker()
	mission_marker.show()
	_update_marker(mission_marker, camera, target.global_position)

func _get_active_mission_id(active_quests: Array) -> String:
	for mission_id in MISSION_ORDER:
		if mission_id in active_quests:
			return mission_id
	return ""

func _get_navigation_mission_id(island: Node) -> String:
	var active_mission_id := _get_active_mission_id(island.active_quests)
	if not active_mission_id.is_empty():
		return active_mission_id
	# Island 6 starts its quest only after Kalaya enters its Area3D. Keep the
	# destination marker active during the trip from the completed fifth island.
	if (
		"completed_quests" in island
		and "ancestral_land" in island.completed_quests
		and "waves_of_undead" not in island.completed_quests
	):
		return "waves_of_undead"
	return ""

func _create_mission_marker() -> Control:
	var marker := Panel.new()
	marker.size = MISSION_MARKER_SIZE
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.z_index = 20
	var circle := StyleBoxFlat.new()
	circle.bg_color = Color(0.08, 0.68, 0.24, 0.96)
	circle.border_width_left = 2
	circle.border_width_top = 2
	circle.border_width_right = 2
	circle.border_width_bottom = 2
	circle.border_color = Color(0.72, 1.0, 0.76, 1.0)
	circle.set_corner_radius_all(12)
	circle.shadow_color = Color(0.0, 0.12, 0.03, 0.8)
	circle.shadow_size = 4
	marker.add_theme_stylebox_override("panel", circle)

	var symbol := Label.new()
	symbol.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	symbol.text = "!"
	symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	symbol.add_theme_font_size_override("font_size", 16)
	symbol.add_theme_color_override("font_color", Color.WHITE)
	symbol.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	symbol.add_theme_constant_override("shadow_outline_size", 2)
	marker.add_child(symbol)
	add_child(marker)
	return marker

func _hide_mission_marker() -> void:
	if is_instance_valid(mission_marker):
		mission_marker.hide()

func _update_marker(marker: Control, camera: Camera3D, target_position: Vector3) -> void:
	var screen_size := get_viewport_rect().size
	var center := screen_size * 0.5
	var projected := camera.unproject_position(target_position)
	var direction := projected - center
	if camera.is_position_behind(target_position):
		direction = -direction
	if direction.length_squared() < 0.001:
		direction = Vector2.UP

	var safe_rect := Rect2(Vector2.ONE * EDGE_MARGIN, screen_size - Vector2.ONE * EDGE_MARGIN * 2.0)
	var is_on_screen := safe_rect.has_point(projected) and not camera.is_position_behind(target_position)
	var marker_center := projected if is_on_screen else _clamp_to_edge(center, direction, safe_rect)
	marker.position = marker_center - marker.size * 0.5

func _clamp_to_edge(center: Vector2, direction: Vector2, rect: Rect2) -> Vector2:
	var normalized := direction.normalized()
	var x_scale := (rect.size.x * 0.5) / maxf(absf(normalized.x), 0.001)
	var y_scale := (rect.size.y * 0.5) / maxf(absf(normalized.y), 0.001)
	return center + normalized * minf(x_scale, y_scale)

func _clear_markers() -> void:
	for marker in markers.values():
		if is_instance_valid(marker):
			marker.queue_free()
	markers.clear()
