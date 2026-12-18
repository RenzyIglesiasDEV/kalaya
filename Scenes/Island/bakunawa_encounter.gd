extends Node3D
## The seventh chapter reuses Island 6 and its restored community.

enum State { DORMANT, ARRIVAL, WINDUP, LUNGE, RECOVER, SWALLOW, STAGGER, FINISHER, ENDING, CREDITS, COMPLETE }
const QUEST_ID := "the_bakunawa"
const VILLAGER = preload("res://Scenes/Character/CorruptedVillager.tscn")
const BOSS_HUD = preload("res://Scenes/Island/bakunawa_hud.gd")
const RHYTHM = preload("res://Scenes/Island/bakunawa_rhythm.gd")
const ENDING_SCREEN = preload("res://Scenes/Island/bakunawa_ending.gd")
const ENDING_CINEMATIC = preload("res://Scenes/Island/bakunawa_cinematic.gd")
const CREDITS_SCREEN = preload("res://Scenes/Island/bakunawa_credits.gd")
const LUNGE_IMPACT = preload("res://Scenes/fx/bakunawa_lunge_impact.gd")
const SLASH_HIT = preload("res://Scenes/fx/rhythm_slash_hit.gd")
const OCEAN_SPLASH = preload("res://Scenes/fx/BakunawaSplash.tscn")

@export var max_hp: float = 1000.0
@export var stagger_duration: float = 18.0
@export var good_ending_threshold: float = 0.8
@export var boss_music: AudioStream
@export var gong_sound: AudioStream
@export var lunge_sound: AudioStream = preload("res://Assets/Audio/dragon_upward.mp3")
@export var floating_roar_sound: AudioStream = preload("res://Assets/Audio/bakunawaroars.mp3")
@export var lunge_hit_sound: AudioStream = preload("res://Assets/Audio/lungehit.mp3")
@export var community_song: AudioStream = preload("res://Assets/Audio/finalsong.mp3")
@export var victory_sound: AudioStream = preload("res://Assets/Audio/game_finish.mp3")
@export var final_slash_sound: AudioStream = preload("res://Assets/Audio/final_slash.mp3")
@export var ending_story_music: AudioStream = preload("res://Assets/Audio/Story.mp3")
@export var credits_music: AudioStream = preload("res://Assets/Audio/credits.mp3")

@export_group("Rhythm Timing")
## Each target can be clicked anytime within this limit unless strict timing is enabled.
@export_range(0.25, 30.0, 0.05) var rhythm_target_seconds: float = 10.0
## Require clicks near the end of the shrinking ring instead of anywhere before timeout.
@export var rhythm_require_on_beat: bool = false
@export_range(0.05, 2.0, 0.01) var rhythm_hit_window: float = 0.22

@export_group("Killing Slash")
@export_range(0.05, 1.0, 0.01) var killing_slash_time_scale: float = 0.22

var state: State = State.DORMANT
var hp: float = 1000.0
var noise: float = 0.0
var ending: String = ""
var _clock: float = 0.0
var _duration: float = 0.0
var _lunges: int = 0
var _community_ready: bool = false
var _ally_count: int = 0
var _hit_this_lunge: bool = false
var _hit_this_stagger: bool = false
var _gong_cooldown: float = 0.0
var _water_fall_time: float = 0.0
var _roar_wait: float = 0.8
var _lunge_impacted := false
var _lunge_impact_position := Vector3.ZERO
var _impact_strength := 0.0
var _impact_material: ShaderMaterial
var _rumble_fade: Tween
var _rhythm: Control
var _rhythm_started := false
var _rhythm_success := false
var _finisher_released := false
var _finisher_from := Vector3.ZERO
var _finisher_to := Vector3.ZERO
var _finisher_dash := false
var _lethal_finisher := false
var _slow_motion_owned := false
var _previous_time_scale := 1.0
var _death_water_y := 0.0
var _death_splash_started := false
var _afterimage_clock := 0.0
var _retaliation_pending := false
var _retaliation_active := false
var _retaliation_lunges_left := 0
var _forward := Vector3.FORWARD
var _side := Vector3.RIGHT
var _center := Vector3.ZERO
var _safe_ground := Vector3.ZERO
var _lunge_start := Vector3.ZERO
var _lunge_end := Vector3.ZERO
var _stagger_goal := Vector3.ZERO
var _moon_transforms: Array[Transform3D] = []
var _gong_positions: Array[Vector3] = []
var _ending_time: float = 0.0
var _ending_revealed: bool = false
var _hud: CanvasLayer
var _panel: PanelContainer
var _health_bar: ProgressBar
var _noise_bar: Control
var _hint: Label
var _phase_label: Label
var _restoration_label: Label
var _noise_label: Label
var _rally_button: Button
var _end_panel: Control
var _ending_layer: CanvasLayer
var _ending_cinematic: Node3D
var _credits_layer: CanvasLayer
var _story_audio: AudioStreamPlayer
var _credits_audio: AudioStreamPlayer
var _ending_music_fade: Tween
var _danger_ring: MeshInstance3D
var _gong_audio: AudioStreamPlayer

