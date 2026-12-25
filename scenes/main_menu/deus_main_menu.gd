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
const SAVE_SLOTS_SCRIPT := preload("res://ui/hud/deus_save_slots_panel.gd")
const AUTOSAVE_IND_SCRIPT := preload("res://ui/hud/deus_autosave_indicator.gd")
const TOAST_SCRIPT := preload("res://ui/hud/deus_achievement_toast.gd")
const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")
const LANG := preload("res://scripts/core/rts_language.gd")
const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")

const BGM_PATH: String = "res://assets/sounds/bgm/cyber_olympics_synthwave.wav"

const C_BG_TOP: Color = Color("#F4EDE1")
const C_BG_BOTTOM: Color = Color("#EAE0D0")

var _phase: float = 0.0
var _bg_texture: Texture2D = null
var _continue_btn: Button = null
var _new_game_btn: Button = null
var _save_slots_btn: Button = null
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
var _save_slots_panel: Control = null
var _autosave_ind: CanvasLayer = null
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
		var col := Color(0.58, 0.50, 0.40, 1.0)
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
	# طبّق الإعدادات واللغة ومقياس الواجهة المحفوظ قبل أي مشهد
	OPTIONS_SCRIPT.apply_saved_at_boot()
	PLATFORM.apply_window_ui_scale(get_tree())
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub != null and hub.has_signal("back_requested") and not hub.is_connected("back_requested", _on_back_requested):
		hub.connect("back_requested", _on_back_requested)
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
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub != null and hub.has_signal("back_requested") and hub.is_connected("back_requested", _on_back_requested):
		hub.disconnect("back_requested", _on_back_requested)
	if _bgm_player != null:
		# تفادي تسريب AudioStreamPlaybackWAV: أوقف وأفرد المشغّل وافرغ الـ stream فورًا
		_bgm_player.stop()
		_bgm_player.stream = null
		remove_child(_bgm_player)
		_bgm_player.free()
		_bgm_player = null


