class_name DeusIntroScreen
extends Node2D

# cspell:disable
## المقدمة السينمائية التفاعلية v2.0 لـ DEUS EX CODE.
##
## • 7 لوحات سردية مكثّفة (~24 ثانية) مع خلفيات الفصائل الجديدة (Nano Banana) واستعراض حي للأصول الشفافة.
## • موجة إشارة حيوية (Live Signal Waveform) تنقطع إلى صمت في لوحة السقوط وتنفجر بموجة صدمة عند استيقاظ DEUS.
## • ظهور متدرّج للنصوص (Motion Typography) + جسيمات بيانات صاعدة + نقاط فصول قابلة للنقر.
## • خاتمة تفاعلية بشعار اللعبة وزر بدء التزامن (`⚡ بدء التزامن — ENTER SECTOR 00`).

signal intro_finished(skipped: bool)
## يُطلق فقط عند الضغط على ESC (إلغاء وليس تخطّيًا إلى الحملة).
signal intro_cancelled()

const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")
const LANG := preload("res://scripts/core/rts_language.gd")
const INTRO_DATA := preload("res://scenes/intro/deus_intro_data.gd")
const INTRO_FX := preload("res://scenes/intro/deus_intro_fx.gd")
const INTRO_SHOWCASE := preload("res://scenes/intro/deus_intro_showcase.gd")
const CHAR_STAGE := preload("res://scenes/intro/deus_intro_character_stage.gd")
const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")

const SCENE_PATH: String = "res://scenes/intro/deus_intro_screen.tscn"
const SAVE_MGR := preload("res://core/local_save_manager.gd")

const BGM_PATH: String = "res://assets/sounds/bgm/cyber_olympics_synthwave.wav"
const SFX_PANEL_PATH: String = "res://assets/sounds/rts_1999/sfx_radar_ping.wav"
const VOICE_ONLINE_PATH: String = "res://assets/sounds/voices/voice_online.wav"

const ASSET_DEUS_EMBLEM: String = INTRO_DATA.ASSET_DEUS_EMBLEM

const C_ACCENT: Color = Color("#00D4FF")
const C_OK: Color = Color("#00FFA3")
const C_WARN: Color = Color("#F59E0B")
const C_TEXT: Color = Color("#F8FAFC")
const C_DIM: Color = Color("#94A3B8")
const C_BG_TOP: Color = Color("#050B18")
const C_BG_BOTTOM: Color = Color("#020610")

const FADE_IN_TIME: float = 0.45
const HOLD_BASE_TIME: float = 3.6
const FADE_OUT_TIME: float = 0.40
const SKIP_MIN_TIME: float = 0.8
const TITLE_CARD_TIME: float = 2.6
const OUTRO_FADE_TIME: float = 0.55
const PANEL_SIDE_MARGIN: float = 190.0

## لوحات السرد الـ 7 — محفوظة هنا كمرجع متوافق مع الاختبارات ومصدرها `DeusIntroData.PANELS`.
const PANELS := INTRO_DATA.PANELS


var _panel_index: int = 0
var _phase: String = "idle" # idle | fade_in | hold | fade_out | title_card | done
var _phase_timer: float = 0.0
var _elapsed: float = 0.0
var _done: bool = false

var _font: Font = null
var _latin_font_bold: Font = null
var _latin_font_ui: Font = null

# عناصر الواجهة
var _layer: CanvasLayer = null
var _root: Control = null
var _bg_rect: TextureRect = null
var _art_clip: Control = null
var _art_rect: TextureRect = null
var _art_scrim: ColorRect = null
var _grid_overlay: Control = null
var _stage_root: Control = null
var _char_stage: Control = null
var _title_char_stage: Control = null
var _fg_embers_overlay: Control = null
var _vignette: TextureRect = null
var _scanlines: Control = null
var _panel_box: Control = null
var _center_glass: PanelContainer = null
var _showcase_box: HBoxContainer = null
var _tag_lbl: Label = null
var _title_lbl: Label = null
var _title_sheen: Control = null
var _body_lbl: Label = null
var _rule: ColorRect = null
var _rule_fx: Control = null
var _clock_lbl: Label = null
var _footer_lbl: Label = null
var _progress_lbl: Label = null
var _skip_lbl: Label = null
var _skip_btn: Button = null
var _lang_btn: Button = null
var _chapter_dots_box: HBoxContainer = null
var _chapter_dots: Array[Button] = []
var _progress_bar: ColorRect = null
var _progress_fill: ColorRect = null
var _title_card: Control = null
var _title_card_vbox: VBoxContainer = null
var _sync_start_btn: Button = null
var _outro_fade: ColorRect = null

var _total_hold_time: float = 0.0
var _bg_phase: float = 0.0
var _glitch_timer: float = 0.0
var _ken_burns_time: float = 0.0
var _panel_reveal_t: float = 0.0
var _title_sheen_t: float = -1.0
var _rule_w_current: float = 0.0
var _rule_expand_t: float = 0.0
var _shockwave_timer: float = 0.0
var _shockwave_color: Color = C_ACCENT
var _signal_blackout: bool = false
var _embers: Array[Dictionary] = []
var _bg_cache: Dictionary = {}
var _mouse_norm: Vector2 = Vector2.ZERO

var _bgm_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _voice_player: AudioStreamPlayer = null
var _sfx_panel_stream: AudioStream = null
var _voice_online_stream: AudioStream = null


# === واجهة برمجية ===

static func was_intro_seen() -> bool:
	return SAVE_MGR.was_intro_seen()


static func mark_intro_seen() -> void:
	SAVE_MGR.mark_intro_seen()


static func reset_intro_seen() -> void:
	SAVE_MGR.reset_intro_seen()


static func show_intro(tree: SceneTree) -> bool:
	if tree == null or not ResourceLoader.exists(SCENE_PATH):
		return false
	tree.change_scene_to_file(SCENE_PATH)
	return true


# === دورة الحياة ===

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Engine.has_meta(LANG.META_KEY):
		LANG.apply_saved_at_boot()
	FLOW.mark_intro_shown_this_session()
	_font = UI_KIT.arabic_font()
	_latin_font_bold = _make_latin_font(700)
	_latin_font_ui = _make_latin_font(500)
	_total_hold_time = _compute_total_hold_time()
	_seed_embers()
	_build_background()
	_build_ui()
	_build_audio()
	_show_panel(0)


func _seed_embers() -> void:
	_embers = INTRO_FX.seed_embers(56)