@onready var _main = get_parent()
@onready var _player = get_node("../Characters/Kalaya")
@onready var _dragon = get_node("../Characters/Bakunawa")
@onready var _island = get_node("../Island_6")
@onready var _moon := get_node("../MOONS/Moon_7") as Node3D
@onready var _weakpoint = $ThroatWeakpoint


func _ready() -> void:
	for i in range(1, 8):
		_moon_transforms.append(get_node("../MOONS/Moon_%d" % i).transform)
	_weakpoint.encounter = self
	_weakpoint.set_exposed(false)
	_build_hud()
	_build_danger_ring()
	_build_impact_overlay()
	$LungeRoar.stream = lunge_sound
	$FloatingRoar.stream = floating_roar_sound
	$LungeHit.stream = lunge_hit_sound
	$Victory.stream = victory_sound
	$FinalSlash.stream = final_slash_sound
	if community_song != null:
		$CommunitySong.stream = community_song.duplicate()
		if $CommunitySong.stream is AudioStreamMP3 or $CommunitySong.stream is AudioStreamOggVorbis:
			$CommunitySong.stream.loop = true
	$CommunitySong.finished.connect(_resume_community_song)
	_gong_audio = AudioStreamPlayer.new()
	add_child(_gong_audio)
	_story_audio = _make_ending_audio("EndingStory", ending_story_music)
	_credits_audio = _make_ending_audio("CreditsMusic", credits_music)
	set_physics_process(false)
	set_process(false)


func begin_encounter() -> void:
	if state != State.DORMANT:
		return
	_place_arena()
	_main.final_ending = ""
	_main.add_quest(QUEST_ID, "Defeat Bakunawa")
	_main.ShowIslandMission("Bakunawa is trying to eat the last moon!")
	_main.quest_ui_label.hide()
	_main._save_game_data()
	_start_combat_music()
	_main.get_node("Screen/CanvasLayer/Screen/GameUI/Moons").hide()
	_player.encounter_camera_offset = Vector3(0, 2.0, 3.0)
	if not _player.moon_dash_unlocked:
		_player.UnlockMoonDash(false)
	_player.Mana = _player.MAX_MANA
	_player._refresh_stat_hud()
	_player.get_node("Camera").make_current()
	_dragon.activate_for_intro()
	_dragon.stop_intro_flight()
	_dragon.head_target.global_position = _center + _forward * 12.0 + Vector3.UP * 15.0
	_dragon.body_follower._initialize_chain()
	for stone in $FloatingStones.get_children():
		stone.set_active(true)
	hp = max_hp
	_health_bar.max_value = max_hp
	_panel.hide()
	if boss_music != null:
		$BossMusic.stream = boss_music
	if $BossMusic.stream != null:
		$BossMusic.play()
	set_process(true)
	set_physics_process(true)
	_enter(State.ARRIVAL, 3.0)


func _place_arena() -> void:
	var origin: Vector3 = _island.get_node("Shrine").global_position
	_forward = Vector3(_moon.global_position.x - origin.x, 0, _moon.global_position.z - origin.z).normalized()
	_side = _forward.cross(Vector3.UP).normalized()
	var shore := _ground_position(origin)
	if not shore.is_finite():
		shore = origin
	for distance in range(1, 36):
		var sample := _ground_position(origin + _forward * distance)
		if not sample.is_finite():
			break
		shore = sample
	_safe_ground = _ground_position(origin)
	if not _safe_ground.is_finite():
		_safe_ground = origin
	global_transform = Transform3D(Basis.looking_at(_forward, Vector3.UP), shore + _forward * 0.9 + Vector3.UP * 0.12)
	_center = global_position + _forward * 12.0


