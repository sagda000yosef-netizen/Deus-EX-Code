class_name RTSAudioDeck
extends Node

## مكتب الصوت والموسيقى الكلاسيكي بطابع ألعاب الـ RTS لعام 1998–1999 (Dune 2000 / Industrial Sci-Fi).
## يدير الموسيقى الخلفية المتكررة + قناة المؤثرات متعددة الأصوات + لوحة تحكم صوتية مدمجة في الشريط العلوي.

const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")

const TRACKS: Array[Dictionary] = [
	{"id": "dune_1999", "title": "🎵 1999 Desert Industrial", "path": "res://assets/sounds/rts_1999/bgm_dune_industrial_1999.wav"},
	{"id": "recon_1999", "title": "🎵 1999 Sector Recon", "path": "res://assets/sounds/rts_1999/bgm_sector_recon_1999.wav"},
	{"id": "synthwave", "title": "🎵 Cyber Synthwave", "path": "res://assets/sounds/bgm/cyber_olympics_synthwave.wav"},
	{"id": "cyber_tactical", "title": "🎵 Cyber Tactical Combat", "path": "res://assets/sounds/bgm/bgm_cyber_tactical_combat.ogg"},
	{"id": "action_assault", "title": "🎵 Action Assault Anthem", "path": "res://assets/sounds/bgm/bgm_action_assault_anthem.ogg"},
	{"id": "command_briefing", "title": "🎵 Command Briefing Tension", "path": "res://assets/sounds/bgm/bgm_command_briefing_tension.ogg"},
	{"id": "boss_showdown", "title": "🎵 Boss Final Showdown", "path": "res://assets/sounds/bgm/bgm_boss_final_showdown.ogg"},
	{"id": "aerial_dogfight", "title": "🎵 Aerial Dogfight Rush", "path": "res://assets/sounds/bgm/bgm_aerial_dogfight_rush.ogg"},
	{"id": "victory_fanfare", "title": "🎵 Victory Heroic Fanfare", "path": "res://assets/sounds/bgm/bgm_victory_heroic_fanfare.ogg"},
]

const SFX_MAP: Dictionary = {
	"build": "res://assets/sounds/rts_1999/sfx_build_complete.wav",
	"unit_ready": "res://assets/sounds/rts_1999/sfx_unit_ready.wav",
	"move": "res://assets/sounds/rts_1999/sfx_move_order.wav",
	"laser": "res://assets/sounds/rts_1999/sfx_laser_pulse.wav",
	"radar": "res://assets/sounds/rts_1999/sfx_radar_ping.wav",
	"upgrade": "res://assets/sounds/rts_1999/sfx_upgrade_done.wav",
}