func _make_latin_font(weight: int = 600) -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Bahnschrift", "Rajdhani", "Orbitron", "Segoe UI", "Roboto", "Arial"])
	sf.font_weight = weight
	sf.allow_system_fallback = true
	return sf


func _style_latin_label(label: Label, font_size: int, color: Color, bold: bool = false) -> void:
	if label == null:
		return
	var f: Font = _latin_font_bold if bold else _latin_font_ui
	if f != null:
		label.add_theme_font_override("font", f)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.layout_direction = Control.LAYOUT_DIRECTION_LTR


func _compute_total_hold_time() -> float:
	var t: float = TITLE_CARD_TIME
	for p: Dictionary in PANELS:
		t += float(p.get("hold", HOLD_BASE_TIME)) + FADE_IN_TIME + FADE_OUT_TIME
	return t


func _panel_start_time(index: int) -> float:
	var t: float = 0.0
	var limit: int = clampi(index, 0, PANELS.size())
	for i: int in range(limit):
		var p: Dictionary = PANELS[i]
		t += float(p.get("hold", HOLD_BASE_TIME)) + FADE_IN_TIME + FADE_OUT_TIME
	return t


func _process(delta: float) -> void:
	_elapsed += delta
	_bg_phase = fmod(_bg_phase + delta * 0.55, TAU)
	_glitch_timer = maxf(0.0, _glitch_timer - delta)
	_panel_reveal_t += delta
	if _shockwave_timer > 0.0:
		_shockwave_timer = maxf(0.0, _shockwave_timer - delta)

	for e: Dictionary in _embers:
		var ny: float = float(e["y"]) - float(e["speed"]) * delta
		if ny < -0.05:
			ny = 1.05
		e["y"] = ny

	if _grid_overlay != null:
		_grid_overlay.queue_redraw()
	if _fg_embers_overlay != null:
		_fg_embers_overlay.queue_redraw()

	_tick_clock(delta)
	_tick_progress(delta)
	_tick_phases(delta)
	_tick_visuals(delta)


func _tick_clock(_delta: float) -> void:
	if _clock_lbl == null:
		return
	var secs: int = int(_elapsed)
	var ticks: int = int(secs / 6.0)
	var day: int = 12 + ticks
	var hh: int = (21 + ticks) % 24
	var mm: int = (secs * 7) % 60
	var ss: int = secs % 60
	var link_str: String = "SIGNAL LOST" if _signal_blackout else "LINK ▸ DEUS / PRIME"
	_clock_lbl.text = "2189 ▸ 11 / %02d ▸ %02d:%02d:%02d  •  %s" % [day, hh, mm, ss, link_str]


func _tick_progress(_delta: float) -> void:
	if _progress_lbl == null or _progress_fill == null or _progress_bar == null:
		return
	var p: float = clampf(_elapsed / maxf(_total_hold_time, 0.1), 0.0, 1.0)
	var w: float = _progress_bar.size.x - 4.0
	_progress_fill.size = Vector2(maxf(0.0, w * p), _progress_fill.size.y)
	_progress_lbl.text = "SIGNAL INTERRUPTED…  %d%%" % int(round(p * 100.0)) if _signal_blackout else "DECRYPTING PRIME CODE…  %d%%" % int(round(p * 100.0))