func _on_back_requested() -> void:
	for panel: Control in [_options_panel, _achievements_panel, _progression_panel, _save_slots_panel]:
		if panel != null and panel.visible:
			if panel.has_method("close_panel"):
				panel.call("close_panel")
			else:
				panel.visible = false
			return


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

	var base_bg := ColorRect.new()
	base_bg.name = "BaseLightBg"
	base_bg.color = DeusUiKit.L_BG
	base_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(base_bg)

	if _bg_texture != null:
		var tex := TextureRect.new()
		tex.name = "BgTexture"
		tex.texture = _bg_texture
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex.modulate = Color(0.96, 0.92, 0.85, 0.18)
		root.add_child(tex)
		var frost_veil := ColorRect.new()
		frost_veil.name = "BgVignette"
		frost_veil.color = Color(0.97, 0.94, 0.89, 0.76)
		frost_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(frost_veil)

	_grid_overlay = StaticGridOverlay.new()
	_grid_overlay.name = "GridOverlay"
	_grid_overlay.modulate.a = 0.07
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
	title.offset_bottom = 82.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(title, 42, DeusUiKit.L_TEXT, false)
	title.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.add_child(title)

	_subtitle_label = Label.new()
	_subtitle_label.name = "Subtitle"
	_subtitle_label.text = LANG.pick("The Code Decides... And You Choose", "الكود يحكم... وأنت تختار")
	_subtitle_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_subtitle_label.offset_top = 84.0
	_subtitle_label.offset_bottom = 114.0
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(_subtitle_label, 15, DeusUiKit.L_ACCENT)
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

	# تخطيط من عمودين داخل ScrollContainer متجاوب مع شاشات الهواتف الصغيرة و Safe Area
	var safe_m: Dictionary = PLATFORM.get_safe_area_margins(get_viewport())
	var body_scroll := ScrollContainer.new()
	body_scroll.name = "MenuBodyScroll"
	body_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body_scroll.offset_left = float(safe_m.get("left", 0.0))
	body_scroll.offset_right = -float(safe_m.get("right", 0.0))
	body_scroll.offset_top = 120.0 + float(safe_m.get("top", 0.0))
	body_scroll.offset_bottom = -52.0 - float(safe_m.get("bottom", 0.0))
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(body_scroll)

	var center := CenterContainer.new()
	center.name = "MenuCenter"
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	body_scroll.add_child(center)

	var columns := HBoxContainer.new()
	columns.name = "MenuColumns"
	columns.add_theme_constant_override("separation", 28)
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(columns)

	var cmd_card := PanelContainer.new()
	cmd_card.name = "CommandMenuCard"
	cmd_card.add_theme_stylebox_override(
		"panel",
		DeusUiKit.make_frost_card_style(DeusUiKit.L_ACCENT, 18, true, 18.0, 16.0)
	)
	columns.add_child(cmd_card)

	_menu_vbox = VBoxContainer.new()
	_menu_vbox.name = "MenuButtons"
	_menu_vbox.custom_minimum_size = Vector2(340.0, 0.0)
	_menu_vbox.add_theme_constant_override("separation", 10)
	_menu_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cmd_card.add_child(_menu_vbox)

	_continue_btn = _make_menu_button("▶ متابعة الحملة", _on_continue_pressed, 15, 44.0, true, DeusUiKit.L_ACCENT)
	_menu_vbox.add_child(_continue_btn)

	_new_game_btn = _make_menu_button("✦ حملة جديدة", _on_new_game_pressed, 15, 44.0, true, DeusUiKit.L_OK)
	_menu_vbox.add_child(_new_game_btn)

	_save_slots_btn = _make_menu_button("💾 الحفظ والتحميل (3 خانات)", _on_save_slots_pressed, 13, 38.0, false, DeusUiKit.L_ACCENT)
	_save_slots_btn.name = "SaveSlotsMenuButton"
	_menu_vbox.add_child(_save_slots_btn)

	_conflict_btn = _make_menu_button("⚔️ ساحات الصراع (5 فصائل)", func() -> void: FLOW.open_conflict_hub(get_tree()), 13, 40.0)
	_menu_vbox.add_child(_conflict_btn)

	_boss_btn = _make_menu_button(
		"🦖 صراع البطل والسايبر ديناصور",
		func() -> void: FLOW.open_boss_showdown(get_tree(), FLOW.MAIN_MENU_SCENE),
		13,
		38.0,
		false,
		DeusUiKit.L_WARN
	)
	_boss_btn.name = "BossShowdownButton"
	_menu_vbox.add_child(_boss_btn)

	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 10)
	_menu_vbox.add_child(progress_row)
	_ach_btn = _make_menu_button("🏆 الإنجازات", _on_achievements_pressed, 13, 40.0, false, DeusUiKit.L_WARN)
	_ach_btn.custom_minimum_size = Vector2(0.0, 40.0)
	_ach_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_row.add_child(_ach_btn)
	_prog_btn = _make_menu_button("🧬 شجرة التقدم", _on_progression_pressed, 13, 40.0, false, DeusUiKit.L_PURPLE)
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
	_intro_btn = _make_menu_button("🎬 المقدمة", _on_replay_intro, 13, 38.0, false, DeusUiKit.L_OK)
	_intro_btn.custom_minimum_size = Vector2(0.0, 38.0)
	_intro_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	util_row.add_child(_intro_btn)

	_quit_btn = _make_menu_button("⏻ الخروج", _on_quit_pressed, 13, 38.0, false, DeusUiKit.L_DANGER)
	_quit_btn.visible = not PLATFORM.is_ios()
	_menu_vbox.add_child(_quit_btn)

	columns.add_child(_build_summary_card())

	_refresh_continue_state()
	_refresh_summary_card()
	_apply_language_texts()

	# شريط سفلي: الإصدار
	var footer := Label.new()
	footer.name = "VersionFooter"
	footer.text = "Godot 4.8 — Cyber-Olympics Build"
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -46.0
	footer.offset_bottom = -18.0
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(footer, 11, DeusUiKit.L_TEXT_SUBTLE, false)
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

	# لوحة خانات الحفظ والتحميل (3 خانات) ومؤشر الحفظ التلقائي
	_save_slots_panel = SAVE_SLOTS_SCRIPT.new()
	_save_slots_panel.name = "SaveSlotsPanel"
	_save_slots_panel.connect("slot_saved", func(_idx: int) -> void:
		if _autosave_ind != null:
			_autosave_ind.call("show_state", "saved")
		_refresh_continue_state()
		_refresh_summary_card()
	)
	_save_slots_panel.connect("slot_loaded", func(_idx: int) -> void:
		_refresh_continue_state()
		_refresh_summary_card()
	)
	root.add_child(_save_slots_panel)

	_autosave_ind = AUTOSAVE_IND_SCRIPT.create(self)

	# Toast للإنجازات الجديدة (يظهر أيضًا في أي مشهد يُنشئه)
	TOAST_SCRIPT.create(self)
	UI_AUDIO.attach_to_control_tree(root)


