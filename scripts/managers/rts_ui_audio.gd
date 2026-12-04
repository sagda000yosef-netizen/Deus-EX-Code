class_name RTSUiAudio
extends RefCounted

# cspell:ignore fmod lerpf elif maxf clampi randf
# cspell:disable
## مولّد ومشغّل أصوات الواجهة (Hover / Click / Confirm / Error / Protocol Ready)
## وردود الاتصال التكتيكية للوحدات عند الاختيار وإصدار الأوامر (16-bit PCM AudioStreamWAV).
# cspell:enable

const MIX_RATE: int = 22050
const UI_KEYS: Array[String] = [
	"ui_hover",
	"ui_click",
	"ui_confirm",
	"ui_error",
	"protocol_ready",
	"unit_select_bot",
	"unit_select_heavy",
	"unit_select_drone",
	"unit_select_hero",
	"unit_move_ack",
	"unit_attack_ack",
	"unit_stop_ack",
]

static var _stream_cache: Dictionary = {}
static var _last_hover_ms: int = 0
static var _fallback_player: AudioStreamPlayer = null


static func clear_cache() -> void:
	_stream_cache.clear()
	if _fallback_player != null and is_instance_valid(_fallback_player):
		_fallback_player.stop()
		_fallback_player.stream = null
		_fallback_player.queue_free()
	_fallback_player = null


static func get_stream(key: String) -> AudioStreamWAV:
	if _stream_cache.has(key):
		return _stream_cache[key] as AudioStreamWAV
	var st: AudioStreamWAV = _build_stream(key)
	if st != null:
		_stream_cache[key] = st
	return st


static func _build_stream(key: String) -> AudioStreamWAV:
	var segments: Array[Dictionary] = []
	match key:
		"ui_hover":
			segments = [{"f0": 880.0, "f1": 1120.0, "dur": 0.036, "amp": 0.18, "harm": 0.15}]
		"ui_click":
			segments = [{"f0": 620.0, "f1": 940.0, "dur": 0.055, "amp": 0.28, "harm": 0.25}]
		"ui_confirm":
			segments = [
				{"f0": 523.0, "f1": 540.0, "dur": 0.065, "amp": 0.28, "harm": 0.30},
				{"f0": 784.0, "f1": 810.0, "dur": 0.085, "amp": 0.30, "harm": 0.30},
			]
		"ui_error":
			segments = [{"f0": 220.0, "f1": 165.0, "dur": 0.15, "amp": 0.28, "harm": 0.45}]
		"protocol_ready":
			segments = [
				{"f0": 587.0, "f1": 600.0, "dur": 0.065, "amp": 0.28, "harm": 0.25},
				{"f0": 880.0, "f1": 900.0, "dur": 0.065, "amp": 0.30, "harm": 0.25},
				{"f0": 1175.0, "f1": 1220.0, "dur": 0.095, "amp": 0.32, "harm": 0.25},
			]
		"unit_select_bot":
			segments = [
				{"f0": 560.0, "f1": 640.0, "dur": 0.04, "amp": 0.25, "harm": 0.25},
				{"f0": 680.0, "f1": 740.0, "dur": 0.045, "amp": 0.26, "harm": 0.25},
			]
		"unit_select_heavy":
			segments = [{"f0": 210.0, "f1": 290.0, "dur": 0.11, "amp": 0.32, "harm": 0.40}]
		"unit_select_drone":
			segments = [{"f0": 1080.0, "f1": 1420.0, "dur": 0.075, "amp": 0.22, "harm": 0.20}]
		"unit_select_hero":
			segments = [
				{"f0": 440.0, "f1": 460.0, "dur": 0.04, "amp": 0.28, "harm": 0.30},
				{"f0": 660.0, "f1": 680.0, "dur": 0.04, "amp": 0.30, "harm": 0.30},
				{"f0": 880.0, "f1": 920.0, "dur": 0.055, "amp": 0.32, "harm": 0.30},
			]
		"unit_move_ack":
			segments = [{"f0": 600.0, "f1": 820.0, "dur": 0.105, "amp": 0.28, "harm": 0.25}]
		"unit_attack_ack":
			segments = [
				{"f0": 480.0, "f1": 640.0, "dur": 0.055, "amp": 0.30, "harm": 0.35},
				{"f0": 720.0, "f1": 960.0, "dur": 0.065, "amp": 0.32, "harm": 0.35},
			]
		"unit_stop_ack":
			segments = [{"f0": 700.0, "f1": 460.0, "dur": 0.095, "amp": 0.26, "harm": 0.25}]
		_:
			return null
	return _synthesize_segments(segments)


