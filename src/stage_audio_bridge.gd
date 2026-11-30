class_name StageAudioBridge
extends Node

## جسر الصوتيات والإعلانات الصوتية لمراحل 2D: يربط RoomManager واللاعب والدمى والتحديات
## بمولد SynthAudioManager لإطلاق المؤثرات والإعلانات الصوتية ("STAGE COMPLETE"، "STANDBY"، إلخ).

const SYNTH_AUDIO_SCRIPT := preload("res://core/synth_audio_manager.gd")

var _synth: SYNTH_AUDIO_SCRIPT = null
var _room_count: int = 4
var _player_ref: Node = null


func _ready() -> void:
	_synth = SYNTH_AUDIO_SCRIPT.new() as SYNTH_AUDIO_SCRIPT
	_synth.name = "SynthAudioManager"
	add_child(_synth)
	_synth.stop_stadium_ambience()
	call_deferred("_bind_stage_signals")


func _bind_stage_signals() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var mgr: Node = tree.get_first_node_in_group("room_manager")
	if mgr != null:
		if mgr.has_method("get_room_count"):
			_room_count = int(mgr.call("get_room_count"))
		if mgr.has_signal("door_opened") and not mgr.is_connected("door_opened", _on_door_opened):
			mgr.connect("door_opened", _on_door_opened)
		if mgr.has_signal("stage_completed") and not mgr.is_connected("stage_completed", _on_stage_completed):
			mgr.connect("stage_completed", _on_stage_completed)

	_player_ref = tree.get_first_node_in_group("player")
	if _player_ref != null:
		if _player_ref.has_signal("pulse_fired") and not _player_ref.is_connected("pulse_fired", _on_player_pulse_fired):
			_player_ref.connect("pulse_fired", _on_player_pulse_fired)
		if _player_ref.has_signal("standby_toggled") and not _player_ref.is_connected("standby_toggled", _on_player_standby_toggled):
			_player_ref.connect("standby_toggled", _on_player_standby_toggled)
		if _player_ref.has_signal("weapon_changed") and not _player_ref.is_connected("weapon_changed", _on_player_weapon_changed):
			_player_ref.connect("weapon_changed", _on_player_weapon_changed)
		if _player_ref.has_signal("jumped") and not _player_ref.is_connected("jumped", _on_player_jumped):
			_player_ref.connect("jumped", _on_player_jumped)
		if _player_ref.has_signal("impact_landed") and not _player_ref.is_connected("impact_landed", _on_player_impact_landed):
			_player_ref.connect("impact_landed", _on_player_impact_landed)

	for ch: Node in tree.get_nodes_in_group("challenges"):
		if ch.has_signal("progress_updated") and not ch.is_connected("progress_updated", _on_challenge_progress_updated):
			ch.connect("progress_updated", _on_challenge_progress_updated)
		if ch.has_signal("challenge_solved") and not ch.is_connected("challenge_solved", _on_challenge_solved):
			ch.connect("challenge_solved", _on_challenge_solved)
		var dummy: Node = ch.get_node_or_null("TrainingDummyUnit")
		if dummy != null:
			if dummy.has_signal("standby_entered") and not dummy.is_connected("standby_entered", _on_dummy_standby_entered):
				dummy.connect("standby_entered", _on_dummy_standby_entered)
			if dummy.has_signal("standby_exited") and not dummy.is_connected("standby_exited", _on_dummy_standby_exited):
				dummy.connect("standby_exited", _on_dummy_standby_exited)


func _on_player_pulse_fired(_facing_dir: int) -> void:
	if _synth == null:
		return
	var sfx_name: String = "kinetic_strike"
	var p_min: float = -1.0
	var p_max: float = -1.0
	var vol_db: float = 0.0
	if _player_ref != null and _player_ref.has_method("get_active_weapon"):
		var active_w: Resource = _player_ref.call("get_active_weapon") as Resource
		if active_w != null:
			var custom_sfx: Variant = active_w.get("fire_sfx_id")
			if custom_sfx != null and not str(custom_sfx).is_empty():
				sfx_name = str(custom_sfx)
			else:
				var mode: String = str(active_w.get("fire_mode"))
				if mode == "laser_beam":
					sfx_name = "laser_beam"
				elif mode == "rapid_projectile":
					sfx_name = "rapid_shot"
			var w_pmin: Variant = active_w.get("pitch_min")
			var w_pmax: Variant = active_w.get("pitch_max")
			var w_vol: Variant = active_w.get("volume_offset_db")
			if w_pmin != null:
				p_min = float(w_pmin)
			if w_pmax != null:
				p_max = float(w_pmax)
			if w_vol != null:
				vol_db = float(w_vol)
	_synth.play_sfx(sfx_name, p_min, p_max, vol_db)


func _on_player_weapon_changed(_weapon_id: String, _display_name_ar: String, _slot_index: int) -> void:
	if _synth == null:
		return
	var equip_sfx: String = "weapon_switch"
	if _player_ref != null and _player_ref.has_method("get_active_weapon"):
		var active_w: Resource = _player_ref.call("get_active_weapon") as Resource
		if active_w != null:
			var custom_eq: Variant = active_w.get("equip_sfx_id")
			if custom_eq != null and not str(custom_eq).is_empty():
				equip_sfx = str(custom_eq)
	_synth.play_sfx(equip_sfx)


func _on_player_jumped() -> void:
	if _synth != null:
		_synth.play_sfx("hero_jump")


func _on_player_impact_landed(_world_pos: Vector2, _weapon_id: String) -> void:
	if _synth == null:
		return
	var impact_sfx: String = "sync_hit"
	if _player_ref != null and _player_ref.has_method("get_active_weapon"):
		var active_w: Resource = _player_ref.call("get_active_weapon") as Resource
		if active_w != null:
			var custom_imp: Variant = active_w.get("impact_sfx_id")
			if custom_imp != null and not str(custom_imp).is_empty():
				impact_sfx = str(custom_imp)
	_synth.play_sfx(impact_sfx)


func _on_player_standby_toggled(active: bool, _remaining: float) -> void:
	if _synth == null:
		return
	if active:
		_synth.play_sfx("standby_alert")
		_synth.play_voice_announcement("standby")
	else:
		_synth.play_sfx("data_collect")
		_synth.play_voice_announcement("online")


func _on_dummy_standby_entered() -> void:
	if _synth == null:
		return
	_synth.play_sfx("standby_alert")
	_synth.play_voice_announcement("standby")


func _on_dummy_standby_exited() -> void:
	if _synth == null:
		return
	_synth.play_sfx("recharge_tick")
	_synth.play_voice_announcement("online")


func _on_challenge_progress_updated(_room_id: int, _status_text: String) -> void:
	if _synth != null:
		_synth.play_sfx("chip_collect")


func _on_challenge_solved(room_id: int) -> void:
	if _synth == null:
		return
	_synth.play_sfx("data_collect")
	if room_id < _room_count - 1:
		_synth.play_voice_announcement("challenge_solved")


func _on_door_opened(room_id: int) -> void:
	if _synth == null:
		return
	_synth.play_sfx("door_open")
	if room_id < _room_count - 1:
		_synth.play_voice_announcement("door_open")


func _on_stage_completed(_level_title: String, _next_scene_path: String) -> void:
	if _synth == null:
		return
	_synth.play_sfx("stage_complete")
	_synth.play_voice_announcement("stage_complete")
