class_name DeusMainMenu
extends Node2D

## شاشة القائمة الرئيسية — أول انطباع للاعب قبل خريطة القطاعات.
## تُبنى بالكود بالكامل (بلا أصول خارجية إلزامية) على نمط المقدمة وخريطة القطاعات.
## الأزرار: متابعة الحملة / حملة جديدة / ساحات الصراع / الإعدادات / المقدمة / الخروج.
## الإعدادات تُدار عبر DeusOptionsPanel (نفس المشهد).

const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const OPTIONS_SCRIPT := preload("res://ui/hud/deus_options_panel.gd")
const ACHIEVEMENTS_SCRIPT := preload("res://ui/hud/deus_achievements_panel.gd")
const PROGRESSION_SCRIPT := preload("res://ui/hud/deus_progression_panel.gd")
const TOAST_SCRIPT := preload("res://ui/hud/deus_achievement_toast.gd")
const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")
const LANG := preload("res://scripts/core/rts_language.gd")

const BGM_PATH: String = "res://assets/sounds/bgm/cyber_olympics_synthwave.wav"

const C_BG_TOP: Color = Color("#050B18")
const C_BG_BOTTOM: Color = Color("#020610")

var _phase: float = 0.0
var _bg_texture: Texture2D = null
var _continue_btn: Button = null
var _new_game_btn: Button = null
var _conflict_btn: Button = null
var _boss_btn: Button = null
var _ach_btn: Button = null
var _prog_btn: Button = null
var _opt_btn: Button = null
var _intro_btn: Button = null
var _quit_btn: Button = null
var _lang_btn: Button = null
var _summary_hdr_lbl: Label = null
var _options_panel: Control = null
var _achievements_panel: Control = null
var _progression_panel: Control = null
var _menu_vbox: VBoxContainer = null
var _subtitle_label: Label = null
var _bgm_player: AudioStreamPlayer = null
var _title_glow: float = 0.0
var _grid_overlay: Control = null
var _btn_counter: int = 0
var _summary_progress_bar: ProgressBar = null
var _summary_progress_lbl: Label = null
var _summary_next_lbl: Label = null
var _summary_factions_lbl: Label = null
var _summary_ach_lbl: Label = null


class StaticGridOverlay:
	extends Control

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var s: Vector2 = size
		var step: float = 64.0
		var col := Color(0.0, 0.83, 1.0, 1.0)
		var y: float = 0.0
		while y < s.y:
			draw_line(Vector2(0.0, y), Vector2(s.x, y), col, 1.0)
			y += step
		var x: float = 0.0
		while x < s.x:
			draw_line(Vector2(x, 0.0), Vector2(x, s.y), col, 1.0)
			x += step


static func should_auto_launch_intro() -> bool:
	return not FLOW.was_intro_shown_this_session() and ResourceLoader.exists(FLOW.INTRO_SCENE)


func _launch_priority_intro() -> void:
	FLOW.set_intro_return_target("main_menu")
	FLOW.show_intro(get_tree())


func _ready() -> void:
	# طبّق الإعدادات واللغة المحفوظة قبل أي مشهد
	OPTIONS_SCRIPT.apply_saved_at_boot()
	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")
	if not is_headless and should_auto_launch_intro():
		FLOW.set_intro_return_target("main_menu")
		call_deferred("_launch_priority_intro")
		return
	_load_background()
	_build_background_layer()
	_build_ui()
	_start_bgm()


func _exit_tree() -> void:
	if _bgm_player != null:
		# تفادي تسريب AudioStreamPlaybackWAV: أوقف وأفرد المشغّل وافرغ الـ stream فورًا
		_bgm_player.stop()
		_bgm_player.stream = null
		remove_child(_bgm_player)
		_bgm_player.free()
		_bgm_player = null


func _load_background() -> void:
	var path: String = "res://assets/backgrounds_ready/bg_deus_ex_ai_mainframe.png"
	if ResourceLoader.exists(path):
		_bg_texture = load(path) as Texture2D