const SFX_GROUPS: Dictionary = {
	"build": {"paths": ["res://assets/sounds/rts_1999/sfx_build_complete.wav"], "bus": "SFX", "pitch_min": 0.98, "pitch_max": 1.03},
	"unit_ready": {"paths": ["res://assets/sounds/rts_1999/sfx_unit_ready.wav"], "bus": "SFX", "pitch_min": 0.98, "pitch_max": 1.02},
	"move": {"paths": ["res://assets/sounds/rts_1999/sfx_move_order.wav"], "bus": "SFX", "pitch_min": 0.96, "pitch_max": 1.05},
	"radar": {"paths": ["res://assets/sounds/rts_1999/sfx_radar_ping.wav"], "bus": "SFX", "pitch_min": 0.98, "pitch_max": 1.04},
	"upgrade": {"paths": ["res://assets/sounds/rts_1999/sfx_upgrade_done.wav"], "bus": "SFX", "pitch_min": 0.98, "pitch_max": 1.03},
	"laser": {
		"paths": [
			"res://assets/sounds/weapons/sfx_laser_beam_01.wav",
			"res://assets/sounds/weapons/sfx_laser_beam_02.wav",
			"res://assets/sounds/rts_1999/sfx_laser_pulse.wav",
		],
		"bus": "Weapons",
		"pitch_min": 0.96,
		"pitch_max": 1.05,
		"gain_db": 1.5,
	},
	"laser_beam": {
		"paths": [
			"res://assets/sounds/weapons/sfx_laser_beam_01.wav",
			"res://assets/sounds/weapons/sfx_laser_beam_02.wav",
		],
		"bus": "Weapons",
		"pitch_min": 0.96,
		"pitch_max": 1.05,
		"gain_db": 1.5,
	},
	"baton": {
		"paths": [
			"res://assets/sounds/weapons/sfx_baton_strike_01.wav",
			"res://assets/sounds/weapons/sfx_baton_strike_02.wav",
			"res://assets/sounds/weapons/sfx_baton_strike_03.wav",
		],
		"bus": "Weapons",
		"pitch_min": 0.94,
		"pitch_max": 1.08,
		"gain_db": 1.5,
	},
	"kinetic_strike": {
		"paths": [
			"res://assets/sounds/weapons/sfx_baton_strike_01.wav",
			"res://assets/sounds/weapons/sfx_baton_strike_02.wav",
			"res://assets/sounds/weapons/sfx_baton_strike_03.wav",
		],
		"bus": "Weapons",
		"pitch_min": 0.94,
		"pitch_max": 1.08,
		"gain_db": 1.5,
	},
	"rifle": {
		"paths": [
			"res://assets/sounds/weapons/sfx_rapid_pulse_01.wav",
			"res://assets/sounds/weapons/sfx_rapid_pulse_02.wav",
			"res://assets/sounds/weapons/sfx_rapid_pulse_03.wav",
		],
		"bus": "Weapons",
		"pitch_min": 0.92,
		"pitch_max": 1.08,
		"gain_db": 1.8,
	},
	"rapid_shot": {
		"paths": [
			"res://assets/sounds/weapons/sfx_rapid_pulse_01.wav",
			"res://assets/sounds/weapons/sfx_rapid_pulse_02.wav",
			"res://assets/sounds/weapons/sfx_rapid_pulse_03.wav",
		],
		"bus": "Weapons",
		"pitch_min": 0.92,
		"pitch_max": 1.08,
		"gain_db": 1.5,
	},
	"weapon_switch": {"paths": ["res://assets/sounds/weapons/sfx_weapon_switch.wav"], "bus": "Weapons", "pitch_min": 0.97, "pitch_max": 1.04},
	"sync_hit": {
		"paths": [
			"res://assets/sounds/weapons/sfx_sync_hit_01.wav",
			"res://assets/sounds/weapons/sfx_sync_hit_02.wav",
		],
		"bus": "Weapons",
		"pitch_min": 0.93,
		"pitch_max": 1.08,
	},
	"hero_jump": {"paths": ["res://assets/sounds/weapons/sfx_hero_jump.wav"], "bus": "SFX", "pitch_min": 0.95, "pitch_max": 1.06},
	"hero_land": {"paths": ["res://assets/sounds/weapons/sfx_hero_land.wav"], "bus": "SFX", "pitch_min": 0.92, "pitch_max": 1.08},
	"standby": {"paths": ["res://assets/sounds/weapons/sfx_standby_enter.wav"], "bus": "SFX", "pitch_min": 0.98, "pitch_max": 1.02},
	"kinetic_push": {"paths": ["res://assets/sounds/gadgets/sfx_kinetic_push.wav"], "bus": "Weapons", "pitch_min": 0.95, "pitch_max": 1.05},
	"tank_cannon": {"paths": ["res://assets/sounds/gadgets/sfx_kinetic_push.wav"], "bus": "Weapons", "pitch_min": 0.88, "pitch_max": 0.98, "gain_db": 2.0},
	"tank_impact": {
		"paths": [
			"res://assets/sounds/weapons/sfx_sync_hit_01.wav",
			"res://assets/sounds/weapons/sfx_sync_hit_02.wav",
		],
		"bus": "Weapons",
		"pitch_min": 0.62,
		"pitch_max": 0.74,
	},
	"light_barrier": {"paths": ["res://assets/sounds/gadgets/sfx_light_barrier.wav"], "bus": "SFX", "pitch_min": 0.97, "pitch_max": 1.04},
	"logic_scramble": {"paths": ["res://assets/sounds/gadgets/sfx_logic_scramble.wav"], "bus": "SFX", "pitch_min": 0.96, "pitch_max": 1.06},
	"plasma_burst": {"paths": ["res://assets/sounds/tactical_pack/sfx_plasma_rifle_burst.wav"], "bus": "Weapons", "pitch_min": 0.95, "pitch_max": 1.05},
	"heavy_cannon": {"paths": ["res://assets/sounds/tactical_pack/sfx_heavy_cannon_fire.wav"], "bus": "Weapons", "pitch_min": 0.94, "pitch_max": 1.04},
	"shield_impact": {"paths": ["res://assets/sounds/tactical_pack/sfx_energy_shield_impact.wav"], "bus": "Weapons", "pitch_min": 0.95, "pitch_max": 1.06},
	"emp_blast": {"paths": ["res://assets/sounds/tactical_pack/sfx_tactical_emp_blast.wav"], "bus": "Weapons", "pitch_min": 0.96, "pitch_max": 1.04},
	"missile_launch": {"paths": ["res://assets/sounds/tactical_pack/sfx_missile_launch_whoosh.wav"], "bus": "Weapons", "pitch_min": 0.95, "pitch_max": 1.05},
	"sniper_railgun": {"paths": ["res://assets/sounds/tactical_pack/sfx_sniper_railgun_shot.wav"], "bus": "Weapons", "pitch_min": 0.96, "pitch_max": 1.04},
	"jet_flyby": {"paths": ["res://assets/sounds/tactical_pack/sfx_fighter_jet_flyby.wav"], "bus": "SFX", "pitch_min": 0.96, "pitch_max": 1.04},
	"drone_hover": {"paths": ["res://assets/sounds/tactical_pack/sfx_recon_drone_hover.wav"], "bus": "SFX", "pitch_min": 0.97, "pitch_max": 1.03},
	"dropship_land": {"paths": ["res://assets/sounds/tactical_pack/sfx_dropship_landing.wav"], "bus": "SFX", "pitch_min": 0.97, "pitch_max": 1.03},
	"heli_pass": {"paths": ["res://assets/sounds/tactical_pack/sfx_helicopter_rotor_pass.wav"], "bus": "SFX", "pitch_min": 0.96, "pitch_max": 1.04},
	"hover_tank": {"paths": ["res://assets/sounds/tactical_pack/sfx_hover_tank_glide.wav"], "bus": "SFX", "pitch_min": 0.96, "pitch_max": 1.04},
	"mech_step": {"paths": ["res://assets/sounds/tactical_pack/sfx_mech_heavy_footstep.wav"], "bus": "SFX", "pitch_min": 0.92, "pitch_max": 1.06},
	"vo_ar_attack": {"paths": ["res://assets/sounds/tactical_pack/vo_ar_commander_attack.wav"], "bus": "Voice", "pitch_min": 0.99, "pitch_max": 1.01},
	"vo_ar_sync": {"paths": ["res://assets/sounds/tactical_pack/vo_ar_ai_sync_complete.wav"], "bus": "Voice", "pitch_min": 0.99, "pitch_max": 1.01},
	"vo_en_advance": {"paths": ["res://assets/sounds/tactical_pack/vo_commander_move_out.wav"], "bus": "Voice", "pitch_min": 0.99, "pitch_max": 1.01},
	"vo_en_online": {"paths": ["res://assets/sounds/tactical_pack/vo_ai_system_online.wav"], "bus": "Voice", "pitch_min": 0.99, "pitch_max": 1.01},
}