func _ease_out_cubic(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	var inv: float = 1.0 - c
	return 1.0 - inv * inv * inv


func _apply_staggered_reveal() -> void:
	var accent: Color = Color.from_string(str(PANELS[_panel_index].get("accent", "#00D4FF")), C_ACCENT)
	var grow: float = 0.5 + 0.5 * sin(_bg_phase * 2.0)

	# 1) النبضة 1 (0.00s -> 0.38s): ظهور الاستعراض والوسم العلوي
	var t1: float = _ease_out_cubic(_panel_reveal_t / 0.38)
	if _showcase_box != null:
		_showcase_box.modulate.a = t1
	if _tag_lbl != null:
		_tag_lbl.modulate.a = t1
		var dy1: float = lerpf(16.0, 0.0, t1)
		_tag_lbl.offset_top = dy1
		_tag_lbl.offset_bottom = dy1

	# 2) النبضة 2 (0.35s -> 0.85s): انزلاق العنوان العربي مع لمعة ضوئية عابرة
	var t2: float = _ease_out_cubic((_panel_reveal_t - 0.35) / 0.50)
	var breath: float = 0.5 + 0.5 * sin(_bg_phase * 1.8)
	if _title_lbl != null:
		_title_lbl.modulate.a = t2 * lerpf(0.92, 1.0, breath)
		var dy2: float = lerpf(32.0, 0.0, t2)
		_title_lbl.offset_top = dy2
		_title_lbl.offset_bottom = dy2
	_title_sheen_t = clampf((_panel_reveal_t - 0.45) / 0.65, -0.2, 1.2)
	if _title_sheen != null:
		_title_sheen.queue_redraw()

	# 3) النبضة 3 (0.80s -> 1.25s): تمدد الخط الفاصل من المنتصف (0 -> 260px)
	var t3: float = _ease_out_cubic((_panel_reveal_t - 0.80) / 0.45)
	_rule_expand_t = t3
	_rule_w_current = lerpf(0.0, 260.0, t3)
	if _rule != null:
		_rule.color = Color(accent.r, accent.g, accent.b, 1.0)
		_rule.position = Vector2((320.0 - _rule_w_current) * 0.5, 5.5)
		_rule.size = Vector2(_rule_w_current, 3.0)
		_rule.modulate.a = clampf(t3 * 1.6, 0.0, 1.0) * (1.0 if _glitch_timer > 0.0 else lerpf(0.75, 1.0, grow))
	if _rule_fx != null:
		_rule_fx.queue_redraw()

	# 4) النبضة 4 (1.18s -> 2.45s): تدفق نص الوصف العربي حرفاً فحرفاً بسلاسة
	var t4_slide: float = _ease_out_cubic((_panel_reveal_t - 1.15) / 0.35)
	var t4_type: float = clampf((_panel_reveal_t - 1.18) / 1.25, 0.0, 1.0)
	if _body_lbl != null:
		_body_lbl.modulate.a = t4_slide
		var dy4: float = lerpf(14.0, 0.0, t4_slide)
		_body_lbl.offset_top = dy4
		_body_lbl.offset_bottom = dy4
		_body_lbl.visible_ratio = t4_type


func _tick_visuals(delta: float) -> void:
	_ken_burns_time += delta
	if _art_rect != null and _art_rect.texture != null:
		var dur: float = TITLE_CARD_TIME if _phase == "title_card" else (float(PANELS[_panel_index].get("hold", HOLD_BASE_TIME)) + FADE_IN_TIME + FADE_OUT_TIME)
		var kb_t: float = clampf(_ken_burns_time / maxf(dur, 1.0), 0.0, 1.0)
		_art_rect.pivot_offset = _art_rect.size * 0.5
		_art_rect.scale = Vector2.ONE * lerpf(1.03, 1.11, kb_t)
		var dir: float = 1.0 if (_panel_index % 2 == 0) else -1.0
		_art_rect.position = Vector2(lerpf(-16.0 * dir, 16.0 * dir, kb_t), 0.0)

	if _showcase_box != null:
		_showcase_box.position.y = sin(_bg_phase * 2.4) * 3.5

	_update_mouse_norm()
	if _char_stage != null and _phase != "title_card":
		_char_stage.call("step_visuals", _elapsed, _panel_reveal_t, _mouse_norm)
	if _title_char_stage != null and _phase == "title_card":
		_title_char_stage.call("step_visuals", _elapsed, _phase_timer, _mouse_norm)

	if _panel_box == null or _rule == null or _stage_root == null:
		return

	_apply_staggered_reveal()

	if _glitch_timer > 0.0:
		var jitter: float = sin(_glitch_timer * 90.0) * 6.0 * (_glitch_timer / 0.18)
		_panel_box.offset_left = PANEL_SIDE_MARGIN + jitter
		_panel_box.offset_right = -PANEL_SIDE_MARGIN + jitter
	else:
		_panel_box.offset_left = PANEL_SIDE_MARGIN
		_panel_box.offset_right = -PANEL_SIDE_MARGIN

	if _sync_start_btn != null and _phase == "title_card":
		var p_btn: float = 0.5 + 0.5 * sin(_bg_phase * 3.6)
		_sync_start_btn.modulate = Color(1.0, 1.0, 1.0, lerpf(0.86, 1.0, p_btn))


func _tick_phases(delta: float) -> void:
	if _done:
		return
	_phase_timer += delta
	match _phase:
		"fade_in":
			var a: float = clampf(_phase_timer / FADE_IN_TIME, 0.0, 1.0)
			_set_phase_alpha(a)
			if _phase_timer >= FADE_IN_TIME:
				_phase = "hold"
				_phase_timer = 0.0
		"hold":
			var hold_dur: float = float(PANELS[_panel_index].get("hold", HOLD_BASE_TIME))
			if _phase_timer >= hold_dur:
				_phase = "fade_out"
				_phase_timer = 0.0
		"fade_out":
			var a2: float = 1.0 - clampf(_phase_timer / FADE_OUT_TIME, 0.0, 1.0)
			_set_phase_alpha(a2)
			if _phase_timer >= FADE_OUT_TIME:
				_advance_panel()
		"title_card":
			if _title_card != null:
				_title_card.modulate.a = clampf(_phase_timer / 0.45, 0.0, 1.0)
			if _title_card_vbox != null:
				var tc_t: float = clampf(_phase_timer / maxf(TITLE_CARD_TIME, 0.1), 0.0, 1.0)
				_title_card_vbox.pivot_offset = _title_card_vbox.size * 0.5
				_title_card_vbox.scale = Vector2.ONE * lerpf(1.0, 1.03, tc_t)
			if _phase_timer >= TITLE_CARD_TIME:
				_finish(false)


func _advance_panel() -> void:
	if _panel_index + 1 >= PANELS.size():
		_enter_title_card()
		return
	_show_panel(_panel_index + 1)


func _update_mouse_norm() -> void:
	if _is_headless() or not is_inside_tree():
		_mouse_norm = Vector2.ZERO
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vrect: Rect2 = vp.get_visible_rect()
	if vrect.size.x <= 1.0 or vrect.size.y <= 1.0:
		return
	var mpos: Vector2 = vp.get_mouse_position()
	var target := Vector2(
		clampf((mpos.x / vrect.size.x) * 2.0 - 1.0, -1.0, 1.0),
		clampf((mpos.y / vrect.size.y) * 2.0 - 1.0, -1.0, 1.0)
	)
	_mouse_norm = _mouse_norm.lerp(target, 0.12)


func _get_panel_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _bg_cache.has(path):
		return _bg_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	_bg_cache[path] = tex
	return tex


func _get_cropped_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	var cache_key: String = "crop:" + path
	if _bg_cache.has(cache_key):
		return _bg_cache[cache_key] as Texture2D
	var base_tex: Texture2D = _get_panel_texture(path)
	if base_tex == null:
		return null
	if path.ends_with(".svg"):
		_bg_cache[cache_key] = base_tex
		return base_tex
	var tw: int = base_tex.get_width()
	var th: int = base_tex.get_height()
	var opaque: Rect2i = DEPTH_PERSP.get_opaque_rect(base_tex)
	if opaque.size.x <= 4 or opaque.size.y <= 4 or (opaque.size.x >= tw - 4 and opaque.size.y >= th - 4):
		_bg_cache[cache_key] = base_tex
		return base_tex
	var pad: Rect2i = opaque.grow(4)
	var clamped := Rect2i(
		maxi(pad.position.x, 0),
		maxi(pad.position.y, 0),
		mini(pad.end.x, tw) - maxi(pad.position.x, 0),
		mini(pad.end.y, th) - maxi(pad.position.y, 0)
	)
	var atlas := AtlasTexture.new()
	atlas.atlas = base_tex
	atlas.region = Rect2(clamped)
	_bg_cache[cache_key] = atlas
	return atlas


func _get_cached_resource(path: String) -> Resource:
	if path.is_empty():
		return null
	var cache_key: String = "res:" + path
	if _bg_cache.has(cache_key):
		return _bg_cache[cache_key] as Resource
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	_bg_cache[cache_key] = res
	return res


func _show_panel(index: int) -> void:
	_panel_index = clampi(index, 0, PANELS.size() - 1)
	_ken_burns_time = 0.0
	_panel_reveal_t = 0.0
	if _title_card != null:
		_title_card.visible = false
		_title_card.modulate.a = 0.0

	var p: Dictionary = PANELS[_panel_index]
	var accent: Color = Color.from_string(str(p.get("accent", "#00D4FF")), C_ACCENT)
	_signal_blackout = (_panel_index == 1)

	if _art_rect != null:
		_art_rect.texture = _get_panel_texture(str(p.get("bg", "")))
	if _tag_lbl != null:
		_tag_lbl.text = str(p.get("tag", ""))
		_tag_lbl.add_theme_color_override("font_color", accent)
	_apply_language_ui()
	if _body_lbl != null:
		_body_lbl.visible_ratio = 0.0
	_refresh_chapter_dots()

	_set_phase_alpha(0.0)
	_phase = "fade_in"
	_phase_timer = 0.0
	_glitch_timer = 0.22 if _signal_blackout else 0.16
	_apply_staggered_reveal()
	_refresh_footer()

	# لحظة السقوط (لوحة 1): خفض درامي لحظي للموسيقى، ولحظة الاستيقاظ (لوحة 2): موجة صدمة + عودة الصوت!
	if _panel_index == 1:
		_duck_bgm(-26.0, 0.35)
		UI_AUDIO.play_ui(self, "ui_warning", -7.0)
	elif _panel_index == 2:
		_duck_bgm(-10.0, 0.55)
		_trigger_shockwave(Color("#00FFA3"))
		UI_AUDIO.play_ui(self, "ui_confirm", -4.0)
	elif _panel_index > 0:
		_duck_bgm(-12.0, 0.45)

	if not _is_headless():
		if _panel_index > 0 and _sfx_player != null and _sfx_panel_stream != null:
			_sfx_player.stream = _sfx_panel_stream
			_sfx_player.pitch_scale = 0.96 + float(_panel_index) * 0.02
			_sfx_player.play()
		if _panel_index == 2 and _voice_player != null and _voice_online_stream != null:
			_voice_player.stream = _voice_online_stream
			_voice_player.play()


func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


func _duck_bgm(target_db: float, dur: float) -> void:
	if _bgm_player == null or not is_instance_valid(_bgm_player) or not _bgm_player.playing:
		return
	if _is_headless():
		_bgm_player.volume_db = target_db
		return
	var tw: Tween = create_tween()
	tw.tween_property(_bgm_player, "volume_db", target_db, dur)


func _trigger_shockwave(col: Color) -> void:
	_shockwave_color = col
	_shockwave_timer = 0.85


func _enter_title_card() -> void:
	_phase = "title_card"
	_phase_timer = 0.0
	_ken_burns_time = 0.0
	_signal_blackout = false
	_set_phase_alpha(0.0)
	_trigger_shockwave(C_ACCENT)
	if _title_card != null:
		_title_card.visible = true
		_title_card.modulate.a = 0.0
	if _title_char_stage != null:
		_title_char_stage.call("set_diorama", "title_card", C_ACCENT, false)
		_title_char_stage.call("step_visuals", _elapsed, 0.0, _mouse_norm)
	if _art_rect != null:
		_art_rect.texture = _get_panel_texture(str(PANELS[0].get("bg", "")))
		_art_rect.modulate.a = 0.42
	if not _is_headless() and _sfx_player != null and _sfx_panel_stream != null:
		_sfx_player.stream = _sfx_panel_stream
		_sfx_player.pitch_scale = 1.15
		_sfx_player.play()
	if _footer_lbl != null:
		_footer_lbl.text = "PRIME NODE READY  •  DEUS EX CODE"


func _advance_or_skip_phase() -> void:
	if _done:
		return
	if _phase == "fade_in":
		_set_phase_alpha(1.0)
		_panel_reveal_t = 3.0
		_apply_staggered_reveal()
		_phase = "hold"
		_phase_timer = 0.0
		return
	if _phase == "title_card":
		_elapsed = _total_hold_time
		_finish(false)
		return
	if _panel_index + 1 < PANELS.size():
		_elapsed = _panel_start_time(_panel_index + 1)
		_show_panel(_panel_index + 1)
	else:
		_elapsed = _panel_start_time(PANELS.size())
		_enter_title_card()


func _jump_to_panel(index: int) -> void:
	if _done:
		return
	var target: int = clampi(index, 0, PANELS.size() - 1)
	_elapsed = _panel_start_time(target)
	UI_AUDIO.play_ui(self, "ui_click", -5.0)
	_show_panel(target)


func _set_phase_alpha(a: float) -> void:
	var ca: float = clampf(a, 0.0, 1.0)
	if _stage_root != null:
		if _phase == "fade_out" or _phase == "title_card":
			_stage_root.modulate = Color(1, 1, 1, ca)
		else:
			_stage_root.modulate = Color(1, 1, 1, 1.0)
	if _center_glass != null and _phase != "fade_out" and _phase != "title_card":
		_center_glass.modulate.a = lerpf(0.25, 1.0, ca)
	if _art_rect != null and _phase != "title_card":
		_art_rect.modulate.a = ca * 0.72


func _on_language_toggled() -> void:
	LANG.toggle_lang(true)
	UI_AUDIO.play_ui(self, "ui_click", -4.0)
	_apply_language_ui()


func _apply_language_ui() -> void:
	var p: Dictionary = PANELS[_panel_index]
	var accent: Color = Color.from_string(str(p.get("accent", "#00D4FF")), C_ACCENT)
	var is_en: bool = LANG.is_english()

	if _title_lbl != null:
		_title_lbl.text = str(p.get("title_en" if is_en else "title_ar", ""))
		if is_en:
			_style_latin_label(_title_lbl, 38, C_TEXT, true)
		else:
			UI_KIT.style_label(_title_lbl, 38, C_TEXT)
	if _body_lbl != null:
		_body_lbl.text = str(p.get("body_en" if is_en else "body_ar", ""))
		if is_en:
			_style_latin_label(_body_lbl, 20, Color("#E2E8F0"), false)
		else:
			UI_KIT.style_label(_body_lbl, 21, Color("#E2E8F0"))
	if _skip_lbl != null:
		_skip_lbl.text = "Space / Click: Next Panel" if is_en else "مسافة أو نقر: اللوحة التالية"
	if _skip_btn != null:
		_skip_btn.text = "Skip Intro (ESC)" if is_en else "تخطي المقدمة (ESC)"
	if _lang_btn != null:
		_lang_btn.text = LANG.get_toggle_button_text()
	if _sync_start_btn != null:
		_sync_start_btn.text = "⚡ BEGIN SYNC — ENTER SECTOR 00" if is_en else "⚡ بدء التزامن — ENTER SECTOR 00"

	var showcase_kind: String = str(p.get("showcase", "prime_core"))
	_rebuild_showcase(showcase_kind, accent)
	if _char_stage != null:
		_char_stage.call("set_diorama", showcase_kind, accent, _signal_blackout)


# === استعراض الأصول الحي داخل اللوحات ===

func _rebuild_showcase(kind: String, accent: Color) -> void:
	INTRO_SHOWCASE.rebuild_showcase(
		_showcase_box,
		kind,
		accent,
		Callable(self, "_get_cropped_texture"),
		Callable(self, "_style_latin_label"),
		Callable(self, "_on_faction_card_hovered")
	)


func _on_faction_card_hovered(faction_id: String) -> void:
	if _char_stage != null:
		_char_stage.call("set_spotlight_faction", faction_id)
	if faction_id.is_empty():
		_refresh_footer()
		return
	if not _is_headless():
		UI_AUDIO.play_ui(self, "ui_hover", -11.0)
	var prof: Dictionary = INTRO_DATA.FACTION_PROFILES.get(faction_id.to_lower(), {}) as Dictionary
	if not prof.is_empty() and _footer_lbl != null:
		var is_en: bool = LANG.is_english()
		var fname: String = str(prof.get("name_en" if is_en else "name_ar", faction_id.to_upper()))
		var doc: String = str(prof.get("doctrine_en" if is_en else "doctrine_ar", ""))
		_footer_lbl.text = "%s  —  %s" % [fname, doc]


# === إنهاء المقدمة ===

func _finish(skipped: bool) -> void:
	if _done:
		return
	_done = true
	mark_intro_seen()
	intro_finished.emit(skipped)
	var tree: SceneTree = get_tree()
	if tree == null or _is_headless():
		_complete_scene_transition()
		return
	if _outro_fade != null:
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(_outro_fade, "color:a", 1.0, OUTRO_FADE_TIME)
		if _bgm_player != null and _bgm_player.playing:
			tw.tween_property(_bgm_player, "volume_db", -40.0, OUTRO_FADE_TIME)
		tw.finished.connect(_complete_scene_transition)
	else:
		_complete_scene_transition()


func _complete_scene_transition() -> void:
	_stop_all_audio_players()
	var tree: SceneTree = get_tree()
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var ret_target: String = FLOW.consume_intro_return_target()
	if ret_target == "main_menu" and FLOW.return_to_main_menu(tree):
		return
	if FLOW.return_to_sector_map(tree):
		return
	tree.change_scene_to_file("res://scenes/campaign/sector_map_screen.tscn")


func _exit_tree() -> void:
	_stop_all_audio_players()
	if _char_stage != null and is_instance_valid(_char_stage):
		_char_stage.call("cleanup")
	if _title_char_stage != null and is_instance_valid(_title_char_stage):
		_title_char_stage.call("cleanup")
	_bg_cache.clear()
	_sfx_panel_stream = null
	_voice_online_stream = null


func _stop_all_audio_players() -> void:
	for p: AudioStreamPlayer in [_bgm_player, _sfx_player, _voice_player]:
		if p != null and is_instance_valid(p):
			p.stop()
			p.stream = null
			if p.get_parent() == self:
				remove_child(p)
			p.free()
	_bgm_player = null
	_sfx_player = null
	_voice_player = null


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(event) or _done:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_ESCAPE:
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
			intro_cancelled.emit()
			_finish(true)
			return
		if k.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT]:
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
			if _elapsed >= SKIP_MIN_TIME:
				_advance_or_skip_phase()
			return
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
			if _elapsed >= SKIP_MIN_TIME:
				_finish(true)
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
			if _elapsed >= SKIP_MIN_TIME:
				_advance_or_skip_phase()
			return
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
			if _elapsed >= SKIP_MIN_TIME:
				_advance_or_skip_phase()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		if _elapsed < SKIP_MIN_TIME:
			return
		if jb.button_index == JOY_BUTTON_B or jb.button_index == JOY_BUTTON_START:
			_finish(true)
		elif jb.button_index == JOY_BUTTON_A:
			_advance_or_skip_phase()


