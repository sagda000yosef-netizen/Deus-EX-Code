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
const RECHARGE_THROTTLE_MSEC: int = 280
const CHEER_THROTTLE_MSEC: int = 1800

var crowd_player: AudioStreamPlayer
var cheer_player: AudioStreamPlayer
var crowd_playback: AudioStreamGeneratorPlayback
var cheer_playback: AudioStreamGeneratorPlayback

var _players: Array[AudioStreamPlayer] = []
var _active_timers: Array[float] = []
var _next_player_idx: int = 0
var _last_recharge_sfx_msec: int = 0
var _last_cheer_msec: int = 0

var _ambience_active: bool = false
var _ambience_phase: float = 0.0
var _pink_b0: float = 0.0
var _pink_b1: float = 0.0
var _pink_b2: float = 0.0
var _ambience_lp_l: float = 0.0
var _ambience_lp_r: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	for i: int in range(PLAYER_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SynthChannel_%d" % i
		var gen: AudioStreamGenerator = AudioStreamGenerator.new()
		gen.mix_rate = MIX_RATE
		gen.buffer_length = BUFFER_LENGTH
		player.stream = gen
		player.volume_db = -9.0
		add_child(player)
		_players.append(player)
		_active_timers.append(0.0)

	_setup_procedural_audio_nodes()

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

	if DisplayServer.get_name() != "headless":
		play_stadium_ambience()


func _exit_tree() -> void:
	stop_stadium_ambience()
	crowd_playback = null
	cheer_playback = null
	if crowd_player != null:
		if crowd_player.playing:
			crowd_player.stop()
		crowd_player.stream = null
	if cheer_player != null:
		if cheer_player.playing:
			cheer_player.stop()
		cheer_player.stream = null
	for p: AudioStreamPlayer in _players:
		if p != null:
			if p.playing:
				p.stop()
			p.stream = null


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


func _on_player_agent_deployed(_custom_config: Dictionary) -> void:
	play_sfx("match_whistle")


func play_sfx(sfx_type: String) -> void:
	if sfx_type == "recharge_tick":
		var now_msec: int = Time.get_ticks_msec()
		if now_msec - _last_recharge_sfx_msec < RECHARGE_THROTTLE_MSEC:
			return
		_last_recharge_sfx_msec = now_msec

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
	var crowd_stream: AudioStreamGenerator = AudioStreamGenerator.new()
	crowd_stream.mix_rate = CROWD_MIX_RATE
	crowd_stream.buffer_length = CROWD_BUFFER_LENGTH
	crowd_player.stream = crowd_stream
	crowd_player.volume_db = -16.0 # صوت خافت ومريح في الخلفية
	add_child(crowd_player)

	# 2. إنشاء مشغل هتافات تسجيل النقاط برمجياً
	cheer_player = AudioStreamPlayer.new()
	cheer_player.name = "AudioStreamPlayerGenerator"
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