const SFX_POOL_SIZE: int = 16
const SPATIAL_POOL_SIZE: int = 14

var current_track_index: int = 0
var is_muted: bool = false
var bgm_volume_linear: float = 0.58
var sfx_volume_linear: float = 0.80
var weapons_volume_linear: float = 0.95

var _bgm_player: AudioStreamPlayer = null
var _bgm_watchdog_timer: float = 0.0
var _headless: bool = false
var _sfx_players: Array[AudioStreamPlayer] = []
var _spatial_players: Array[AudioStreamPlayer2D] = []
var _sfx_cursor: int = 0
var _spatial_cursor: int = 0
var _sfx_cache: Dictionary = {}
var _sfx_group_meta: Dictionary = {}
var _last_variant_idx: Dictionary = {}
var _last_comms_ms: int = 0
var _bound_hero: Node = null

var _deck_panel: PanelContainer = null
var _track_label: Label = null
var _mute_btn: Button = null


class UnitRadioCallout:
	extends Node2D

	var text_ar: String = ""
	var col: Color = Color("#00D4FF")
	var _age: float = 0.0
	var _dur: float = 0.90

	func _ready() -> void:
		z_index = 45

	func _process(delta: float) -> void:
		_age += delta
		position.y -= 24.0 * delta
		if _age >= _dur:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var a: float = clampf(1.0 - (_age / _dur), 0.0, 1.0)
		var fnt: Font = DeusUiKit.arabic_font()
		if fnt == null:
			fnt = ThemeDB.fallback_font
		if fnt != null:
			draw_string_outline(fnt, Vector2(-70.0, 0.0), text_ar, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 11, 3, Color(0.0, 0.0, 0.0, a * 0.8))
			draw_string(fnt, Vector2(-70.0, 0.0), text_ar, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 11, Color(col.r, col.g, col.b, a))


func _safe_bus(bus_name: String) -> String:
	return bus_name if AudioServer.get_bus_index(bus_name) != -1 else "Master"