# === بناء الواجهة ===

func _build_background() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "IntroLayer"
	_layer.layer = 10
	add_child(_layer)

	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_root)

	# 1) تدرّج السماء
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([C_BG_TOP, Color("#081428"), C_BG_BOTTOM])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 8
	tex.height = 256
	_bg_rect = TextureRect.new()
	_bg_rect.name = "SkyGradient"
	_bg_rect.texture = tex
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bg_rect)

	# 1.5) خلفية فنية لكل لوحة (Ken Burns) مع إضاءة أوضح لـ Nano Banana
	_art_clip = Control.new()
	_art_clip.name = "ArtClip"
	_art_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art_clip.clip_contents = true
	_art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_art_clip)

	_art_rect = TextureRect.new()
	_art_rect.name = "PanelArtwork"
	_art_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_rect.modulate = Color(1, 1, 1, 0.0)
	_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_clip.add_child(_art_rect)

	_art_scrim = ColorRect.new()
	_art_scrim.name = "ArtScrim"
	_art_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art_scrim.color = Color(0.02, 0.05, 0.11, 0.56)
	_art_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_art_scrim)

	# 2) هالة ضوئية مركزية ناعمة
	var glow := TextureRect.new()
	glow.name = "CenterGlow"
	glow.texture = _make_radial_texture(
		PackedColorArray([Color(0.0, 0.55, 0.95, 0.18), Color(0.0, 0.35, 0.7, 0.06), Color(0, 0, 0, 0)]),
		PackedFloat32Array([0.0, 0.45, 1.0])
	)
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.set_anchors_preset(Control.PRESET_CENTER)
	glow.offset_left = -620.0
	glow.offset_top = -420.0
	glow.offset_right = 620.0
	glow.offset_bottom = 420.0
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(glow)

	# 2.5) طبقة الشبكة والموجة الحيوية وجزيئات البيانات الصاعدة وموجة الصدمة
	_grid_overlay = Control.new()
	_grid_overlay.name = "GridOverlay"
	_grid_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grid_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_overlay.draw.connect(_draw_grid_overlay)
	_grid_overlay.resized.connect(_grid_overlay.queue_redraw)
	_root.add_child(_grid_overlay)

	# 3) طبقة النص السردي والاستعراض
	_stage_root = Control.new()
	_stage_root.name = "StageRoot"
	_stage_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage_root)

	_char_stage = CHAR_STAGE.new() as Control
	_char_stage.name = "HeroicCharacterStage"
	_char_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_char_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_char_stage.call("configure_loaders", Callable(self, "_get_cropped_texture"), Callable(self, "_get_cached_resource"))
	_stage_root.add_child(_char_stage)

	# 3.5) جزيئات بيانات أمامية خفيفة للعمق السينمائي
	_fg_embers_overlay = Control.new()
	_fg_embers_overlay.name = "ForegroundEmbers"
	_fg_embers_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fg_embers_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fg_embers_overlay.draw.connect(_draw_fg_embers)
	_root.add_child(_fg_embers_overlay)

	# 4) Scanlines خفيفة
	_scanlines = Control.new()
	_scanlines.name = "Scanlines"
	_scanlines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scanlines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scanlines.draw.connect(_draw_scanlines)
	_scanlines.resized.connect(_scanlines.queue_redraw)
	_root.add_child(_scanlines)

	# 5) Vignette أخيرًا
	_vignette = TextureRect.new()
	_vignette.name = "Vignette"
	_vignette.texture = _make_radial_texture(
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.28), Color(0, 0, 0, 0.84)]),
		PackedFloat32Array([0.0, 0.62, 1.0])
	)
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_vignette)


