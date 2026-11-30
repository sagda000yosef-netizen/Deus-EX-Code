class_name SynthAudioManager
extends Node

## Procedural DSP Synthesizer for Deus Ex Code Cyber-Olympics.
## Generates clean Sine/Triangle harmonic chimes and sweeps in memory using
## AudioStreamGenerator without relying on external audio asset files.

const MIX_RATE: float = 44100.0
const CROWD_MIX_RATE: float = 22050.0
const BUFFER_LENGTH: float = 0.25
const CROWD_BUFFER_LENGTH: float = 0.5
const CHEER_BUFFER_LENGTH: float = 1.0
const PLAYER_POOL_SIZE: int = 6
const SAMPLE_POOL_SIZE: int = 14
const RECHARGE_THROTTLE_MSEC: int = 280
const CHEER_THROTTLE_MSEC: int = 1800
const BGM_SYNTHWAVE_PATH: String = "res://assets/sounds/bgm/cyber_olympics_synthwave.wav"
const VOICE_CLIPS: Dictionary = {
	"stage_complete": "res://assets/sounds/voices/voice_stage_complete.wav",
	"standby": "res://assets/sounds/voices/voice_standby.wav",
	"door_open": "res://assets/sounds/voices/voice_door_open.wav",
	"online": "res://assets/sounds/voices/voice_online.wav",
	"challenge_solved": "res://assets/sounds/voices/voice_challenge_solved.wav",
}
const SFX_LIBRARY_DEF: Dictionary = {
	"kinetic_strike": {
		"paths": [
			"res://assets/sounds/weapons/sfx_baton_strike_01.wav",
			"res://assets/sounds/weapons/sfx_baton_strike_02.wav",
			"res://assets/sounds/weapons/sfx_baton_strike_03.wav",
		],
		"bus": "Weapons",
		"volume_db": -3.0,
		"pitch_min": 0.94,
		"pitch_max": 1.07,
		"cooldown_msec": 45,
	},
	"rapid_shot": {
		"paths": [
			"res://assets/sounds/weapons/sfx_rapid_pulse_01.wav",
			"res://assets/sounds/weapons/sfx_rapid_pulse_02.wav",
			"res://assets/sounds/weapons/sfx_rapid_pulse_03.wav",
		],
		"bus": "Weapons",
		"volume_db": -4.5,
		"pitch_min": 0.92,
		"pitch_max": 1.10,
		"cooldown_msec": 35,
	},
	"laser_beam": {
		"paths": [
			"res://assets/sounds/weapons/sfx_laser_beam_01.wav",
			"res://assets/sounds/weapons/sfx_laser_beam_02.wav",
		],
		"bus": "Weapons",
		"volume_db": -2.5,
		"pitch_min": 0.96,
		"pitch_max": 1.05,
		"cooldown_msec": 50,
	},
	"weapon_switch": {
		"paths": ["res://assets/sounds/weapons/sfx_weapon_switch.wav"],
		"bus": "Weapons",
		"volume_db": -5.0,
		"pitch_min": 0.97,
		"pitch_max": 1.04,
		"cooldown_msec": 40,
	},
	"sync_hit": {
		"paths": [
			"res://assets/sounds/weapons/sfx_sync_hit_01.wav",
			"res://assets/sounds/weapons/sfx_sync_hit_02.wav",
		],
		"bus": "Weapons",
		"volume_db": -4.0,
		"pitch_min": 0.93,
		"pitch_max": 1.08,
		"cooldown_msec": 35,
	},
	"hero_jump": {
		"paths": ["res://assets/sounds/weapons/sfx_hero_jump.wav"],
		"bus": "SFX",
		"volume_db": -5.0,
		"pitch_min": 0.95,
		"pitch_max": 1.06,
		"cooldown_msec": 60,
	},
	"hero_land": {
		"paths": ["res://assets/sounds/weapons/sfx_hero_land.wav"],
		"bus": "SFX",
		"volume_db": -6.0,
		"pitch_min": 0.92,
		"pitch_max": 1.08,
		"cooldown_msec": 60,
	},
	"standby_alert": {
		"paths": ["res://assets/sounds/weapons/sfx_standby_enter.wav"],
		"bus": "SFX",
		"volume_db": -3.0,
		"pitch_min": 0.98,
		"pitch_max": 1.02,
		"cooldown_msec": 120,
	},
	"kinetic_push": {
		"paths": ["res://assets/sounds/gadgets/sfx_kinetic_push.wav"],
		"bus": "Weapons",
		"volume_db": -2.5,
		"pitch_min": 0.95,
		"pitch_max": 1.05,
		"cooldown_msec": 65,
	},
	"light_barrier": {
		"paths": ["res://assets/sounds/gadgets/sfx_light_barrier.wav"],
		"bus": "SFX",
		"volume_db": -3.0,
		"pitch_min": 0.97,
		"pitch_max": 1.04,
		"cooldown_msec": 65,
	},
	"logic_scramble": {
		"paths": ["res://assets/sounds/gadgets/sfx_logic_scramble.wav"],
		"bus": "SFX",
		"volume_db": -3.0,
		"pitch_min": 0.96,
		"pitch_max": 1.06,
		"cooldown_msec": 65,
	},
	"weapon_charge": {
		"paths": ["res://assets/sounds/gadgets/sfx_weapon_charge.wav"],
		"bus": "Weapons",
		"volume_db": -4.0,
		"pitch_min": 0.97,
		"pitch_max": 1.03,
		"cooldown_msec": 65,
	},
	"gadget_pulse": {
		"paths": ["res://assets/sounds/gadgets/sfx_kinetic_push.wav"],
		"bus": "SFX",
		"volume_db": -3.5,
		"pitch_min": 0.95,
		"pitch_max": 1.05,
		"cooldown_msec": 65,
	},
}