static func _synthesize_segments(segments: Array[Dictionary]) -> AudioStreamWAV:
	var total_samples: int = 0
	for s: Dictionary in segments:
		total_samples += int(round(float(s["dur"]) * float(MIX_RATE)))
	if total_samples <= 0:
		return null

	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var write_idx: int = 0
	var phase: float = 0.0

	for s: Dictionary in segments:
		var dur: float = float(s["dur"])
		var count: int = int(round(dur * float(MIX_RATE)))
		var f0: float = float(s["f0"])
		var f1: float = float(s["f1"])
		var amp: float = float(s["amp"])
		var harm: float = float(s.get("harm", 0.25))
		var atk: int = maxi(1, int(float(count) * 0.14))
		var rel: int = maxi(1, int(float(count) * 0.45))

		for i: int in range(count):
			var t: float = float(i) / float(maxi(count - 1, 1))
			var freq: float = lerpf(f0, f1, t)
			phase = fmod(phase + TAU * freq / float(MIX_RATE), TAU * 8.0)

			var env: float = 1.0
			if i < atk:
				env = float(i) / float(atk)
			elif i > count - rel:
				env = maxf(0.0, float(count - i) / float(rel))

			var raw: float = (sin(phase) + harm * sin(phase * 2.0)) / (1.0 + harm)
			var sample_i: int = clampi(int(round(raw * amp * env * 32767.0)), -32767, 32767)
			pcm.encode_s16(write_idx * 2, sample_i)
			write_idx += 1

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = pcm
	return wav


static func play_ui(host: Node, key: String, volume_db: float = -6.0) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var tree: SceneTree = null
	if host != null and is_instance_valid(host) and host.is_inside_tree():
		tree = host.get_tree()
	else:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false

	var deck: Node = tree.get_first_node_in_group("rts_audio_deck")
	if deck != null and deck.has_method("play_sfx"):
		return bool(deck.call("play_sfx", key, 0.98, 1.03, volume_db))

	var st: AudioStreamWAV = get_stream(key)
	if st == null:
		return false
	if _fallback_player == null or not is_instance_valid(_fallback_player):
		_fallback_player = AudioStreamPlayer.new()
		_fallback_player.name = "_RTSUiAudioPlayer"
		var bus_name: String = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
		_fallback_player.bus = bus_name
		tree.root.add_child(_fallback_player)
	if not _fallback_player.is_inside_tree():
		return false
	_fallback_player.stream = st
	_fallback_player.volume_db = volume_db
	_fallback_player.pitch_scale = randf_range(0.98, 1.03)
	_fallback_player.play()
	return true


static func attach_to_control_tree(root_ctrl: Node) -> int:
	if root_ctrl == null:
		return 0
	var bound: int = 0
	var stack: Array[Node] = [root_ctrl]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is BaseButton:
			var btn := cur as BaseButton
			if not btn.has_meta("deus_ui_audio_bound"):
				btn.set_meta("deus_ui_audio_bound", true)
				btn.mouse_entered.connect(func() -> void:
					if not is_instance_valid(btn) or btn.disabled or not btn.is_inside_tree():
						return
					var now_ms: int = Time.get_ticks_msec()
					if now_ms - _last_hover_ms < 60:
						return
					_last_hover_ms = now_ms
					play_ui(btn, "ui_hover", -10.0)
				)
				btn.pressed.connect(func() -> void:
					if not is_instance_valid(btn):
						return
					play_ui(btn, "ui_click", -5.0)
				)
				bound += 1
		for child: Node in cur.get_children():
			stack.append(child)
	return bound