func _build_background_layer() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MenuBackground"
	layer.layer = -20
	add_child(layer)

	var root := Control.new()
	root.name = "BgRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	if _bg_texture != null:
		var tex := TextureRect.new()
		tex.name = "BgTexture"
		tex.texture = _bg_texture
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex.modulate = Color(0.62, 0.72, 0.9, 0.5)
		root.add_child(tex)
		var vignette := ColorRect.new()
		vignette.name = "BgVignette"
		vignette.color = Color(0.01, 0.03, 0.07, 0.55)
		vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(vignette)

	_grid_overlay = StaticGridOverlay.new()
	_grid_overlay.name = "GridOverlay"
	_grid_overlay.modulate.a = 0.04
	root.add_child(_grid_overlay)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MenuUI"
	layer.layer = 10
	add_child(layer)

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# عنوان اللعبة
	var title := Label.new()
	title.name = "GameTitle"
	title.text = "DEUS EX CODE"
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 26.0
	title.offset_bottom = 80.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(title, 40, DeusUiKit.C_ACCENT, false)
	title.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.add_child(title)

	_subtitle_label = Label.new()
	_subtitle_label.name = "Subtitle"
	_subtitle_label.text = LANG.pick("The Code Decides... And You Choose", "الكود يحكم... وأنت تختار")
	_subtitle_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_subtitle_label.offset_top = 80.0
	_subtitle_label.offset_bottom = 112.0
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(_subtitle_label, 15, DeusUiKit.C_TEXT_DIM)
	root.add_child(_subtitle_label)

	_lang_btn = _make_menu_button(LANG.get_toggle_button_text(), _on_toggle_language, 12, 34.0)
	_lang_btn.name = "LanguageToggleButton"
	_lang_btn.custom_minimum_size = Vector2(160.0, 34.0)
	_lang_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lang_btn.offset_left = -182.0
	_lang_btn.offset_right = -18.0
	_lang_btn.offset_top = 18.0
	_lang_btn.offset_bottom = 52.0
	root.add_child(_lang_btn)

	# تخطيط من عمودين: أزرار القيادة + بطاقة حالة الحملة
	var center := CenterContainer.new()
	center.name = "MenuCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 128.0
	center.offset_bottom = -56.0
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(center)

	var columns := HBoxContainer.new()
	columns.name = "MenuColumns"
	columns.add_theme_constant_override("separation", 28)
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(columns)

	_menu_vbox = VBoxContainer.new()
	_menu_vbox.name = "MenuButtons"
	_menu_vbox.custom_minimum_size = Vector2(340.0, 0.0)
	_menu_vbox.add_theme_constant_override("separation", 10)
	_menu_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_child(_menu_vbox)

	_continue_btn = _make_menu_button("▶ متابعة الحملة", _on_continue_pressed, 15, 44.0)
	_menu_vbox.add_child(_continue_btn)

	_new_game_btn = _make_menu_button("✦ حملة جديدة", _on_new_game_pressed, 15, 44.0)
	_menu_vbox.add_child(_new_game_btn)

	_conflict_btn = _make_menu_button("⚔️ ساحات الصراع (5 فصائل)", func() -> void: FLOW.open_conflict_hub(get_tree()), 13, 40.0)
	_menu_vbox.add_child(_conflict_btn)

	_boss_btn = _make_menu_button("🦖 صراع البطل والسايبر ديناصور", func() -> void: FLOW.open_boss_showdown(get_tree(), FLOW.MAIN_MENU_SCENE), 13, 38.0)
	_boss_btn.name = "BossShowdownButton"
	_menu_vbox.add_child(_boss_btn)

	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 10)
	_menu_vbox.add_child(progress_row)
	_ach_btn = _make_menu_button("🏆 الإنجازات", _on_achievements_pressed, 13, 40.0)
	_ach_btn.custom_minimum_size = Vector2(0.0, 40.0)
	_ach_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_row.add_child(_ach_btn)
	_prog_btn = _make_menu_button("🧬 شجرة التقدم", _on_progression_pressed, 13, 40.0)
	_prog_btn.custom_minimum_size = Vector2(0.0, 40.0)
	_prog_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_row.add_child(_prog_btn)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 10)
	_menu_vbox.add_child(util_row)
	_opt_btn = _make_menu_button("⚙ الإعدادات", _on_options_pressed, 13, 38.0)
	_opt_btn.custom_minimum_size = Vector2(0.0, 38.0)
	_opt_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	util_row.add_child(_opt_btn)
	_intro_btn = _make_menu_button("🎬 المقدمة", _on_replay_intro, 13, 38.0)
	_intro_btn.custom_minimum_size = Vector2(0.0, 38.0)
	_intro_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	util_row.add_child(_intro_btn)

	_quit_btn = _make_menu_button("⏻ الخروج", _on_quit_pressed, 13, 38.0)
	_menu_vbox.add_child(_quit_btn)

	columns.add_child(_build_summary_card())

	_refresh_continue_state()
	_refresh_summary_card()
	_apply_language_texts()

	# شريط سفلي: الإصدار
	var footer := Label.new()
	footer.name = "VersionFooter"
	footer.text = "Godot 4.7.2 — Cyber-Olympics Build"
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -46.0
	footer.offset_bottom = -18.0
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(footer, 11, DeusUiKit.C_TEXT_DIM, false)
	footer.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.add_child(footer)

	# لوحة الإعدادات (مخفية افتراضيًا)
	_options_panel = OPTIONS_SCRIPT.new()
	root.add_child(_options_panel)

	# لوحة الإنجازات (مخفية افتراضيًا)
	_achievements_panel = ACHIEVEMENTS_SCRIPT.new()
	_achievements_panel.visibility_changed.connect(_refresh_summary_card)
	root.add_child(_achievements_panel)

	# لوحة شجرة التقدم (مخفية افتراضيًا)
	_progression_panel = PROGRESSION_SCRIPT.new()
	if _progression_panel.has_signal("perks_changed"):
		_progression_panel.connect("perks_changed", _refresh_summary_card)
	_progression_panel.visibility_changed.connect(_refresh_summary_card)
	root.add_child(_progression_panel)

	# Toast للإنجازات الجديدة (يظهر أيضًا في أي مشهد يُنشئه)
	TOAST_SCRIPT.create(self)
	UI_AUDIO.attach_to_control_tree(root)