func _ready() -> void:
	add_to_group("rts_audio_deck")
	process_mode = Node.PROCESS_MODE_ALWAYS
	# في وضع headless (اختبارات/CI) نبني المشغلات لكن لا نبدأ تشغيل BGM — لا جهاز صوت أصلاً.
	_headless = DisplayServer.get_name() == "headless"
	_ensure_bgm_bus_unmuted()
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMPlayer1999"
	_bgm_player.bus = _safe_bus("BGM")
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.finished.connect(_on_bgm_finished)
	add_child(_bgm_player)

	for i: int in range(SFX_POOL_SIZE):
		var sp := AudioStreamPlayer.new()
		sp.name = "SFXChannel_%d" % i
		sp.bus = _safe_bus("SFX")
		add_child(sp)
		_sfx_players.append(sp)

	for i: int in range(SPATIAL_POOL_SIZE):
		var sp2d := AudioStreamPlayer2D.new()
		sp2d.name = "SpatialSFXChannel_%d" % i
		sp2d.bus = _safe_bus("Weapons")
		sp2d.max_distance = 2800.0
		sp2d.attenuation = 0.65
		add_child(sp2d)
		_spatial_players.append(sp2d)

	for k: String in SFX_GROUPS.keys():
		var cfg: Dictionary = SFX_GROUPS[k]
		var streams: Array[AudioStream] = []
		var paths: Array = cfg.get("paths", [])
		for p_var: Variant in paths:
			var p: String = str(p_var)
			if ResourceLoader.exists(p):
				var st: AudioStream = load(p) as AudioStream
				if st != null:
					streams.append(st)
		if not streams.is_empty():
			_sfx_cache[k] = streams
			_sfx_group_meta[k] = cfg

	for k: String in SFX_MAP.keys():
		if _sfx_cache.has(k):
			continue
		var p: String = str(SFX_MAP[k])
		if ResourceLoader.exists(p):
			var st: AudioStream = load(p) as AudioStream
			if st != null:
				var fallback_arr: Array[AudioStream] = [st]
				_sfx_cache[k] = fallback_arr
				_sfx_group_meta[k] = {"bus": "SFX", "pitch_min": 0.98, "pitch_max": 1.03}

	for ui_key: String in UI_AUDIO.UI_KEYS:
		var ui_st: AudioStreamWAV = UI_AUDIO.get_stream(ui_key)
		if ui_st != null:
			var ui_arr: Array[AudioStream] = [ui_st]
			_sfx_cache[ui_key] = ui_arr
			var p_min: float = 0.96 if ui_key.begins_with("unit_") else 0.98
			var p_max: float = 1.06 if ui_key.begins_with("unit_") else 1.03
			_sfx_group_meta[ui_key] = {"bus": "SFX", "pitch_min": p_min, "pitch_max": p_max}

	_apply_volumes()
	set_track(0)


## إيقاف المشغلات وتفريغ موارد الصوت قبل مغادرة الشجرة (يمنع بقاء AudioStreamWAV).
func _exit_tree() -> void:
	is_muted = true
	if _bgm_player != null and is_instance_valid(_bgm_player):
		if _bgm_player.is_inside_tree():
			_bgm_player.stop()
		_bgm_player.stream = null
	for sp: AudioStreamPlayer in _sfx_players:
		if is_instance_valid(sp):
			if sp.is_inside_tree():
				sp.stop()
			sp.stream = null
	for sp2d: AudioStreamPlayer2D in _spatial_players:
		if is_instance_valid(sp2d):
			if sp2d.is_inside_tree():
				sp2d.stop()
			sp2d.stream = null
	_sfx_cache.clear()
	_sfx_group_meta.clear()


func _process(delta: float) -> void:
	if _headless or is_muted or _bgm_player == null or _bgm_player.stream == null:
		return
	_bgm_watchdog_timer += delta
	if _bgm_watchdog_timer >= 0.8:
		_bgm_watchdog_timer = 0.0
		if not _bgm_player.playing:
			_ensure_bgm_bus_unmuted()
			_bgm_player.play()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		if not _headless and not is_muted and _bgm_player != null and _bgm_player.stream != null:
			_ensure_bgm_bus_unmuted()
			if not _bgm_player.playing:
				_bgm_player.play()


func _ensure_bgm_bus_unmuted() -> void:
	var bgm_idx: int = AudioServer.get_bus_index(_safe_bus("BGM"))
	if bgm_idx >= 0 and AudioServer.get_bus_volume_db(bgm_idx) > -70.0:
		AudioServer.set_bus_mute(bgm_idx, false)