func _make_radial_texture(colors: PackedColorArray, offsets: PackedFloat32Array) -> GradientTexture2D:
	return INTRO_FX.make_radial_texture(colors, offsets)


func _build_ui() -> void:
	# عنوان اللعبة العلوي
	var brand := VBoxContainer.new()
	brand.name = "BrandBlock"
	brand.set_anchors_preset(Control.PRESET_TOP_LEFT)
	brand.offset_left = 56.0
	brand.offset_top = 38.0
	brand.offset_right = 720.0
	brand.offset_bottom = 132.0
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.add_theme_constant_override("separation", 2)
	_root.add_child(brand)

	var brand_kicker := Label.new()
	brand_kicker.text = "CYBER-OLYMPICS ▸ TACTICAL MIND-SPORT"
	_style_latin_label(brand_kicker, 11, C_ACCENT, false)
	brand.add_child(brand_kicker)

	var brand_title := Label.new()
	brand_title.text = "DEUS EX CODE"
	_style_latin_label(brand_title, 34, C_TEXT, true)
	brand.add_child(brand_title)

	var brand_sub := Label.new()
	brand_sub.text = "THE CODE DECIDES… AND YOU CHOOSE"
	_style_latin_label(brand_sub, 12, C_DIM, false)
	brand.add_child(brand_sub)

	# ساعة/حالة الاتصال
	_clock_lbl = Label.new()
	_clock_lbl.name = "ClockLabel"
	_clock_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_clock_lbl.offset_left = -620.0
	_clock_lbl.offset_right = -56.0
	_clock_lbl.offset_top = 48.0
	_clock_lbl.offset_bottom = 68.0
	_clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_latin_label(_clock_lbl, 11, C_DIM, false)
	_root.add_child(_clock_lbl)

	# كتلة النص المركزي مع خلفية زجاجية خفيفة لقراءة ممتازة فوق الأعمال الفنية
	_panel_box = Control.new()
	_panel_box.name = "PanelBox"
	_panel_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_box.offset_left = PANEL_SIDE_MARGIN
	_panel_box.offset_right = -PANEL_SIDE_MARGIN
	_panel_box.offset_top = 148.0
	_panel_box.offset_bottom = -168.0
	_panel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_panel_box)

	_center_glass = PanelContainer.new()
	_center_glass.name = "CenterGlassCard"
	_center_glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glass_st := StyleBoxFlat.new()
	glass_st.bg_color = Color(0.02, 0.05, 0.12, 0.54)
	glass_st.border_color = Color(0.0, 0.83, 1.0, 0.22)
	glass_st.set_border_width_all(1)
	glass_st.set_corner_radius_all(14)
	glass_st.content_margin_left = 28.0
	glass_st.content_margin_right = 28.0
	glass_st.content_margin_top = 18.0
	glass_st.content_margin_bottom = 18.0
	_center_glass.add_theme_stylebox_override("panel", glass_st)
	_panel_box.add_child(_center_glass)

	var panel_v := VBoxContainer.new()
	panel_v.name = "PanelColumn"
	panel_v.alignment = BoxContainer.ALIGNMENT_CENTER
	panel_v.add_theme_constant_override("separation", 10)
	panel_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_glass.add_child(panel_v)

	_showcase_box = HBoxContainer.new()
	_showcase_box.name = "VisualShowcase"
	_showcase_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_showcase_box.add_theme_constant_override("separation", 14)
	_showcase_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_v.add_child(_showcase_box)

	var tag_slot := Control.new()
	tag_slot.name = "TagSlot"
	tag_slot.custom_minimum_size = Vector2(0.0, 26.0)
	tag_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_v.add_child(tag_slot)

	_tag_lbl = Label.new()
	_tag_lbl.name = "TagLabel"
	_tag_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_latin_label(_tag_lbl, 13, C_ACCENT, false)
	tag_slot.add_child(_tag_lbl)

	var title_slot := Control.new()
	title_slot.name = "TitleSlot"
	title_slot.custom_minimum_size = Vector2(0.0, 62.0)
	title_slot.clip_contents = true
	title_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_v.add_child(title_slot)

	_title_lbl = Label.new()
	_title_lbl.name = "TitleLabel"
	_title_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI_KIT.style_label(_title_lbl, 38, C_TEXT)
	title_slot.add_child(_title_lbl)

	_title_sheen = Control.new()
	_title_sheen.name = "TitleLightSheen"
	_title_sheen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_sheen.draw.connect(_draw_title_sheen)
	title_slot.add_child(_title_sheen)

	var rule_slot := Control.new()
	rule_slot.name = "RuleSlot"
	rule_slot.custom_minimum_size = Vector2(320.0, 14.0)
	rule_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_v.add_child(rule_slot)

	_rule = ColorRect.new()
	_rule.name = "AccentRule"
	_rule.position = Vector2(160.0, 5.5)
	_rule.size = Vector2(0.0, 3.0)
	_rule.color = C_ACCENT
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_slot.add_child(_rule)

	_rule_fx = Control.new()
	_rule_fx.name = "RuleGlowFx"
	_rule_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rule_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule_fx.draw.connect(_draw_rule_fx)
	rule_slot.add_child(_rule_fx)

	var body_slot := Control.new()
	body_slot.name = "BodySlot"
	body_slot.custom_minimum_size = Vector2(0.0, 96.0)
	body_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_v.add_child(body_slot)

	_body_lbl = Label.new()
	_body_lbl.name = "BodyLabel"
	_body_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_constant_override("line_spacing", 4)
	_body_lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	UI_KIT.style_label(_body_lbl, 21, Color("#E2E8F0"))
	body_slot.add_child(_body_lbl)

	# شريط التقدم السفلي
	var progress_box := VBoxContainer.new()
	progress_box.name = "ProgressBlock"
	progress_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	progress_box.offset_left = 56.0
	progress_box.offset_right = -56.0
	progress_box.offset_top = -104.0
	progress_box.offset_bottom = -34.0
	progress_box.add_theme_constant_override("separation", 8)
	progress_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(progress_box)

	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 16)
	progress_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_box.add_child(progress_row)

	_progress_lbl = Label.new()
	_progress_lbl.name = "ProgressLabel"
	_style_latin_label(_progress_lbl, 12, C_ACCENT, false)
	progress_row.add_child(_progress_lbl)

	_footer_lbl = Label.new()
	_footer_lbl.name = "PanelCounterLabel"
	_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_footer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_latin_label(_footer_lbl, 12, C_DIM, false)
	progress_row.add_child(_footer_lbl)

	_progress_bar = ColorRect.new()
	_progress_bar.name = "ProgressBar"
	_progress_bar.color = Color(0.0, 0.35, 0.55, 0.45)
	_progress_bar.custom_minimum_size = Vector2(0.0, 6.0)
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_box.add_child(_progress_bar)

	_progress_fill = ColorRect.new()
	_progress_fill.name = "ProgressFill"
	_progress_fill.color = C_ACCENT
	_progress_fill.position = Vector2(2.0, 2.0)
	_progress_fill.size = Vector2(0.0, 2.0)
	_progress_bar.add_child(_progress_fill)

	# شريط التحكم ونقاط الفصول السفلي
	var controls_bar := HBoxContainer.new()
	controls_bar.name = "ControlsBar"
	controls_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	controls_bar.offset_left = 56.0
	controls_bar.offset_right = -56.0
	controls_bar.offset_top = -150.0
	controls_bar.offset_bottom = -114.0
	controls_bar.layout_direction = Control.LAYOUT_DIRECTION_LTR
	controls_bar.add_theme_constant_override("separation", 14)
	controls_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(controls_bar)

	_chapter_dots_box = HBoxContainer.new()
	_chapter_dots_box.name = "ChapterDotsBox"
	_chapter_dots_box.add_theme_constant_override("separation", 6)
	controls_bar.add_child(_chapter_dots_box)

	_chapter_dots.clear()
	for i: int in range(PANELS.size()):
		var dot := Button.new()
		dot.name = "ChapterDot_%d" % i
		dot.text = "%02d" % (i + 1)
		dot.custom_minimum_size = Vector2(28.0, 22.0)
		dot.focus_mode = Control.FOCUS_NONE
		dot.add_theme_font_size_override("font_size", 10)
		var cap_i: int = i
		dot.pressed.connect(func() -> void: _jump_to_panel(cap_i))
		_chapter_dots_box.add_child(dot)
		_chapter_dots.append(dot)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_bar.add_child(spacer)

	_skip_lbl = Label.new()
	_skip_lbl.name = "SkipHintLabel"
	_skip_lbl.text = "Space / Click: Next Panel"
	_skip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI_KIT.style_label(_skip_lbl, 13, C_DIM)
	controls_bar.add_child(_skip_lbl)

	_lang_btn = Button.new()
	_lang_btn.name = "LanguageToggleButton"
	_lang_btn.text = LANG.get_toggle_button_text()
	_lang_btn.focus_mode = Control.FOCUS_NONE
	_lang_btn.custom_minimum_size = Vector2(146.0, 32.0)
	_lang_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	UI_KIT.style_button(_lang_btn, 12)
	var lang_st := StyleBoxFlat.new()
	lang_st.bg_color = Color(0.05, 0.12, 0.22, 0.85)
	lang_st.border_color = Color(0.0, 1.0, 0.64, 0.65)
	lang_st.set_border_width_all(1)
	lang_st.set_corner_radius_all(4)
	lang_st.content_margin_left = 10.0
	lang_st.content_margin_right = 10.0
	_lang_btn.add_theme_stylebox_override("normal", lang_st)
	_lang_btn.add_theme_color_override("font_color", C_OK)
	_lang_btn.pressed.connect(_on_language_toggled)
	controls_bar.add_child(_lang_btn)

	_skip_btn = Button.new()
	_skip_btn.name = "SkipButton"
	_skip_btn.text = "تخطي المقدمة (ESC)"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.custom_minimum_size = Vector2(168.0, 32.0)
	UI_KIT.style_button(_skip_btn, 13)
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.04, 0.10, 0.20, 0.78)
	btn_normal.border_color = Color(0.0, 0.83, 1.0, 0.55)
	btn_normal.set_border_width_all(1)
	btn_normal.set_corner_radius_all(4)
	btn_normal.content_margin_left = 12.0
	btn_normal.content_margin_right = 12.0
	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.06, 0.18, 0.34, 0.92)
	btn_hover.border_color = C_ACCENT
	_skip_btn.add_theme_stylebox_override("normal", btn_normal)
	_skip_btn.add_theme_stylebox_override("hover", btn_hover)
	_skip_btn.add_theme_stylebox_override("pressed", btn_hover)
	_skip_btn.add_theme_color_override("font_color", C_TEXT)
	_skip_btn.add_theme_color_override("font_hover_color", C_ACCENT)
	_skip_btn.pressed.connect(_on_skip_button_pressed)
	controls_bar.add_child(_skip_btn)

	# اللوحة الختامية التفاعلية (Title Card)
	_title_card = Control.new()
	_title_card.name = "TitleCard"
	_title_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_card.visible = false
	_title_card.modulate = Color(1, 1, 1, 0.0)
	_title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title_card)

	_title_char_stage = CHAR_STAGE.new() as Control
	_title_char_stage.name = "HeroicCharacterStage"
	_title_char_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_char_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_char_stage.call("configure_loaders", Callable(self, "_get_cropped_texture"), Callable(self, "_get_cached_resource"))
	_title_card.add_child(_title_char_stage)

	_title_card_vbox = VBoxContainer.new()
	_title_card_vbox.name = "TitleCardBox"
	_title_card_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_card_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_card_vbox.add_theme_constant_override("separation", 14)
	_title_card_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card.add_child(_title_card_vbox)

	if ResourceLoader.exists(ASSET_DEUS_EMBLEM):
		var tc_emb := TextureRect.new()
		tc_emb.name = "TitleCardEmblem"
		tc_emb.texture = _get_panel_texture(ASSET_DEUS_EMBLEM)
		tc_emb.custom_minimum_size = Vector2(72.0, 72.0)
		tc_emb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tc_emb.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		tc_emb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tc_emb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_title_card_vbox.add_child(tc_emb)

	var tc_kicker := Label.new()
	tc_kicker.text = "PRIME NODE SYNCHRONIZED"
	tc_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_latin_label(tc_kicker, 14, C_ACCENT, false)
	_title_card_vbox.add_child(tc_kicker)

	var tc_logo := Label.new()
	tc_logo.text = "DEUS EX CODE"
	tc_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_latin_label(tc_logo, 68, C_TEXT, true)
	_title_card_vbox.add_child(tc_logo)

	var tc_rule := ColorRect.new()
	tc_rule.custom_minimum_size = Vector2(300.0, 3.0)
	tc_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tc_rule.color = C_ACCENT
	tc_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card_vbox.add_child(tc_rule)

	var tc_sub := Label.new()
	tc_sub.text = "CODE OF GODS"
	tc_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_latin_label(tc_sub, 18, Color("#FFD740"), false)
	_title_card_vbox.add_child(tc_sub)

	_sync_start_btn = Button.new()
	_sync_start_btn.name = "SyncStartButton"
	_sync_start_btn.text = "⚡ بدء التزامن — ENTER SECTOR 00"
	_sync_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sync_start_btn.custom_minimum_size = Vector2(310.0, 42.0)
	_sync_start_btn.focus_mode = Control.FOCUS_NONE
	_sync_start_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	UI_KIT.style_button(_sync_start_btn, 14)
	var sync_st := StyleBoxFlat.new()
	sync_st.bg_color = Color(0.04, 0.16, 0.28, 0.90)
	sync_st.border_color = C_OK
	sync_st.set_border_width_all(2)
	sync_st.set_corner_radius_all(8)
	_sync_start_btn.add_theme_stylebox_override("normal", sync_st)
	_sync_start_btn.add_theme_color_override("font_color", C_OK)
	_sync_start_btn.pressed.connect(func() -> void:
		_trigger_shockwave(C_OK)
		UI_AUDIO.play_ui(self, "ui_confirm", -3.0)
		_finish(false)
	)
	_title_card_vbox.add_child(_sync_start_btn)

	# طبقة التلاشي الختامي
	_outro_fade = ColorRect.new()
	_outro_fade.name = "OutroFade"
	_outro_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outro_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_outro_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_outro_fade)

	_refresh_chapter_dots()
	_refresh_footer()