func _build_summary_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "CampaignSummaryCard"
	card.custom_minimum_size = Vector2(360.0, 290.0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.07, 0.14, 0.90)
	st.border_color = Color(0.0, 0.83, 1.0, 0.55)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.content_margin_left = 20.0
	st.content_margin_right = 20.0
	st.content_margin_top = 18.0
	st.content_margin_bottom = 18.0
	card.add_theme_stylebox_override("panel", st)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	_summary_hdr_lbl = Label.new()
	_summary_hdr_lbl.text = "📡 حالة القيادة — DEUS"
	DeusUiKit.style_label(_summary_hdr_lbl, 18, DeusUiKit.C_ACCENT)
	v.add_child(_summary_hdr_lbl)
	v.add_child(HSeparator.new())

	_summary_progress_lbl = Label.new()
	DeusUiKit.style_label(_summary_progress_lbl, 13, DeusUiKit.C_TEXT)
	v.add_child(_summary_progress_lbl)

	_summary_progress_bar = ProgressBar.new()
	_summary_progress_bar.min_value = 0.0
	_summary_progress_bar.max_value = float(maxi(FLOW.get_stage_count(), 1))
	_summary_progress_bar.show_percentage = false
	_summary_progress_bar.custom_minimum_size = Vector2(0.0, 10.0)
	v.add_child(_summary_progress_bar)

	_summary_next_lbl = Label.new()
	_summary_next_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(_summary_next_lbl, 12, DeusUiKit.C_OK)
	v.add_child(_summary_next_lbl)

	_summary_factions_lbl = Label.new()
	_summary_factions_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(_summary_factions_lbl, 12, DeusUiKit.C_TEXT_DIM)
	v.add_child(_summary_factions_lbl)

	_summary_ach_lbl = Label.new()
	_summary_ach_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(_summary_ach_lbl, 12, DeusUiKit.C_WARN)
	v.add_child(_summary_ach_lbl)

	return card