func _ground_position(position_world: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(position_world + Vector3.UP * 80.0, position_world + Vector3.DOWN * 80.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider != _island.get_node("Island_3/StaticBody3D"):
		return Vector3.INF
	return hit.position + Vector3.UP * 0.05


func _enter(next: State, duration: float) -> void:
	if state == State.STAGGER and next != State.FINISHER:
		_rhythm.cancel()
		_player.encounter_input_locked = false
	state = next
	_clock = 0.0
	_duration = duration
	_weakpoint.set_exposed(false)
	_danger_ring.hide()
	match state:
		State.ARRIVAL:
			show_hint("The scales cannot be pierced. Use Moon Dash to avoid the lunges!")
		State.WINDUP:
			_main.HideMission()
			_hud.set_fight_visible(true)
			_lunge_start = _dragon.head_target.global_position
			var target: Vector3 = _player.global_position
			_lunge_impact_position = target
			var ground_ray := PhysicsRayQueryParameters3D.create(target + Vector3.UP, target + Vector3.DOWN * 5.0, 1)
			var ground_hit := get_world_3d().direct_space_state.intersect_ray(ground_ray)
			if not ground_hit.is_empty():
				_lunge_impact_position = ground_hit.position
			var direction := (target - _lunge_start).normalized()
			_lunge_end = target + Vector3.UP * 0.75 + direction * 5.0
			_danger_ring.global_position = target + Vector3.UP * 0.08
			_danger_ring.show()
			_hit_this_lunge = false
			show_hint("Bakunawa is lunging! Moon Dash out of the marked area!")
		State.LUNGE:
			_lunge_impacted = false
			$FloatingRoar.stop()
			$LungeRoar.pitch_scale = randf_range(0.88, 0.96)
			$LungeRoar.play()
			_player.trigger_encounter_shake(0.9, 0.09)
		State.SWALLOW:
			noise = 0.0
			_gather_community()
			show_hint("Build the Noise Bar! The community is protecting the last moon.")
		State.STAGGER:
			_retaliation_pending = false
			_retaliation_active = false
			_hit_this_stagger = false
			_rhythm_started = false
			_rhythm_success = false
			_roar_wait = minf(_roar_wait, 0.4)
			_stagger_goal = $FloatingStones/StrikeStone.global_position + _forward * 0.6 + Vector3.UP * 1.35
			show_hint("Cross the stones and approach the glowing throat to follow the gong rhythm!")
			_player._play_hit_camera_shake()
	_hud.set_phase(_community_ready, state in [State.STAGGER, State.FINISHER])
	if state in [State.SWALLOW, State.STAGGER, State.FINISHER]:
		if not $CommunitySong.playing and $CommunitySong.stream != null:
			$CommunitySong.play()
	else:
		$CommunitySong.stop()
	_phase_label.text = _t("The Rhythm of the Kulintang") if _community_ready else _t("The Abyssal Serpent")


func _physics_process(delta: float) -> void:
	if state == State.CREDITS:
		_update_credits(delta)
		return
	if state == State.ENDING:
		_update_ending(delta)
		return
	if state in [State.DORMANT, State.COMPLETE] or _player.is_dead:
		return
	_clock += delta
	_gong_cooldown = maxf(0.0, _gong_cooldown - delta)
	var goal: Vector3 = _dragon.head_target.global_position
	match state:
		State.ARRIVAL, State.RECOVER:
			goal = _center + _side * sin(_clock * 0.8) * 12.0 + _forward * 8.0 + Vector3.UP * (11.0 + sin(_clock) * 2.0)
			_move_head(goal, delta, 2.0)
			if _clock >= _duration:
				if _retaliation_active:
					if _retaliation_lunges_left <= 0:
						_enter(State.STAGGER, stagger_duration)
					else:
						_enter(State.WINDUP, 1.65)
				else:
					_enter(State.SWALLOW, 24.0) if _lunges >= 3 else _enter(State.WINDUP, 1.65)
		State.WINDUP:
			_danger_ring.scale = Vector3.ONE * (1.0 + sin(_clock * 15.0) * 0.12)
			if _clock >= _duration:
				_lunge_start = _dragon.head_target.global_position
				_enter(State.LUNGE, 0.9)
		State.LUNGE:
			var amount := smoothstep(0.0, 1.0, _clock / _duration)
			_dragon.head_target.global_position = _lunge_start.lerp(_lunge_end, amount)
			if not _lunge_impacted and (_dragon.head_target.global_position.distance_to(_lunge_impact_position) < 3.0 or _clock >= _duration * 0.82):
				_trigger_lunge_impact()
			if not _hit_this_lunge and _dragon.head_target.global_position.distance_to(_player.global_position + Vector3.UP * 0.7) < 2.0:
				_hit_this_lunge = true
				if not _player.is_dashing:
					_player.TakeDamage(22, _dragon)
			if _clock >= _duration:
				_lunges += 1
				if _retaliation_active:
					_retaliation_lunges_left -= 1
				_enter(State.RECOVER, 2.5)
		State.SWALLOW:
			var angle := _clock * 0.5
			goal = _moon.global_position + _side * cos(angle) * 12.0 + _forward * sin(angle) * 12.0 + Vector3.DOWN * 5.0
			_move_head(goal, delta, 1.4)
			noise = minf(100.0, noise + clampf(4.0 + _ally_count * 0.4, 4.0, 12.0) * delta)
			if noise >= 100.0:
				if _retaliation_pending:
					_retaliation_pending = false
					_retaliation_active = true
					_retaliation_lunges_left = randi_range(1, 3)
					_enter(State.WINDUP, 1.65)
					show_hint("Resonance is full! Dodge Bakunawa's counterattack before the next opening!")
				else:
					_enter(State.STAGGER, stagger_duration)
			elif _clock >= _duration:
				show_hint("Too quiet! Strike a shrine gong to strengthen the community.")
				_enter(State.WINDUP, 1.65)
		State.STAGGER:
			# A slow shoreward slide levels the neck after the dive, keeping the
			# anatomical throat inside sword reach of the final platform.
			var slide := minf(maxf(_clock - 1.0, 0.0) * 0.15, 1.3)
			_move_head(_stagger_goal - _forward * slide, delta, 4.5)
			if _dragon.body_follower._points.size() > 1:
				# Place the glow on the exposed underside of the neck, outside the mesh.
				_weakpoint.global_position = _dragon.body_follower._points[0].lerp(_dragon.body_follower._points[1], 0.3) - _forward * 0.9 + Vector3.DOWN * 0.65
			_weakpoint.set_exposed(_clock > 1.0)
			if not _rhythm_started and _weakpoint.exposed and _player.is_on_floor() and _player.global_position.distance_to(_weakpoint.global_position) < 5.0:
				_start_rhythm()
			if _clock >= _duration and not _rhythm.active:
				_on_rhythm_missed()
		State.FINISHER:
			_update_finisher(delta)
	# Falls return Kalaya to the shore with a penalty; they never strand the fight.
	_water_fall_time = _water_fall_time + delta if _player.is_swimming and not _player.is_on_floor() else 0.0
	if _player.global_position.y < _safe_ground.y - 3.0 or _water_fall_time >= 1.0:
		_water_fall_time = 0.0
		_player.global_position = _safe_ground + Vector3.UP * 0.5
		_player.velocity = Vector3.ZERO
		_player.unSwim()
		_player.TakeDamage(10)


func _move_head(goal: Vector3, delta: float, response: float) -> void:
	_dragon.head_target.global_position = _dragon.head_target.global_position.lerp(goal, 1.0 - exp(-response * delta))


func _start_rhythm() -> void:
	_rhythm_started = true
	_player.encounter_input_locked = true
	_player.velocity.x = 0.0
	_player.velocity.z = 0.0
	_hud.hint_panel.hide()
	_hud.community_panel.hide()
	_hud.noise_panel.hide()
	_rhythm.start_round(rhythm_target_seconds, rhythm_require_on_beat, rhythm_hit_window)


func _on_rhythm_missed() -> void:
	_player.encounter_input_locked = false
	_retaliation_pending = true
	_enter(State.SWALLOW, 24.0)
	show_hint("Missed the beat! The community must build the noise again.")


func _on_rhythm_completed() -> void:
	if state != State.STAGGER or _player.is_dead:
		return
	_rhythm_success = true
	_lethal_finisher = hp <= max_hp * 0.25 + 0.001
	_finisher_released = false
	_finisher_from = _player.global_position
	_finisher_to = $FloatingStones/StrikeStone.global_position + Vector3.UP * 0.5
	_finisher_dash = _player.global_position.distance_to(_weakpoint.global_position) > 2.5
	_afterimage_clock = 0.0
	_enter(State.FINISHER, 0.78)
	_weakpoint.set_exposed(true)
	_player.encounter_dash_active = true
	_player.is_dashing = _finisher_dash
	_player.unSwim()
	show_hint("Perfect rhythm! Moonblade strike!")


func _update_finisher(delta: float) -> void:
	if _clock < 0.55:
		if _finisher_dash:
			var amount := smoothstep(0.0, 1.0, _clock / 0.55)
			_player.global_position = _finisher_from.lerp(_finisher_to, amount) + Vector3.UP * sin(amount * PI) * 0.7
			_afterimage_clock -= delta
			if _afterimage_clock <= 0.0 and _player.dash_afterimage_enabled:
				_afterimage_clock = 0.09
				_player._create_dash_afterimage()
	elif not _finisher_released:
		_finisher_released = true
		if _finisher_dash:
			_player.global_position = _finisher_to
		_player.is_dashing = false
		_player.velocity = Vector3.ZERO
		var facing: Vector3 = _weakpoint.global_position
		facing.y = _player.global_position.y
		if facing.distance_squared_to(_player.global_position) > 0.001:
			_player.look_at(facing, Vector3.UP, true)
		_player._reset_combo()
		if _lethal_finisher:
			_start_killing_slow_motion()
		_player._play_attack(3, true)
	if _clock >= _duration:
		_player.encounter_dash_active = false
		_release_rhythm_hit()


func _start_combat_music() -> void:
	# Preserve tracks already playing as Island 6 transitions into the finale.
	for path in ["Sounds/Ambient", "Sounds/fighitng"]:
		var audio := _main.get_node(path)
		if not audio.playing:
			audio.play()


func _resume_community_song() -> void:
	if state in [State.SWALLOW, State.STAGGER, State.FINISHER] and not _player.is_dead:
		$CommunitySong.play()


func _trigger_lunge_impact() -> void:
	_lunge_impacted = true
	var debris := LUNGE_IMPACT.new()
	_main.add_child(debris)
	debris.global_position = _lunge_impact_position
	debris.burst(_lunge_end - _lunge_start)
	$LungeHit.play()
	_player.trigger_encounter_shake(0.95, 0.38)
	_impact_strength = 1.0
	_impact_material.set_shader_parameter("impact", _impact_strength)
	if _rumble_fade != null and _rumble_fade.is_valid():
		_rumble_fade.kill()
	$LungeRumble.volume_db = -16.0
	$LungeRumble.play()
	_rumble_fade = create_tween()
	_rumble_fade.tween_interval(0.35)
	_rumble_fade.tween_property($LungeRumble, "volume_db", -38.0, 0.7)
	_rumble_fade.tween_callback($LungeRumble.stop)


func _update_creature_effects(delta: float) -> void:
	_impact_strength = maxf(0.0, _impact_strength - delta * 1.6)
	_impact_material.set_shader_parameter("impact", _impact_strength)
	if state in [State.DORMANT, State.COMPLETE, State.ENDING, State.CREDITS] or _player.is_dead:
		_stop_creature_effects()
		return
	_roar_wait = maxf(0.0, _roar_wait - delta)
	if state in [State.ARRIVAL, State.RECOVER, State.SWALLOW, State.STAGGER] and _roar_wait <= 0.0 and not $FloatingRoar.playing and not $LungeRoar.playing:
		$FloatingRoar.pitch_scale = 0.78 if state == State.STAGGER or hp <= max_hp * 0.35 else randf_range(0.88, 0.96)
		$FloatingRoar.play()
		_roar_wait = randf_range(4.0, 6.0) if hp <= max_hp * 0.35 else randf_range(7.0, 10.0)


func _stop_creature_effects() -> void:
	for path in ["FloatingRoar", "LungeRoar", "LungeHit", "LungeRumble"]:
		get_node(path).stop()
	if _rumble_fade != null and _rumble_fade.is_valid():
		_rumble_fade.kill()
	_impact_strength = 0.0
	_impact_material.set_shader_parameter("impact", 0.0)
	_player.clear_encounter_shake()


func _build_impact_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "LungeImpact"
	layer.layer = 25
	add_child(layer)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact_material = ShaderMaterial.new()
	_impact_material.shader = preload("res://Assets/Scripts/bakunawa_impact.gdshader")
	shade.material = _impact_material
	layer.add_child(shade)


func _process(delta: float) -> void:
	_update_creature_effects(delta)
	if state in [State.DORMANT, State.COMPLETE, State.ENDING, State.CREDITS]:
		return
	_health_bar.value = hp
	_noise_bar.value = noise
	_hud.health_value.text = "%d%%" % ceili(hp / max_hp * 100.0)
	_noise_label.text = _t("Gong Resonance").to_upper() + "  %d%%" % roundi(noise)
	var restored: Dictionary = _main.get_rescue_summary()
	_restoration_label.text = (_t("Villagers restored: %d/%d") % [restored.saved, restored.total]) + " (%d%%)" % roundi(float(restored.ratio) * 100.0)
	_rally_button.disabled = not _near_gong() or _gong_cooldown > 0.0 or state != State.SWALLOW
	if Input.is_action_just_pressed("R"):
		strike_gong()


func _release_rhythm_hit() -> void:
	if state != State.FINISHER or not _rhythm_success or _hit_this_stagger or _player.global_position.distance_to(_weakpoint.global_position) > 3.6:
		return
	_hit_this_stagger = true
	hp = maxf(0.0, hp - max_hp * 0.25)
	_health_bar.value = hp
	_hud.health_value.text = "%d%%" % ceili(hp / max_hp * 100.0)
	$FinalSlash.play()
	var outward: Vector3 = (_player.global_position + Vector3.UP - _weakpoint.global_position).normalized()
	var hit := SLASH_HIT.new()
	_main.add_child(hit)
	hit.global_position = _weakpoint.global_position + outward * 0.6
	hit.burst(outward)
	_player._play_hit_camera_shake()
	if hp <= 0.0:
		_begin_ending()
	else:
		_player.encounter_input_locked = false
		_enter(State.WINDUP, 2.0)


func _gather_community() -> void:
	if _community_ready:
		return
	_community_ready = true
	var villagers: Array = []
	for child in _island.get_node("monsters").get_children():
		if child is Monster and child.is_converted:
			villagers.append(child)
	# Restored profiles recreate the saved community instead of replaying the waves.
	if villagers.is_empty():
		var count: int = _main.get_island_6_saved_count()
		for i in range(count):
			var villager := VILLAGER.instantiate() as Monster
			_island.get_node("monsters").add_child(villager)
			villager.top_level = true
			villager.scale = Vector3.ONE
			villager.global_position = _safe_ground + Vector3.RIGHT * (i % 3) * 0.5
			villager.restore_as_ally(villager.global_position)
			villagers.append(villager)
	_ally_count = int(_main.get_rescue_summary().saved)
	for i in range(3):
		var shrine := _island.get_node("Shrine" + (str(i + 1) if i > 0 else "")) as Node3D
		_gong_positions.append(shrine.global_position)
		_build_gong(shrine.global_position)
	for i in range(villagers.size()):
		var spot := _gong_positions[i % 3] + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 0.8
		var ground := _ground_position(spot)
		villagers[i].gather_at_shrine(ground if ground.is_finite() else _gong_positions[i % 3])
		villagers[i].community_performing = true
		villagers[i].community_gong_position = _gong_positions[i % 3]


func _near_gong() -> bool:
	for position_world in _gong_positions:
		if _player.global_position.distance_to(position_world) < 3.0:
			return true
	return false


func strike_gong() -> void:
	if state != State.SWALLOW or not _near_gong() or _gong_cooldown > 0.0:
		return
	noise = minf(100.0, noise + 18.0)
	_noise_bar.strike()
	_gong_cooldown = 1.0
	if gong_sound != null:
		_gong_audio.stream = gong_sound
		_gong_audio.play()


func _begin_ending() -> void:
	_enter(State.ENDING, 0.0)
	_rhythm.cancel()
	_player.encounter_input_locked = false
	_player.encounter_dash_active = false
	_player.is_dashing = false
	_stop_creature_effects()
	_main.get_node("Sounds/fighitng").stop()
	$BossMusic.stop()
	$Victory.stop()
	_main.get_node("Sounds/Ambient").stop()
	_main.get_node("Sounds/Story").stop()
	_story_audio.volume_db = -10.0
	_story_audio.play()
	ending = "good" if float(_main.get_rescue_summary().ratio) >= good_ending_threshold else "bad"
	_ending_time = 0.0
	_ending_revealed = false
	_player.GAME_STARTED = false
	_player.ending_active = true
	_player.velocity = Vector3.ZERO
	var water := _main.get_node("Water/Water") as MeshInstance3D
	_death_water_y = water.global_position.y + water.global_basis.y.length() * 0.5
	_death_splash_started = false
	_dragon.begin_death_fall(_death_water_y, _forward)
	_main.GAME_START = false
	_player.encounter_input_locked = true
	for canvas in _main.find_children("*", "CanvasLayer", true, false):
		canvas.hide()
	if ending == "good":
		_ending_cinematic = ENDING_CINEMATIC.new()
		add_child(_ending_cinematic)
		_ending_cinematic.start(_main, self)
		_ending_cinematic.skip_requested.connect(_begin_credits)


func _start_killing_slow_motion() -> void:
	if _slow_motion_owned:
		return
	_previous_time_scale = Engine.time_scale
	_slow_motion_owned = true
	Engine.time_scale = _previous_time_scale * killing_slash_time_scale


func _restore_time_scale() -> void:
	if _slow_motion_owned:
		Engine.time_scale = _previous_time_scale
		_slow_motion_owned = false


func _update_ending(delta: float) -> void:
	if state != State.ENDING:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	_ending_time += real_delta
	if _slow_motion_owned:
		var release := smoothstep(0.35, 0.85, _ending_time)
		Engine.time_scale = lerpf(_previous_time_scale * killing_slash_time_scale, _previous_time_scale, release)
		if _ending_time >= 0.85:
			_restore_time_scale()
	if not _death_splash_started and _dragon.head_target.global_position.y <= _death_water_y:
		_death_splash_started = true
		var splash := OCEAN_SPLASH.instantiate() as CPUParticles3D
		_main.get_node("Characters").add_child(splash)
		var head: Vector3 = _dragon.head_target.global_position
		splash.global_position = Vector3(head.x, _death_water_y + 0.08, head.z)
		splash.restart()
		splash.emitting = true
		splash.get_node("WaterSplashAudio").play()
		var cleanup := splash.create_tween()
		cleanup.tween_interval(3.0)
		cleanup.tween_callback(splash.queue_free)
	if _ending_time >= 1.3 and not _ending_revealed:
		_ending_revealed = true
		_main.final_ending = ending
		if ending == "good":
			_main.MOON_EATENS = 0
		else:
			_main.get_node("IntroWeather").show_final_sky(false)
			var swallow := create_tween()
			swallow.tween_property(_moon, "scale", Vector3.ONE * 0.001, 1.2)
			swallow.tween_callback(_moon.hide)
			_main.MOON_EATENS = 7
			_main._update_moon_ui()
			show_hint("The Eternal Eclipse — the last moon disappears into the abyss.")
		_main.complete_quest(QUEST_ID)
	if is_instance_valid(_ending_cinematic):
		_ending_cinematic.advance(real_delta)
		if _ending_time >= 9.0 or _dragon.body_follower.is_death_submerged():
			_dragon.deactivate_after_intro()
		if _ending_time >= ENDING_CINEMATIC.DURATION:
			_begin_credits()
		return
	if _ending_time >= 5.0 and (_dragon.body_follower.is_death_submerged() or _ending_time >= 9.0):
		_dragon.deactivate_after_intro()
		_begin_credits()


func _make_ending_audio(node_name: String, source: AudioStream) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	audio.name = node_name
	audio.stream = source.duplicate()
	if audio.stream is AudioStreamMP3 or audio.stream is AudioStreamOggVorbis:
		audio.stream.loop = true
	add_child(audio)
	return audio


func _begin_credits() -> void:
	if state != State.ENDING:
		return
	_restore_time_scale()
	_clear_ending_cinematic()
	_dragon.deactivate_after_intro()
	if ending == "good":
		_restore_moons()
		_main.get_node("IntroWeather").show_final_sky(true, 0.0)
		if _main.water_material != null:
			_main.water_material.set_shader_parameter("wave_speed", 0.08)
	state = State.CREDITS
	_credits_layer = CREDITS_SCREEN.new()
	add_child(_credits_layer)
	_credits_layer.setup(_main)
	_credits_layer.finished.connect(func(): show_recorded_ending(ending))
	_credits_audio.volume_db = -60.0
	_credits_audio.play()
	_ending_music_fade = create_tween().set_parallel(true)
	_ending_music_fade.tween_property(_story_audio, "volume_db", -60.0, 1.4)
	_ending_music_fade.tween_property(_credits_audio, "volume_db", -10.0, 1.4)
	_ending_music_fade.chain().tween_callback(_story_audio.stop)
	_ending_music_fade.pause()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _update_credits(delta: float) -> void:
	if state != State.CREDITS or not is_instance_valid(_credits_layer):
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	if _ending_music_fade != null and _ending_music_fade.is_valid():
		_ending_music_fade.custom_step(real_delta)
	_credits_layer.advance(real_delta)


func _restore_moons() -> void:
	_main.MOON_EATENS = 0
	for i in range(7):
		var moon := get_node("../MOONS/Moon_%d" % (i + 1)) as Node3D
		moon.transform = _moon_transforms[i]
		moon.show()
	_main._update_moon_ui()


func show_recorded_ending(result: String) -> void:
	_restore_time_scale()
	Engine.time_scale = 1.0
	_clear_ending_cinematic()
	if is_instance_valid(_credits_layer):
		_credits_layer.queue_free()
		_credits_layer = null
	if _ending_music_fade != null and _ending_music_fade.is_valid():
		_ending_music_fade.kill()
	_story_audio.stop()
	# The credits score continues under the final black ending screen.
	if _credits_audio.playing:
		_credits_audio.volume_db = -10.0
	ending = result
	state = State.COMPLETE
	_dragon.deactivate_after_intro()
	_weakpoint.set_exposed(false)
	_player.encounter_camera_offset = Vector3.ZERO
	_player.GAME_STARTED = false
	_player.ending_active = true
	$BossMusic.stop()
	$CommunitySong.stop()
	_stop_creature_effects()
	_rhythm.cancel()
	_player.encounter_input_locked = false
	_player.encounter_dash_active = false
	_hud.set_fight_visible(false)
	_main.GAME_START = false
	for canvas in _main.find_children("*", "CanvasLayer", true, false):
		if canvas != _ending_layer:
			canvas.hide()
	if result == "good":
		_restore_moons()
		_main.get_node("IntroWeather").show_final_sky(true, 0.0)
		if _main.water_material != null:
			_main.water_material.set_shader_parameter("wave_speed", 0.08)
	else:
		_main.MOON_EATENS = 7
		_main._update_moon_ui()
		_main.get_node("IntroWeather").show_final_sky(false)
	_show_ending_panel(result)
	set_physics_process(false)
	set_process(false)


func _exit_tree() -> void:
	_restore_time_scale()
	_clear_ending_cinematic()
	_stop_ending_audio()


func _stop_ending_audio() -> void:
	if _ending_music_fade != null and _ending_music_fade.is_valid():
		_ending_music_fade.kill()
	if is_instance_valid(_story_audio):
		_story_audio.stop()
	if is_instance_valid(_credits_audio):
		_credits_audio.stop()


func _clear_ending_cinematic() -> void:
	if is_instance_valid(_ending_cinematic):
		_ending_cinematic.stop()
		_ending_cinematic.queue_free()
		_ending_cinematic = null


func cancel_for_death() -> void:
	_restore_time_scale()
	_player.ending_active = false
	_clear_ending_cinematic()
	_stop_ending_audio()
	if is_instance_valid(_credits_layer):
		_credits_layer.queue_free()
		_credits_layer = null
	_rhythm.cancel()
	_player.encounter_input_locked = false
	_player.encounter_dash_active = false
	_player.is_dashing = false
	$CommunitySong.stop()
	_stop_creature_effects()
	_hud.set_fight_visible(false)
	set_physics_process(false)
	set_process(false)


func show_hint(text: String) -> void:
	_hint.text = _t(text)


func _t(text: String) -> String:
	return _main.localize(text)


func _build_hud() -> void:
	_hud = BOSS_HUD.new()
	_hud.name = "BossHUD"
	add_child(_hud)
	_hud.setup(_main)
	_panel = _hud.health_panel
	_phase_label = _hud.phase_label
	_restoration_label = _hud.restoration_label
	_health_bar = _hud.health_bar
	_noise_label = _hud.noise_label
	_noise_bar = _hud.noise_meter
	_hint = _hud.hint
	_rally_button = _hud.rally_button
	_rally_button.pressed.connect(strike_gong)
	_rhythm = RHYTHM.new()
	_rhythm.name = "GongRhythm"
	_hud.add_child(_rhythm)
	_rhythm.setup(_main, gong_sound)
	_rhythm.target_hit.connect(func(_beat: int): _noise_bar.strike())
	_rhythm.completed.connect(_on_rhythm_completed)
	_rhythm.missed.connect(_on_rhythm_missed)


func _build_danger_ring() -> void:
	_danger_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 1.1
	ring.outer_radius = 1.3
	_danger_ring.mesh = ring
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1, 0.15, 0.08)
	_danger_ring.material_override = material
	add_child(_danger_ring)
	_danger_ring.hide()


func _build_gong(position_world: Vector3) -> void:
	var gong := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 0.55
	disk.bottom_radius = 0.55
	disk.height = 0.12
	disk.radial_segments = 20
	gong.mesh = disk
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.85, 0.58, 0.15)
	brass.metallic = 0.7
	brass.roughness = 0.3
	gong.material_override = brass
	add_child(gong)
	gong.global_position = position_world + Vector3.UP * 1.1
	gong.rotation_degrees.x = 90


func _show_ending_panel(result: String) -> void:
	if is_instance_valid(_end_panel):
		_ending_layer.show()
		return
	_ending_layer = ENDING_SCREEN.new()
	add_child(_ending_layer)
	_ending_layer.setup(_main, result, _main.get_rescue_summary())
	_ending_layer.return_to_lobby.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene())
	_end_panel = _ending_layer.background