func _refresh_chapter_dots() -> void:
	for i: int in range(_chapter_dots.size()):
		var b: Button = _chapter_dots[i]
		var acc: Color = Color.from_string(str(PANELS[i].get("accent", "#00D4FF")), C_ACCENT)
		if i == _panel_index:
			b.modulate = Color(acc.r, acc.g, acc.b, 1.0)
		elif i < _panel_index:
			b.modulate = Color(0.0, 1.0, 0.64, 0.85)
		else:
			b.modulate = Color(0.7, 0.8, 0.92, 0.50)


func _on_skip_button_pressed() -> void:
	_finish(true)


func _build_audio() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "IntroBgmPlayer"
	add_child(_bgm_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "IntroSfxPlayer"
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "IntroVoicePlayer"
	_voice_player.volume_db = -6.0
	add_child(_voice_player)

	if ResourceLoader.exists(SFX_PANEL_PATH):
		_sfx_panel_stream = load(SFX_PANEL_PATH) as AudioStream
	if ResourceLoader.exists(VOICE_ONLINE_PATH):
		_voice_online_stream = load(VOICE_ONLINE_PATH) as AudioStream
	if ResourceLoader.exists(BGM_PATH):
		var bgm_stream: AudioStream = load(BGM_PATH) as AudioStream
		if bgm_stream != null:
			RTSAudioDeck.enable_stream_loop(bgm_stream)
			_bgm_player.stream = bgm_stream
			_bgm_player.bus = &"BGM" if AudioServer.get_bus_index("BGM") != -1 else &"Master"
			_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
			_bgm_player.finished.connect(func() -> void:
				if _bgm_player != null and is_instance_valid(_bgm_player) and _bgm_player.is_inside_tree() and not _is_headless():
					_bgm_player.play()
			)
			_bgm_player.volume_db = -28.0
			if not _is_headless():
				var bgm_idx: int = AudioServer.get_bus_index("BGM")
				if bgm_idx >= 0 and AudioServer.get_bus_volume_db(bgm_idx) > -70.0:
					AudioServer.set_bus_mute(bgm_idx, false)
				_bgm_player.play()
				var tw: Tween = create_tween()
				tw.tween_property(_bgm_player, "volume_db", -10.0, 1.4)


func _refresh_footer() -> void:
	if _footer_lbl != null:
		_footer_lbl.text = "ARCHIVE %02d / %02d  •  SECTOR 00 — PRIME NODE" % [_panel_index + 1, PANELS.size()]


func _draw_scanlines() -> void:
	INTRO_FX.draw_scanlines(_scanlines)


func _draw_grid_overlay() -> void:
	var accent: Color = Color.from_string(str(PANELS[_panel_index].get("accent", "#00D4FF")), C_ACCENT)
	INTRO_FX.draw_grid_overlay(_grid_overlay, _bg_phase, _elapsed, accent, _signal_blackout, _shockwave_timer, _shockwave_color, _embers)


func _draw_title_sheen() -> void:
	var accent: Color = Color.from_string(str(PANELS[_panel_index].get("accent", "#00D4FF")), C_ACCENT)
	INTRO_FX.draw_title_sheen(_title_sheen, _title_sheen_t, accent)


func _draw_rule_fx() -> void:
	var accent: Color = Color.from_string(str(PANELS[_panel_index].get("accent", "#00D4FF")), C_ACCENT)
	INTRO_FX.draw_rule_fx(_rule_fx, accent, _rule_w_current, _rule_expand_t)


func _draw_fg_embers() -> void:
	var accent: Color = Color.from_string(str(PANELS[_panel_index].get("accent", "#00D4FF")), C_ACCENT)
	INTRO_FX.draw_fg_embers(_fg_embers_overlay, _bg_phase, accent, _embers)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		mark_intro_seen()

# cspell:enable