var crowd_player: AudioStreamPlayer
var cheer_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _bgm_player: AudioStreamPlayer
var crowd_playback: AudioStreamGeneratorPlayback
var cheer_playback: AudioStreamGeneratorPlayback

var _players: Array[AudioStreamPlayer] = []
var _active_timers: Array[float] = []
var _next_player_idx: int = 0
var _sample_players: Array[AudioStreamPlayer] = []
var _sample_cursor: int = 0
var _sfx_streams: Dictionary = {}
var _last_sfx_msec: Dictionary = {}
var _last_variant_idx: Dictionary = {}
var _last_recharge_sfx_msec: int = 0
var _last_cheer_msec: int = 0
var _last_voice_msec: Dictionary = {}
var _bgm_base_volume_db: float = -15.0
var _bgm_duck_tween: Tween = null

var _ambience_active: bool = false
var _ambience_phase: float = 0.0
var _pink_b0: float = 0.0
var _pink_b1: float = 0.0
var _pink_b2: float = 0.0
var _ambience_lp_l: float = 0.0
var _ambience_lp_r: float = 0.0


func _safe_bus(bus_name: String) -> String:
	return bus_name if AudioServer.get_bus_index(bus_name) != -1 else "Master"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	for i: int in range(PLAYER_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SynthChannel_%d" % i
		player.bus = _safe_bus("SFX")
		var gen: AudioStreamGenerator = AudioStreamGenerator.new()
		gen.mix_rate = MIX_RATE
		gen.buffer_length = BUFFER_LENGTH
		player.stream = gen
		player.volume_db = -9.0
		add_child(player)
		_players.append(player)
		_active_timers.append(0.0)

	for i: int in range(SAMPLE_POOL_SIZE):
		var sp: AudioStreamPlayer = AudioStreamPlayer.new()
		sp.name = "SampleSFXChannel_%d" % i
		sp.bus = _safe_bus("SFX")
		add_child(sp)
		_sample_players.append(sp)

	_load_sfx_library()
	_setup_procedural_audio_nodes()

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "AnnouncerVoicePlayer"
	_voice_player.bus = _safe_bus("Voice")
	_voice_player.volume_db = -2.0
	_voice_player.finished.connect(_on_voice_finished)
	add_child(_voice_player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "CyberSynthwaveBGMPlayer"
	_bgm_player.bus = _safe_bus("BGM")
	_bgm_player.volume_db = _bgm_base_volume_db
	add_child(_bgm_player)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		if bus.has_signal("world_feedback_requested") and not bus.is_connected("world_feedback_requested", _on_world_feedback_requested):
			bus.connect("world_feedback_requested", _on_world_feedback_requested)
		if bus.has_signal("score_updated") and not bus.is_connected("score_updated", _on_score_updated):
			bus.connect("score_updated", _on_score_updated)
		if bus.has_signal("match_ended") and not bus.is_connected("match_ended", _on_match_ended):
			bus.connect("match_ended", _on_match_ended)
		if bus.has_signal("player_agent_deployed") and not bus.is_connected("player_agent_deployed", _on_player_agent_deployed):
			bus.connect("player_agent_deployed", _on_player_agent_deployed)
		if bus.has_signal("unit_standby_toggled") and not bus.is_connected("unit_standby_toggled", _on_unit_standby_toggled):
			bus.connect("unit_standby_toggled", _on_unit_standby_toggled)
		if bus.has_signal("gadget_activated") and not bus.is_connected("gadget_activated", _on_gadget_activated):
			bus.connect("gadget_activated", _on_gadget_activated)

	if DisplayServer.get_name() != "headless":
		play_stadium_ambience()
		play_bgm()


func _load_sfx_library() -> void:
	_sfx_streams.clear()
	for sfx_key: String in SFX_LIBRARY_DEF.keys():
		var def: Dictionary = SFX_LIBRARY_DEF[sfx_key]
		var loaded: Array[AudioStream] = []
		var paths: Array = def.get("paths", [])
		for p_var: Variant in paths:
			var p: String = str(p_var)
			if ResourceLoader.exists(p):
				var st: AudioStream = load(p) as AudioStream
				if st != null:
					loaded.append(st)
		if not loaded.is_empty():
			_sfx_streams[sfx_key] = loaded


func _exit_tree() -> void:
	stop_stadium_ambience()
	crowd_playback = null
	cheer_playback = null
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
	if crowd_player != null:
		if crowd_player.playing:
			crowd_player.stop()
		crowd_player.stream = null
	if cheer_player != null:
		if cheer_player.playing:
			cheer_player.stop()
		cheer_player.stream = null
	if _voice_player != null:
		if _voice_player.playing:
			_voice_player.stop()
		_voice_player.stream = null
	if _bgm_player != null:
		if _bgm_player.playing:
			_bgm_player.stop()
		_bgm_player.stream = null
	for p: AudioStreamPlayer in _players:
		if p != null:
			if p.playing:
				p.stop()
			p.stream = null
	for sp: AudioStreamPlayer in _sample_players:
		if sp != null:
			if sp.playing:
				sp.stop()
			sp.stream = null


func _process(delta: float) -> void:
	for i: int in range(_players.size()):
		if _active_timers[i] > 0.0:
			_active_timers[i] = maxf(_active_timers[i] - delta, 0.0)
			if _active_timers[i] <= 0.0 and _players[i].playing:
				_players[i].stop()

	if _ambience_active:
		_pump_stadium_ambience()


func _on_world_feedback_requested(_world_pos: Vector2, _text: String, _color: Color, sfx_type: String) -> void:
	if not sfx_type.is_empty():
		play_sfx(sfx_type)


func _on_score_updated(_team_id: int, points_delta: int) -> void:
	if points_delta < 10:
		return
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_cheer_msec < CHEER_THROTTLE_MSEC:
		return
	_last_cheer_msec = now_msec
	play_crowd_cheer()


func _on_match_ended(_winning_team_id: int, _final_scores: Dictionary) -> void:
	play_sfx("match_whistle")
	play_crowd_cheer()
	play_voice_announcement("stage_complete")


func _on_player_agent_deployed(_custom_config: Dictionary) -> void:
	play_sfx("match_whistle")


func _on_unit_standby_toggled(_unit_id: String, entered: bool) -> void:
	if entered:
		play_sfx("standby_alert")
		play_voice_announcement("standby")
	else:
		play_voice_announcement("online")


func _on_gadget_activated(_unit_id: String, weapon_id: String) -> void:
	match weapon_id:
		"kinetic_laser":
			play_sfx("laser_beam")
		"rapid_pulse_rifle":
			play_sfx("rapid_shot")
		"stun_blade", "stun_dagger", "kinetic_baton":
			play_sfx("kinetic_strike")
		"kinetic_beam":
			play_sfx("kinetic_push")
		"light_barrier":
			play_sfx("light_barrier")
		"logic_scramble":
			play_sfx("logic_scramble")


func play_voice_announcement(voice_key: String, cooldown_msec: int = 850) -> void:
	if _voice_player == null or not VOICE_CLIPS.has(voice_key):
		return
	var now_msec: int = Time.get_ticks_msec()
	var prev_msec: int = int(_last_voice_msec.get(voice_key, 0))
	if now_msec - prev_msec < cooldown_msec:
		return
	_last_voice_msec[voice_key] = now_msec

	if DisplayServer.get_name() == "headless":
		return
	var clip_path: String = str(VOICE_CLIPS[voice_key])
	if not ResourceLoader.exists(clip_path):
		return
	var stream: AudioStream = load(clip_path) as AudioStream
	if stream == null:
		return
	_voice_player.stop()
	_voice_player.stream = stream
	_duck_bgm_for_voice()
	_voice_player.play()


func _duck_bgm_for_voice() -> void:
	if _bgm_player == null or not _bgm_player.playing:
		return
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
	_bgm_duck_tween = create_tween()
	_bgm_duck_tween.tween_property(_bgm_player, "volume_db", _bgm_base_volume_db - 6.0, 0.12)


func _on_voice_finished() -> void:
	if _bgm_player == null or not is_inside_tree():
		return
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
	_bgm_duck_tween = create_tween()
	_bgm_duck_tween.tween_property(_bgm_player, "volume_db", _bgm_base_volume_db, 0.28)


func play_bgm(bgm_path: String = BGM_SYNTHWAVE_PATH, volume_db_val: float = -15.0) -> void:
	if _bgm_player == null:
		return
	if not ResourceLoader.exists(bgm_path):
		return
	var stream: AudioStream = load(bgm_path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = maxi(1, int(roundf(wav.get_length() * float(wav.mix_rate))))
	_bgm_base_volume_db = volume_db_val
	_bgm_player.volume_db = volume_db_val
	_bgm_player.stream = stream
	if DisplayServer.get_name() != "headless":
		_bgm_player.play()


func stop_bgm() -> void:
	if _bgm_player != null and _bgm_player.playing:
		_bgm_player.stop()


func play_sfx(sfx_type: String, pitch_min: float = -1.0, pitch_max: float = -1.0, volume_offset_db: float = 0.0) -> void:
	if sfx_type == "recharge_tick":
		var now_msec: int = Time.get_ticks_msec()
		if now_msec - _last_recharge_sfx_msec < RECHARGE_THROTTLE_MSEC:
			return
		_last_recharge_sfx_msec = now_msec

	if _sfx_streams.has(sfx_type):
		var variants: Array = _sfx_streams[sfx_type] as Array
		if not variants.is_empty() and not _sample_players.is_empty():
			var def: Dictionary = SFX_LIBRARY_DEF.get(sfx_type, {})
			var cd_msec: int = int(def.get("cooldown_msec", 40))
			var now_ms: int = Time.get_ticks_msec()
			var prev_ms: int = int(_last_sfx_msec.get(sfx_type, -99999))
			if now_ms - prev_ms < cd_msec:
				return
			_last_sfx_msec[sfx_type] = now_ms

			var idx: int = _pick_non_repeating_index(sfx_type, variants.size())
			var stream: AudioStream = variants[idx] as AudioStream
			var sp: AudioStreamPlayer = _acquire_sample_player()
			sp.bus = _safe_bus(str(def.get("bus", "SFX")))
			sp.stream = stream
			var p_min: float = pitch_min if pitch_min > 0.0 else float(def.get("pitch_min", 0.96))
			var p_max: float = pitch_max if pitch_max > 0.0 else float(def.get("pitch_max", 1.04))
			if p_max < p_min:
				p_max = p_min
			sp.pitch_scale = randf_range(p_min, p_max)
			sp.volume_db = float(def.get("volume_db", -3.0)) + volume_offset_db + randf_range(-0.6, 0.4)
			if DisplayServer.get_name() != "headless":
				sp.play()
			return

	if _players.is_empty():
		return

	var channel_idx: int = _acquire_channel_index()
	var player: AudioStreamPlayer = _players[channel_idx]
	player.stop()
	player.play()

	var playback: AudioStreamGeneratorPlayback = player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		player.stop()
		return

	var frames_available: int = playback.get_frames_available()
	if frames_available <= 0:
		_active_timers[channel_idx] = 0.05
		return

	var duration: float = _fill_waveform(playback, sfx_type, frames_available)
	_active_timers[channel_idx] = maxf(duration, 0.05)


func _pick_non_repeating_index(key: String, count: int) -> int:
	if count <= 1:
		return 0
	var prev: int = int(_last_variant_idx.get(key, -1))
	var chosen: int = randi() % count
	if chosen == prev:
		chosen = (chosen + 1 + (randi() % maxi(1, count - 1))) % count
	_last_variant_idx[key] = chosen
	return chosen


func _acquire_sample_player() -> AudioStreamPlayer:
	for sp: AudioStreamPlayer in _sample_players:
		if not sp.playing:
			return sp
	var chosen: AudioStreamPlayer = _sample_players[_sample_cursor % _sample_players.size()]
	_sample_cursor = (_sample_cursor + 1) % _sample_players.size()
	chosen.stop()
	return chosen


func _acquire_channel_index() -> int:
	for i: int in range(_players.size()):
		if _active_timers[i] <= 0.0 or not _players[i].playing:
			return i
	var chosen: int = _next_player_idx
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	return chosen


func _fill_waveform(playback: AudioStreamGeneratorPlayback, sfx_type: String, frames_available: int) -> float:
	var duration: float = 0.16
	match sfx_type:
		"data_collect":
			duration = 0.18
		"mirror_score":
			duration = 0.16
		"recharge_tick":
			duration = 0.12
		"gadget_pulse":
			duration = 0.19
		"standby_alert":
			duration = 0.21
		"match_whistle":
			duration = 0.23
		"laser_beam":
			duration = 0.22
		"rapid_shot":
			duration = 0.09
		"kinetic_strike":
			duration = 0.16
		"door_open":
			duration = 0.24
		"chip_collect":
			duration = 0.17
		"stage_complete":
			duration = 0.25
		_:
			duration = 0.14

	var tone_frames: int = mini(int(round(duration * MIX_RATE)), frames_available)
	var phase: float = 0.0
	var phase_overtone: float = 0.0

	for frame_idx: int in range(frames_available):
		if frame_idx >= tone_frames:
			playback.push_frame(Vector2.ZERO)
			continue

		var t_norm: float = float(frame_idx) / float(maxi(tone_frames, 1))
		var t_sec: float = float(frame_idx) / MIX_RATE
		var attack: float = clampf(t_sec / 0.008, 0.0, 1.0)
		var decay: float = pow(1.0 - t_norm, 1.35)
		var env: float = attack * decay
		var sample: float = 0.0

		match sfx_type:
			"data_collect":
				# C5 (523.25 Hz) ascending into E5 (659.25 Hz)
				var freq: float = 523.25 if t_norm < 0.46 else 659.25
				phase += freq / MIX_RATE
				phase_overtone += (freq * 2.0) / MIX_RATE
				sample = (sin(phase * TAU) * 0.80 + sin(phase_overtone * TAU) * 0.20) * env * 0.36
			"mirror_score":
				# Soft crystal bell at 880.0 Hz (A5) + light harmonic shimmer
				phase += 880.0 / MIX_RATE
				phase_overtone += 1760.0 / MIX_RATE
				var bell_env: float = attack * pow(1.0 - t_norm, 1.8)
				sample = (sin(phase * TAU) * 0.78 + sin(phase_overtone * TAU) * 0.22) * bell_env * 0.32
			"recharge_tick":
				# Warm 330.0 Hz triangle + sine hum
				phase += 330.0 / MIX_RATE
				var tri: float = _triangle_wave(phase)
				var warm_env: float = sin(t_norm * PI)
				sample = (sin(phase * TAU) * 0.65 + tri * 0.35) * warm_env * 0.26
			"gadget_pulse":
				# Fast clean downward sweep from 600 Hz to 220 Hz
				var sweep_freq: float = lerpf(600.0, 220.0, t_norm)
				phase += sweep_freq / MIX_RATE
				var sweep_env: float = attack * pow(1.0 - t_norm, 1.15)
				sample = (sin(phase * TAU) * 0.75 + _triangle_wave(phase) * 0.25) * sweep_env * 0.35
			"standby_alert":
				# Calm descending recalibration tone (440 Hz -> 293.66 Hz)
				var alert_freq: float = 440.0 if t_norm < 0.48 else 293.66
				phase += alert_freq / MIX_RATE
				sample = sin(phase * TAU) * env * 0.32
			"match_whistle":
				# 3-note Olympic whistle (D5 -> G5 -> C6)
				var whistle_freq: float = 587.33
				if t_norm >= 0.66:
					whistle_freq = 1046.50
				elif t_norm >= 0.33:
					whistle_freq = 783.99
				phase += whistle_freq / MIX_RATE
				phase_overtone += (whistle_freq * 1.5) / MIX_RATE
				sample = (sin(phase * TAU) * 0.85 + sin(phase_overtone * TAU) * 0.15) * env * 0.36
			"laser_beam":
				# Sharp sci-fi laser sweep (1320 Hz -> 340 Hz) + bright shimmer
				var l_freq: float = lerpf(1320.0, 340.0, pow(t_norm, 0.7))
				phase += l_freq / MIX_RATE
				phase_overtone += (l_freq * 2.0) / MIX_RATE
				sample = (sin(phase * TAU) * 0.72 + _triangle_wave(phase_overtone) * 0.28) * env * 0.36
			"rapid_shot":
				# Short punchy pulse pew (780 Hz -> 260 Hz)
				var r_freq: float = lerpf(780.0, 260.0, t_norm)
				phase += r_freq / MIX_RATE
				sample = (sin(phase * TAU) * 0.8 + _triangle_wave(phase) * 0.2) * env * 0.30
			"kinetic_strike":
				# Crisp impact thump + high cyber chime
				var k_freq: float = lerpf(280.0, 110.0, t_norm)
				phase += k_freq / MIX_RATE
				phase_overtone += 880.0 / MIX_RATE
				sample = (sin(phase * TAU) * 0.78 + sin(phase_overtone * TAU) * 0.22 * (1.0 - t_norm)) * env * 0.38
			"door_open":
				# Ascending gate unlock chime (440 Hz -> 660 Hz -> 880 Hz)
				var d_freq: float = 440.0 if t_norm < 0.35 else (659.25 if t_norm < 0.70 else 880.0)
				phase += d_freq / MIX_RATE
				sample = (sin(phase * TAU) * 0.82 + _triangle_wave(phase * 2.0) * 0.18) * env * 0.34
			"chip_collect":
				# Bright digital pickup arpeggio (587 Hz -> 880 Hz)
				var c_freq: float = 587.33 if t_norm < 0.45 else 880.0
				phase += c_freq / MIX_RATE
				sample = sin(phase * TAU) * env * 0.34
			"stage_complete":
				# Heroic Cyber-Olympics 4-note fanfare (C5 -> E5 -> G5 -> C6)
				var s_freq: float = 523.25
				if t_norm >= 0.75:
					s_freq = 1046.50
				elif t_norm >= 0.50:
					s_freq = 783.99
				elif t_norm >= 0.25:
					s_freq = 659.25
				phase += s_freq / MIX_RATE
				phase_overtone += (s_freq * 1.5) / MIX_RATE
				sample = (sin(phase * TAU) * 0.78 + sin(phase_overtone * TAU) * 0.22) * env * 0.40
			_:
				phase += 520.0 / MIX_RATE
				sample = sin(phase * TAU) * env * 0.25

		playback.push_frame(Vector2(sample, sample))

	return duration


func _triangle_wave(phase_turns: float) -> float:
	var f: float = fposmod(phase_turns, 1.0)
	return 4.0 * absf(f - 0.5) - 1.0


func _setup_procedural_audio_nodes() -> void:
	# 1. إنشاء مشغل همهمة الجمهور المستمرة برمجياً
	crowd_player = AudioStreamPlayer.new()
	crowd_player.name = "StadiumAmbiencePlayer"
	crowd_player.bus = _safe_bus("Ambience")
	var crowd_stream: AudioStreamGenerator = AudioStreamGenerator.new()
	crowd_stream.mix_rate = CROWD_MIX_RATE
	crowd_stream.buffer_length = CROWD_BUFFER_LENGTH
	crowd_player.stream = crowd_stream
	crowd_player.volume_db = -16.0 # صوت خافت ومريح في الخلفية
	add_child(crowd_player)

	# 2. إنشاء مشغل هتافات تسجيل النقاط برمجياً
	cheer_player = AudioStreamPlayer.new()
	cheer_player.name = "AudioStreamPlayerGenerator"
	cheer_player.bus = _safe_bus("Ambience")
	var cheer_stream: AudioStreamGenerator = AudioStreamGenerator.new()
	cheer_stream.mix_rate = CROWD_MIX_RATE
	cheer_stream.buffer_length = CHEER_BUFFER_LENGTH
	cheer_player.stream = cheer_stream
	cheer_player.volume_db = -6.0
	add_child(cheer_player)

	if DisplayServer.get_name() != "headless":
		crowd_player.play()
		crowd_playback = crowd_player.get_stream_playback() as AudioStreamGeneratorPlayback
		cheer_player.play()
		cheer_playback = cheer_player.get_stream_playback() as AudioStreamGeneratorPlayback


## تشغيل همهمة مدرجات الجمهور الخلفية (Stadium Crowd Murmur)
func play_stadium_ambience() -> void:
	_ambience_active = true
	if crowd_player != null and DisplayServer.get_name() != "headless":
		if not crowd_player.playing:
			crowd_player.play()
		if crowd_playback == null:
			crowd_playback = crowd_player.get_stream_playback() as AudioStreamGeneratorPlayback
	_pump_stadium_ambience()
	print("SynthAudioManager: Playing procedural stadium crowd ambience...")


## إيقاف همهمة الجمهور الخلفية عند الحاجة
func stop_stadium_ambience() -> void:
	_ambience_active = false
	if crowd_player != null and crowd_player.playing:
		crowd_player.stop()
	crowd_playback = null


func _pump_stadium_ambience() -> void:
	if crowd_playback == null:
		return
	var frames_available: int = crowd_playback.get_frames_available()
	if frames_available <= 0:
		return

	for _i: int in range(frames_available):
		var white_l: float = randf_range(-0.18, 0.18)
		var white_r: float = randf_range(-0.18, 0.18)
		_pink_b0 = 0.994 * _pink_b0 + white_l * 0.035
		_pink_b1 = 0.975 * _pink_b1 + white_l * 0.042
		_pink_b2 = 0.940 * _pink_b2 + white_r * 0.055

		_ambience_phase = fposmod(_ambience_phase + 0.22 / CROWD_MIX_RATE, 1.0)
		var swell: float = 0.72 + 0.28 * sin(_ambience_phase * TAU)

		# توليد ضوضاء ناعمة مرشحة تشبه همهمة المدرجات البعيدة
		_ambience_lp_l = lerpf(_ambience_lp_l, (_pink_b0 + _pink_b1) * 0.5, 0.08)
		_ambience_lp_r = lerpf(_ambience_lp_r, (_pink_b0 + _pink_b2) * 0.5, 0.08)
		crowd_playback.push_frame(Vector2(_ambience_lp_l, _ambience_lp_r) * swell * 0.55)


## تشغيل هتاف جماهيري قصير عند تسجيل النقاط أو فوز الفريق (Crowd Cheer Blast)
func play_crowd_cheer() -> void:
	if cheer_player != null and DisplayServer.get_name() != "headless":
		if not cheer_player.playing:
			cheer_player.play()
		cheer_playback = cheer_player.get_stream_playback() as AudioStreamGeneratorPlayback

	var playback: AudioStreamGeneratorPlayback = _get_available_generator_playback()
	if playback == null:
		return

	var duration: float = 0.8
	var frames: int = int(CROWD_MIX_RATE * duration)
	var available: int = playback.get_frames_available()
	var count: int = mini(frames, available)
	if count <= 0:
		return

	for i: int in range(count):
		var t: float = float(i) / CROWD_MIX_RATE
		var env: float = sin((t / duration) * PI) # يرتفع الصوت ثم يتلاشى بنعومة
		var roar: float = randf_range(-0.35, 0.35) + (sin(t * 180.0 * TAU) * 0.15)
		var sample: float = roar * env
		playback.push_frame(Vector2(sample, sample))


## دالة مساعدة لجلب مشغل موجات متاح
func _get_available_generator_playback() -> AudioStreamGeneratorPlayback:
	if cheer_playback != null:
		return cheer_playback
	if cheer_player != null and cheer_player.playing:
		return cheer_player.get_stream_playback() as AudioStreamGeneratorPlayback
	return null