func _build_summary_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "CampaignSummaryCard"
	card.custom_minimum_size = Vector2(380.0, 310.0)
	card.add_theme_stylebox_override(
		"panel",
		DeusUiKit.make_frost_card_style(DeusUiKit.L_OK, 18, true, 22.0, 18.0)
	)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	_summary_hdr_lbl = Label.new()
	_summary_hdr_lbl.text = "📡 حالة القيادة — DEUS"
	DeusUiKit.style_label(_summary_hdr_lbl, 18, DeusUiKit.L_TEXT)
	v.add_child(_summary_hdr_lbl)

	var sep := HSeparator.new()
	var sep_st := StyleBoxLine.new()
	sep_st.color = DeusUiKit.L_BORDER
	sep_st.thickness = 1
	sep.add_theme_stylebox_override("separator", sep_st)
	v.add_child(sep)

	_summary_progress_lbl = Label.new()
	DeusUiKit.style_label(_summary_progress_lbl, 13, DeusUiKit.L_ACCENT)
	v.add_child(_summary_progress_lbl)

	_summary_progress_bar = ProgressBar.new()
	_summary_progress_bar.min_value = 0.0
	_summary_progress_bar.max_value = float(maxi(FLOW.get_stage_count(), 1))
	_summary_progress_bar.show_percentage = false
	_summary_progress_bar.custom_minimum_size = Vector2(0.0, 12.0)
	DeusUiKit.style_frost_progress_bar(_summary_progress_bar, DeusUiKit.L_OK)
	v.add_child(_summary_progress_bar)

	_summary_next_lbl = Label.new()
	_summary_next_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(_summary_next_lbl, 12, DeusUiKit.L_OK)
	v.add_child(_summary_next_lbl)

	_summary_factions_lbl = Label.new()
	_summary_factions_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(_summary_factions_lbl, 12, DeusUiKit.L_TEXT_MUTED)
	v.add_child(_summary_factions_lbl)

	_summary_ach_lbl = Label.new()
	_summary_ach_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(_summary_ach_lbl, 12, DeusUiKit.L_WARN)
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
			next_title = FLOW.get_stage_title(next_stage)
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
			_summary_next_lbl.text = ("Next Mission: " + next_title) if is_en else ("المهمة القادمة: " + next_title)
		_summary_next_lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR if is_en else Control.LAYOUT_DIRECTION_RTL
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


func _make_menu_button(
	label_text: String,
	handler: Callable,
	font_size: int,
	height: float = 42.0,
	primary: bool = false,
	accent: Color = DeusUiKit.L_ACCENT
) -> Button:
	var btn := Button.new()
	btn.name = "MenuBtn_" + str(_btn_counter)
	_btn_counter += 1
	btn.text = label_text
	btn.custom_minimum_size = Vector2(340.0, height)
	btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_frost_button(btn, font_size, primary, accent, 10)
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
		_continue_btn.modulate = Color(1.0, 1.0, 1.0, 0.85)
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
		_grid_overlay.modulate.a = (sin(_phase) * 0.5 + 0.5) * 0.04 + 0.05
	if _subtitle_label != null:
		_subtitle_label.modulate.a = 0.82 + sin(_phase * 2.0) * 0.14


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		if _bgm_player != null and is_instance_valid(_bgm_player) and _bgm_player.stream != null:
			if DisplayServer.get_name() != "headless" and not _bgm_player.playing:
				_ensure_bgm_unmuted()
				_bgm_player.play()


func _ensure_bgm_unmuted() -> void:
	var bgm_idx: int = AudioServer.get_bus_index("BGM")
	if bgm_idx >= 0 and AudioServer.get_bus_volume_db(bgm_idx) > -70.0:
		AudioServer.set_bus_mute(bgm_idx, false)


func _start_bgm() -> void:
	if not ResourceLoader.exists(BGM_PATH):
		return
	# لا تشغيل صوت في وضع headless (اختبارات/CI) — تفادي تسريب AudioStreamPlaybackWAV عند الخروج
	if DisplayServer.get_name() == "headless":
		return
	_ensure_bgm_unmuted()
	var st: AudioStream = load(BGM_PATH) as AudioStream
	if st == null:
		return
	RTSAudioDeck.enable_stream_loop(st)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "MenuBGM"
	_bgm_player.stream = st
	_bgm_player.bus = &"BGM"
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.volume_db = -5.0
	_bgm_player.autoplay = true
	_bgm_player.finished.connect(func() -> void:
		if _bgm_player != null and is_instance_valid(_bgm_player) and _bgm_player.is_inside_tree():
			_ensure_bgm_unmuted()
			_bgm_player.play()
	)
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


func _on_save_slots_pressed() -> void:
	if _save_slots_panel != null and _save_slots_panel.has_method("open_panel"):
		_save_slots_panel.call("open_panel")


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
	if _save_slots_btn != null:
		_save_slots_btn.text = "💾 Save & Load (3 Slots)" if is_en else "💾 الحفظ والتحميل (3 خانات)"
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
