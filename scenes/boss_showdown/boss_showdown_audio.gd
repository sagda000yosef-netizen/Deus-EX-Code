class_name BossShowdownAudio
extends Node
## Self-contained audio controller for Rogue Mecha-Rex Showdown (BGM + SFX pool, leak-free).

signal mute_changed(muted: bool)

const BGM_PATH: String = "res://assets/sounds/bgm/bgm_boss_final_showdown.ogg"
const SFX_PATHS: Dictionary = {
	"click": "res://assets/boss_showdown/sfx/sfx_click.ogg",
	"amber": "res://assets/boss_showdown/sfx/sfx_amber.ogg",
	"demolish": "res://assets/boss_showdown/sfx/sfx_demolish.ogg",
	"hatch": "res://assets/boss_showdown/sfx/sfx_hatch.ogg",
	"fanfare": "res://assets/boss_showdown/sfx/sfx_fanfare.ogg",
}
const SFX_POOL_SIZE: int = 8

var is_muted: bool = false

var _bgm_player: AudioStreamPlayer = null
var _sfx_pool: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _pool_cursor: int = 0
var _last_played_ms: Dictionary = {}


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BossBgmPlayer"
	_bgm_player.bus = _safe_bus("BGM")
	_bgm_player.volume_db = -10.0
	_bgm_player.finished.connect(_on_bgm_finished)
	add_child(_bgm_player)

	for i: int in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "BossSfxPlayer_%d" % i
		p.bus = _safe_bus("SFX")
		p.volume_db = -4.0
		add_child(p)
		_sfx_pool.append(p)

	_preload_audio()
	_start_bgm()


func _exit_tree() -> void:
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
	for p: AudioStreamPlayer in _sfx_pool:
		if p != null:
			p.stop()
			p.stream = null
	_sfx_pool.clear()
	_streams.clear()


func set_muted(muted: bool) -> void:
	is_muted = muted
	if is_muted:
		if _bgm_player != null:
			_bgm_player.stop()
	else:
		_start_bgm()
	mute_changed.emit(is_muted)


func toggle_mute() -> void:
	set_muted(not is_muted)


func play_sfx(sfx_name: String, cooldown_ms: int = 85) -> void:
	if is_muted or not _streams.has(sfx_name) or _sfx_pool.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		return
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_last_played_ms.get(sfx_name, 0))
	if now_ms - prev_ms < cooldown_ms:
		return
	_last_played_ms[sfx_name] = now_ms

	var player: AudioStreamPlayer = _sfx_pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _sfx_pool.size()
	player.stream = _streams[sfx_name] as AudioStream
	player.pitch_scale = randf_range(0.95, 1.06)
	player.play()


func _safe_bus(bus_name: String) -> String:
	return bus_name if AudioServer.get_bus_index(bus_name) != -1 else "Master"


func _preload_audio() -> void:
	for key: Variant in SFX_PATHS.keys():
		var path: String = str(SFX_PATHS[key])
		if ResourceLoader.exists(path):
			_streams[str(key)] = load(path) as AudioStream


func _start_bgm() -> void:
	if is_muted or _bgm_player == null or not ResourceLoader.exists(BGM_PATH):
		return
	if _bgm_player.stream == null:
		_bgm_player.stream = load(BGM_PATH) as AudioStream
	if DisplayServer.get_name() == "headless":
		return
	if _bgm_player.stream != null and not _bgm_player.playing:
		_bgm_player.play()


func _on_bgm_finished() -> void:
	if not is_muted and _bgm_player != null and DisplayServer.get_name() != "headless":
		_bgm_player.play()