static func enable_stream_loop(st: AudioStream) -> void:
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamWAV:
		var w := st as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		var end_sample: int = int(round(w.get_length() * float(maxi(w.mix_rate, 1))))
		if end_sample > 0:
			w.loop_end = end_sample


func mount_ui(top_bar_hbox: HBoxContainer, hud_root: Control) -> void:
	if top_bar_hbox != null:
		var btn := Button.new()
		btn.name = "AudioDeckButton"
		btn.text = "🔊 الصوت"
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(toggle_deck_panel)
		top_bar_hbox.add_child(btn)

	if hud_root == null:
		return

	_deck_panel = PanelContainer.new()
	_deck_panel.name = "RTSAudioDeckPanel"
	_deck_panel.visible = false
	_deck_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_deck_panel.offset_left = -290.0
	_deck_panel.offset_top = 48.0
	_deck_panel.offset_right = -10.0
	_deck_panel.offset_bottom = 268.0

	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.08, 0.16, 0.92)
	st.border_color = Color("#00D4FF")
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 10.0
	st.content_margin_right = 10.0
	st.content_margin_top = 8.0
	st.content_margin_bottom = 8.0
	_deck_panel.add_theme_stylebox_override("panel", st)
	hud_root.add_child(_deck_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_deck_panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "🎛️ مكتب الصوت الكلاسيكي (1999 RTS)"
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.add_theme_color_override("font_color", Color("#00D4FF"))
	vb.add_child(hdr)

	_track_label = Label.new()
	_track_label.text = str(TRACKS[current_track_index]["title"])
	_track_label.add_theme_font_size_override("font_size", 11)
	_track_label.add_theme_color_override("font_color", Color("#FDE047"))
	vb.add_child(_track_label)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 6)
	vb.add_child(ctrl_row)

	var next_btn := Button.new()
	next_btn.text = "⏭️ تبديل الموسيقى"
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.pressed.connect(next_track)
	ctrl_row.add_child(next_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "🔇 كتم"
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.pressed.connect(toggle_mute)
	ctrl_row.add_child(_mute_btn)

	var bgm_lbl := Label.new()
	bgm_lbl.text = "مستوى الموسيقى (BGM):"
	bgm_lbl.add_theme_font_size_override("font_size", 10)
	vb.add_child(bgm_lbl)

	var bgm_slider := HSlider.new()
	bgm_slider.min_value = 0.0
	bgm_slider.max_value = 1.0
	bgm_slider.step = 0.05
	bgm_slider.value = bgm_volume_linear
	bgm_slider.value_changed.connect(set_bgm_volume)
	vb.add_child(bgm_slider)

	var sfx_lbl := Label.new()
	sfx_lbl.text = "مستوى المؤثرات (SFX):"
	sfx_lbl.add_theme_font_size_override("font_size", 10)
	vb.add_child(sfx_lbl)

	var sfx_slider := HSlider.new()
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 1.0
	sfx_slider.step = 0.05
	sfx_slider.value = sfx_volume_linear
	sfx_slider.value_changed.connect(set_sfx_volume)
	vb.add_child(sfx_slider)

	var wpn_lbl := Label.new()
	wpn_lbl.text = "مستوى الأسلحة (Weapons):"
	wpn_lbl.add_theme_font_size_override("font_size", 10)
	vb.add_child(wpn_lbl)

	var wpn_slider := HSlider.new()
	wpn_slider.min_value = 0.0
	wpn_slider.max_value = 1.0
	wpn_slider.step = 0.05
	wpn_slider.value = weapons_volume_linear
	wpn_slider.value_changed.connect(set_weapons_volume)
	vb.add_child(wpn_slider)

	if top_bar_hbox != null:
		UI_AUDIO.attach_to_control_tree(top_bar_hbox)
	if hud_root != null:
		call_deferred("_attach_ui_audio_tree", hud_root)


func _attach_ui_audio_tree(target: Node) -> void:
	if target != null and is_instance_valid(target):
		UI_AUDIO.attach_to_control_tree(target)


func bind_stage_signals(building_mgr: Node, selection_mgr: Node, progression_tree: Node = null, hero: Node = null) -> void:
	if building_mgr != null:
		if building_mgr.has_signal("building_placed") and not building_mgr.is_connected("building_placed", _on_building_placed):
			building_mgr.connect("building_placed", _on_building_placed)
		if building_mgr.has_signal("unit_produced") and not building_mgr.is_connected("unit_produced", _on_unit_produced):
			building_mgr.connect("unit_produced", _on_unit_produced)
	if selection_mgr != null:
		if selection_mgr.has_signal("selection_updated") and not selection_mgr.is_connected("selection_updated", _on_selection_updated):
			selection_mgr.connect("selection_updated", _on_selection_updated)
		if selection_mgr.has_signal("move_order_issued") and not selection_mgr.is_connected("move_order_issued", _on_move_order_issued):
			selection_mgr.connect("move_order_issued", _on_move_order_issued)
		if selection_mgr.has_signal("attack_move_order_issued") and not selection_mgr.is_connected("attack_move_order_issued", _on_attack_move_order_issued):
			selection_mgr.connect("attack_move_order_issued", _on_attack_move_order_issued)
		if selection_mgr.has_signal("attack_order_issued") and not selection_mgr.is_connected("attack_order_issued", _on_attack_order_issued):
			selection_mgr.connect("attack_order_issued", _on_attack_order_issued)
		if selection_mgr.has_signal("stop_order_issued") and not selection_mgr.is_connected("stop_order_issued", _on_stop_order_issued):
			selection_mgr.connect("stop_order_issued", _on_stop_order_issued)
	if progression_tree != null:
		if progression_tree.has_signal("building_upgraded") and not progression_tree.is_connected("building_upgraded", _on_building_upgraded):
			progression_tree.connect("building_upgraded", _on_building_upgraded)
		if progression_tree.has_signal("skill_researched") and not progression_tree.is_connected("skill_researched", _on_skill_researched):
			progression_tree.connect("skill_researched", _on_skill_researched)
	if hero != null:
		bind_hero(hero)
	else:
		call_deferred("_auto_bind_hero")


func _on_building_placed(_b: Node2D, _id: String, _c: Vector2i) -> void:
	play_sfx("build")


func _on_unit_produced(_u: Node2D, _id: String) -> void:
	play_sfx("unit_ready")


func _on_building_upgraded(_id: String, _lv: int, _eff: String) -> void:
	play_sfx("upgrade")


func _on_skill_researched(_id: String, _t: String) -> void:
	play_sfx("upgrade")


func _allow_comms_burst() -> bool:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_comms_ms < 240:
		return false
	_last_comms_ms = now_ms
	return true


func _spawn_radio_callout(world_pos: Vector2, text_ar: String, col: Color) -> void:
	if _headless or text_ar.is_empty():
		return
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var c := UnitRadioCallout.new()
	c.global_position = world_pos + Vector2(0.0, -34.0)
	c.text_ar = text_ar
	c.col = col
	parent_node.add_child(c)


func _on_selection_updated(selected_units: Array) -> void:
	if selected_units.is_empty() or not _allow_comms_burst():
		return
	var lead: Node2D = null
	for u: Variant in selected_units:
		# typeof() قبل `is Node2D` — قد تحمل القائمة مراجع محرَّرة من موجة سابقة
		if typeof(u) != TYPE_OBJECT or not is_instance_valid(u) or not (u is Node2D):
			continue
		lead = u as Node2D
		break
	if lead == null:
		return
	var sfx_key: String = "unit_select_bot"
	var callout: String = "وحدة جاهزة"
	var col: Color = Color("#00D4FF")
	if lead.is_in_group("deus_hero"):
		sfx_key = "unit_select_hero"
		callout = "القائد على الخط"
		col = Color("#00FFA3")
	else:
		var u_class: String = str(lead.call("get_unit_class")) if lead.has_method("get_unit_class") else "infantry_robot"
		if u_class == "medium_tank":
			sfx_key = "unit_select_heavy"
			callout = "المدرعة جاهزة"
			col = Color("#F59E0B")
		elif u_class == "recon":
			sfx_key = "unit_select_drone"
			callout = "الاستطلاع متصل"
			col = Color("#38BDF8")
	play_sfx(sfx_key, -1.0, -1.0, -2.0)
	_spawn_radio_callout(lead.global_position, callout, col)


func _on_move_order_issued(world_target: Vector2, unit_count: int) -> void:
	play_sfx("move")
	if unit_count > 0 and _allow_comms_burst():
		play_sfx("unit_move_ack", -1.0, -1.0, -3.0)
		_spawn_radio_callout(world_target, "تم التوجيه", Color("#00FFA3"))


func _on_attack_order_issued(enemy: Node2D, unit_count: int) -> void:
	if unit_count > 0 and _allow_comms_burst():
		play_sfx("unit_attack_ack", -1.0, -1.0, -2.0)
		if enemy != null and is_instance_valid(enemy):
			_spawn_radio_callout(enemy.global_position, "تأمين الهدف!", Color("#FB923C"))


func _on_attack_move_order_issued(world_target: Vector2, unit_count: int) -> void:
	if unit_count > 0 and _allow_comms_burst():
		play_sfx("unit_attack_ack", -1.0, -1.0, -2.0)
		_spawn_radio_callout(world_target, "تقدّم واشتباك!", Color("#F97316"))


func _on_stop_order_issued(unit_count: int) -> void:
	if unit_count > 0 and _allow_comms_burst():
		play_sfx("unit_stop_ack", -1.0, -1.0, -3.0)


func _auto_bind_hero() -> void:
	if _bound_hero != null and is_instance_valid(_bound_hero):
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var hero: Node = tree.get_first_node_in_group("deus_hero")
	if hero != null:
		bind_hero(hero)


func bind_hero(hero: Node) -> void:
	if hero == null or not is_instance_valid(hero) or _bound_hero == hero:
		return
	_bound_hero = hero
	if hero.has_signal("weapon_fired") and not hero.is_connected("weapon_fired", _on_hero_weapon_fired):
		hero.connect("weapon_fired", _on_hero_weapon_fired)
	if hero.has_signal("weapon_changed") and not hero.is_connected("weapon_changed", _on_hero_weapon_changed):
		hero.connect("weapon_changed", _on_hero_weapon_changed)
	if hero.has_signal("hero_jumped") and not hero.is_connected("hero_jumped", _on_hero_jumped):
		hero.connect("hero_jumped", _on_hero_jumped)
	if hero.has_signal("hero_landed") and not hero.is_connected("hero_landed", _on_hero_landed):
		hero.connect("hero_landed", _on_hero_landed)
	if hero.has_signal("standby_changed") and not hero.is_connected("standby_changed", _on_hero_standby_changed):
		hero.connect("standby_changed", _on_hero_standby_changed)


func _on_hero_weapon_fired(weapon_id: String, _world_pos: Vector2, hit_enemy: bool) -> void:
	var mapped_id: String = weapon_id
	match weapon_id:
		"baton":
			mapped_id = "baton"
		"rifle":
			mapped_id = "rifle"
		"laser":
			mapped_id = "laser_beam"
	play_sfx(mapped_id, -1.0, -1.0, 2.0)
	if hit_enemy:
		play_sfx("sync_hit", -1.0, -1.0, -1.0)


func _on_hero_weapon_changed(_idx: int, _name_ar: String) -> void:
	play_sfx("weapon_switch")


func _on_hero_jumped(world_pos: Vector2) -> void:
	play_sfx_at("hero_jump", world_pos)


func _on_hero_landed(world_pos: Vector2) -> void:
	play_sfx_at("hero_land", world_pos)


func _on_hero_standby_changed(_unit: Node2D, is_standby: bool) -> void:
	if is_standby:
		play_sfx("standby")


func toggle_deck_panel() -> void:
	if _deck_panel != null:
		_deck_panel.visible = not _deck_panel.visible


func is_deck_open() -> bool:
	return _deck_panel != null and _deck_panel.visible


func set_track(idx: int) -> bool:
	current_track_index = posmod(idx, TRACKS.size())
	var entry: Dictionary = TRACKS[current_track_index]
	var p: String = str(entry["path"])
	if _track_label != null:
		_track_label.text = str(entry["title"])
	if _bgm_player != null and ResourceLoader.exists(p):
		var st: AudioStream = load(p) as AudioStream
		if st != null:
			enable_stream_loop(st)
			_bgm_player.stream = st
			if _headless:
				return true
			if not is_muted:
				_ensure_bgm_bus_unmuted()
				_bgm_player.play()
			return true
	return false


func next_track() -> void:
	set_track(current_track_index + 1)


func toggle_mute() -> void:
	is_muted = not is_muted
	if _mute_btn != null:
		_mute_btn.text = "🔊 تشغيل" if is_muted else "🔇 كتم"
	if _bgm_player != null:
		if is_muted:
			_bgm_player.stop()
		elif _bgm_player.stream != null:
			_bgm_player.play()
	_apply_volumes()


func set_bgm_volume(val: float) -> void:
	bgm_volume_linear = clampf(val, 0.0, 1.0)
	_apply_volumes()


func set_sfx_volume(val: float) -> void:
	sfx_volume_linear = clampf(val, 0.0, 1.0)
	_apply_volumes()


func set_weapons_volume(val: float) -> void:
	weapons_volume_linear = clampf(val, 0.0, 1.0)
	_apply_volumes()


func _pick_variant_stream(sfx_name: String) -> AudioStream:
	if not _sfx_cache.has(sfx_name):
		return null
	var entry: Variant = _sfx_cache[sfx_name]
	if entry is Array:
		var arr: Array = entry as Array
		if arr.is_empty():
			return null
		if arr.size() == 1:
			return arr[0] as AudioStream
		var prev: int = int(_last_variant_idx.get(sfx_name, -1))
		var idx: int = randi() % arr.size()
		if idx == prev:
			idx = (idx + 1 + (randi() % maxi(1, arr.size() - 1))) % arr.size()
		_last_variant_idx[sfx_name] = idx
		return arr[idx] as AudioStream
	return entry as AudioStream


func _compute_pitch(sfx_name: String, pitch_min: float, pitch_max: float) -> float:
	var meta: Dictionary = _sfx_group_meta.get(sfx_name, {})
	var p_min: float = pitch_min if pitch_min > 0.0 else float(meta.get("pitch_min", 0.98))
	var p_max: float = pitch_max if pitch_max > 0.0 else float(meta.get("pitch_max", 1.03))
	if p_max < p_min:
		p_max = p_min
	return randf_range(p_min, p_max)


func _bus_volume_db(bus_name: String, offset_db: float = 0.0) -> float:
	if is_muted:
		return -80.0
	var lin: float = weapons_volume_linear if bus_name == "Weapons" else sfx_volume_linear
	if lin <= 0.01:
		return -80.0
	return linear_to_db(lin) + offset_db


func play_sfx(sfx_name: String, pitch_min: float = -1.0, pitch_max: float = -1.0, volume_offset_db: float = 0.0) -> bool:
	if is_muted or _sfx_players.is_empty():
		return false
	var stream: AudioStream = _pick_variant_stream(sfx_name)
	if stream == null:
		return false

	var sp: AudioStreamPlayer = null
	for candidate: AudioStreamPlayer in _sfx_players:
		if not candidate.playing:
			sp = candidate
			break
	if sp == null:
		sp = _sfx_players[_sfx_cursor % _sfx_players.size()]
		_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
		sp.stop()

	var meta: Dictionary = _sfx_group_meta.get(sfx_name, {})
	var target_bus: String = str(meta.get("bus", "SFX"))
	var gain_db: float = float(meta.get("gain_db", 0.0))
	sp.bus = _safe_bus(target_bus)
	sp.stream = stream
	sp.pitch_scale = _compute_pitch(sfx_name, pitch_min, pitch_max)
	sp.volume_db = _bus_volume_db(target_bus, volume_offset_db + gain_db)
	if DisplayServer.get_name() != "headless":
		sp.play()
	return true


func play_sfx_at(sfx_name: String, world_pos: Vector2, pitch_min: float = -1.0, pitch_max: float = -1.0, volume_offset_db: float = 0.0) -> bool:
	if is_muted or _spatial_players.is_empty():
		return play_sfx(sfx_name, pitch_min, pitch_max, volume_offset_db)
	var stream: AudioStream = _pick_variant_stream(sfx_name)
	if stream == null:
		return false

	var sp2d: AudioStreamPlayer2D = null
	for candidate: AudioStreamPlayer2D in _spatial_players:
		if not candidate.playing:
			sp2d = candidate
			break
	if sp2d == null:
		sp2d = _spatial_players[_spatial_cursor % _spatial_players.size()]
		_spatial_cursor = (_spatial_cursor + 1) % _spatial_players.size()
		sp2d.stop()

	var meta: Dictionary = _sfx_group_meta.get(sfx_name, {})
	var target_bus: String = str(meta.get("bus", "Weapons"))
	var gain_db: float = float(meta.get("gain_db", 0.0))
	sp2d.bus = _safe_bus(target_bus)
	sp2d.global_position = world_pos
	sp2d.stream = stream
	sp2d.pitch_scale = _compute_pitch(sfx_name, pitch_min, pitch_max)
	sp2d.volume_db = _bus_volume_db(target_bus, volume_offset_db + gain_db)
	if DisplayServer.get_name() != "headless":
		sp2d.play()
	return true


func _on_bgm_finished() -> void:
	if not is_muted and _bgm_player != null and _bgm_player.stream != null:
		_bgm_player.play()


func _apply_volumes() -> void:
	var bgm_db: float = -80.0 if (is_muted or bgm_volume_linear <= 0.01) else linear_to_db(bgm_volume_linear)
	if _bgm_player != null:
		_bgm_player.volume_db = bgm_db
	for sp: AudioStreamPlayer in _sfx_players:
		if sp != null:
			sp.volume_db = _bus_volume_db(sp.bus)
	for sp2d: AudioStreamPlayer2D in _spatial_players:
		if sp2d != null:
			sp2d.volume_db = _bus_volume_db(sp2d.bus)