func _refresh_summary_card() -> void:
	var cs: Node = get_node_or_null("/root/CampaignState")
	var completed: int = 0
	var total: int = FLOW.get_stage_count()
	var next_title: String = "ابدأ المهمة الأولى"
	var factions_text: String = "DEUS"
	if cs != null:
		completed = int(cs.call("get_completed_count"))
		total = int(cs.call("get_stage_count"))
		var next_stage: Dictionary = cs.call("get_first_unlocked_incomplete_stage")
		if next_stage.is_empty() and completed >= total:
			next_title = "✅ أُكملت جميع مراحل الحملة!"
		elif not next_stage.is_empty():
			next_title = "المهمة القادمة: %s" % str(next_stage.get("title_ar", ""))
		var ids: Array = cs.call("get_unlocked_faction_ids") as Array
		var f_names: Array[String] = []
		for f: Variant in ids:
			f_names.append(str(f).to_upper())
		if not f_names.is_empty():
			factions_text = " — ".join(f_names)

	var is_en: bool = LANG.is_english()
	if _summary_progress_lbl != null:
		_summary_progress_lbl.text = ("Progress: %d / %d stages completed" % [completed, total]) if is_en else ("التقدم: %d / %d مراحل مكتملة" % [completed, total])
	if _summary_progress_bar != null:
		_summary_progress_bar.max_value = float(maxi(total, 1))
		_summary_progress_bar.value = float(completed)
	if _summary_next_lbl != null:
		if completed >= total and total > 0:
			_summary_next_lbl.text = "✅ All campaign stages completed!" if is_en else "✅ أُكملت جميع مراحل الحملة!"
		else:
			_summary_next_lbl.text = ("Next Mission: " + next_title) if is_en else next_title
	if _summary_factions_lbl != null:
		_summary_factions_lbl.text = ("Unlocked Factions: " + factions_text) if is_en else ("الفصائل المفتوحة: " + factions_text)

	var ach: Node = get_node_or_null("/root/Achievements")
	if _summary_ach_lbl != null:
		if ach != null:
			var u_cnt: int = int(ach.call("get_unlocked_count"))
			var t_cnt: int = int(ach.call("get_total_count"))
			var earned: int = int(ach.call("get_total_reward_points"))
			var spent: int = PROGRESSION_SCRIPT._get_spent_points()
			var avail: int = maxi(0, earned - spent)
			var ach_fmt: String = (
				"🏆 Achievements: %d / %d | 🧬 Points: %d"
				if is_en
				else "🏆 الإنجازات: %d / %d | 🧬 نقاط متاحة: %d"
			)
			_summary_ach_lbl.text = ach_fmt % [u_cnt, t_cnt, avail]
		else:
			_summary_ach_lbl.text = "🏆 Achievements: Ready" if is_en else "🏆 الإنجازات: جاهزة للتتبع"


func _make_menu_button(label_text: String, handler: Callable, font_size: int, height: float = 42.0) -> Button:
	var btn := Button.new()
	btn.name = "MenuBtn_" + str(_btn_counter)
	_btn_counter += 1
	btn.text = label_text
	btn.custom_minimum_size = Vector2(340.0, height)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	DeusUiKit.style_button(btn, font_size)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.04, 0.08, 0.16, 0.88)
	normal.border_color = DeusUiKit.C_ACCENT
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	btn.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.05, 0.16, 0.28, 0.96)
	hover.border_color = DeusUiKit.C_OK
	btn.add_theme_stylebox_override("hover", hover)

	var press := normal.duplicate() as StyleBoxFlat
	press.bg_color = Color(0.07, 0.22, 0.36, 1.0)
	btn.add_theme_stylebox_override("pressed", press)
	btn.pressed.connect(handler)
	return btn


func _refresh_continue_state() -> void:
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs == null:
		return
	var completed: int = int(cs.call("get_completed_count"))
	var is_en: bool = LANG.is_english()
	if completed == 0 and str(cs.get("last_played_stage_id")) == "":
		_continue_btn.disabled = true
		_continue_btn.modulate = Color(1.0, 1.0, 1.0, 0.45)
		_continue_btn.text = "▶ Continue Campaign" if is_en else "▶ متابعة الحملة"
		_continue_btn.tooltip_text = "No saved progress yet" if is_en else "لا يوجد تقدم محفوظ بعد"
	else:
		_continue_btn.disabled = false
		_continue_btn.modulate = Color.WHITE
		_continue_btn.tooltip_text = ""
		var next_stage: Dictionary = cs.call("get_first_unlocked_incomplete_stage")
		if not next_stage.is_empty():
			var st_title: String = str(next_stage.get("title_en", next_stage.get("title_ar", "Campaign"))) if is_en else str(next_stage.get("title_ar", "الحملة"))
			_continue_btn.text = ("▶ Continue: %s" if is_en else "▶ متابعة: %s") % st_title


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * 0.35, TAU)
	_title_glow = fmod(_title_glow + delta * 0.6, TAU)
	if _grid_overlay != null:
		_grid_overlay.modulate.a = (sin(_phase) * 0.5 + 0.5) * 0.05 + 0.02
	if _subtitle_label != null:
		_subtitle_label.modulate.a = 0.72 + sin(_phase * 2.0) * 0.18


func _start_bgm() -> void:
	if not ResourceLoader.exists(BGM_PATH):
		return
	# لا تشغيل صوت في وضع headless (اختبارات/CI) — تفادي تسريب AudioStreamPlaybackWAV عند الخروج
	if DisplayServer.get_name() == "headless":
		return
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "MenuBGM"
	_bgm_player.stream = load(BGM_PATH) as AudioStream
	_bgm_player.bus = &"BGM"
	_bgm_player.volume_db = -6.0
	_bgm_player.autoplay = true
	add_child(_bgm_player)
	_bgm_player.play()


func _on_continue_pressed() -> void:
	FLOW.mark_intro_shown_this_session()
	get_tree().change_scene_to_file(FLOW.SECTOR_MAP_SCENE)


func _on_new_game_pressed() -> void:
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null:
		cs.call("reset_progress")
	FLOW.reset_intro_seen()
	FLOW.reset_intro_session()
	# حملة جديدة → المقدمة ثم خريطة القطاعات
	if FLOW.show_intro(get_tree()):
		return
	get_tree().change_scene_to_file(FLOW.SECTOR_MAP_SCENE)


func _on_options_pressed() -> void:
	if _options_panel != null and _options_panel.has_method("open_panel"):
		_options_panel.call("open_panel")


func _on_achievements_pressed() -> void:
	if _achievements_panel != null and _achievements_panel.has_method("open_panel"):
		_achievements_panel.call("open_panel")


func _on_progression_pressed() -> void:
	if _progression_panel != null and _progression_panel.has_method("open_panel"):
		_progression_panel.call("open_panel")


func _on_toggle_language() -> void:
	LANG.toggle_lang(true)
	_apply_language_texts()


func _apply_language_texts() -> void:
	var is_en: bool = LANG.is_english()
	if _lang_btn != null:
		_lang_btn.text = LANG.get_toggle_button_text()
	if _subtitle_label != null:
		_subtitle_label.text = "The Code Decides... And You Choose" if is_en else "الكود يحكم... وأنت تختار"
	if _new_game_btn != null:
		_new_game_btn.text = "✦ New Campaign" if is_en else "✦ حملة جديدة"
	if _conflict_btn != null:
		_conflict_btn.text = "⚔️ Conflict Arenas (5 Factions)" if is_en else "⚔️ ساحات الصراع (5 فصائل)"
	if _boss_btn != null:
		_boss_btn.text = "🦖 Hero vs Rogue Cyber-Rex" if is_en else "🦖 صراع البطل والسايبر ديناصور"
	if _ach_btn != null:
		_ach_btn.text = "🏆 Achievements" if is_en else "🏆 الإنجازات"
	if _prog_btn != null:
		_prog_btn.text = "🧬 Tech Tree" if is_en else "🧬 شجرة التقدم"
	if _opt_btn != null:
		_opt_btn.text = "⚙ Options" if is_en else "⚙ الإعدادات"
	if _intro_btn != null:
		_intro_btn.text = "🎬 Intro" if is_en else "🎬 المقدمة"
	if _quit_btn != null:
		_quit_btn.text = "⏻ Exit" if is_en else "⏻ الخروج"
	if _summary_hdr_lbl != null:
		_summary_hdr_lbl.text = "📡 Command Status — DEUS" if is_en else "📡 حالة القيادة — DEUS"
	_refresh_continue_state()
	_refresh_summary_card()


func _on_replay_intro() -> void:
	FLOW.set_intro_return_target("main_menu")
	FLOW.show_intro(get_tree())


func _on_quit_pressed() -> void:
	get_tree().quit()
