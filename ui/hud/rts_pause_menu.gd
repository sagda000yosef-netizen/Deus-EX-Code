class_name RTSPauseMenu
extends CanvasLayer

## قائمة الإيقاف المؤقت الموحدة للمعارك (ESC Pause Menu).
## - توقف الشجرة بأمان وتوفر: استئناف / إعادة المرحلة / الإعدادات والصعوبة / دليل التحكم / خريطة القطاعات / القائمة الرئيسية.
## - تفك الإيقاف المؤقت دائماً عند الإغلاق أو الانتقال أو الخروج من الشجرة.

signal pause_state_changed(is_paused: bool)

const OPTIONS_SCRIPT := preload("res://ui/hud/deus_options_panel.gd")
const SAVE_SLOTS_SCRIPT := preload("res://ui/hud/deus_save_slots_panel.gd")
const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")
const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const LANG := preload("res://scripts/core/rts_language.gd")
const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")

var _building_mgr: Node = null
var _stage_title_ar: String = ""
var _paused: bool = false

var _pause_btn: Button = null
var _overlay: Control = null
var _hdr_lbl: Label = null
var _title_lbl: Label = null
var _diff_lbl: Label = null
var _resume_btn: Button = null
var _save_slots_btn: Button = null
var _restart_btn: Button = null
var _options_btn: Button = null
var _fullscreen_btn: Button = null
var _controls_btn: Button = null
var _map_btn: Button = null
var _menu_btn: Button = null
var _controls_box: PanelContainer = null
var _controls_lbl: Label = null
var _options_panel: PanelContainer = null
var _save_slots_panel: PanelContainer = null


func _ready() -> void:
	name = "RTSPauseMenu"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub != null and hub.has_signal("back_requested") and not hub.is_connected("back_requested", _on_back_requested):
		hub.connect("back_requested", _on_back_requested)


func _exit_tree() -> void:
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub != null and hub.has_signal("back_requested") and hub.is_connected("back_requested", _on_back_requested):
		hub.disconnect("back_requested", _on_back_requested)
	_set_paused_safe(false)


func mount(top_hbox: HBoxContainer, building_mgr: Node = null, stage_title_ar: String = "") -> Button:
	_building_mgr = building_mgr
	_stage_title_ar = stage_title_ar

	if top_hbox != null and (_pause_btn == null or not is_instance_valid(_pause_btn)):
		_pause_btn = Button.new()
		_pause_btn.name = "PauseMenuButton"
		_pause_btn.text = "⏸ [Esc]"
		_pause_btn.focus_mode = Control.FOCUS_NONE
		_pause_btn.add_theme_font_size_override("font_size", 11)
		_pause_btn.pressed.connect(toggle_pause)
		top_hbox.add_child(_pause_btn)

	_build_overlay()
	return _pause_btn


func _build_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return

	_overlay = ColorRect.new()
	_overlay.name = "PauseOverlay"
	_overlay.visible = false
	_overlay.color = Color(0.20, 0.16, 0.12, 0.44)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)

	var style: StyleBoxFlat = DeusUiKit.make_frost_card_style(DeusUiKit.L_ACCENT, 18, true, 24.0, 20.0)
	style.shadow_size = 24
	style.shadow_color = Color(0.28, 0.20, 0.12, 0.24)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(410.0, 0.0)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	panel.add_child(vb)

	_hdr_lbl = Label.new()
	_hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(_hdr_lbl, 20, DeusUiKit.L_TEXT)
	vb.add_child(_hdr_lbl)

	_title_lbl = Label.new()
	_title_lbl.text = _stage_title_ar
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(_title_lbl, 12, DeusUiKit.L_TEXT_MUTED)
	_title_lbl.visible = not _stage_title_ar.is_empty()
	vb.add_child(_title_lbl)

	_diff_lbl = Label.new()
	_diff_lbl.name = "PauseDifficultyLabel"
	_diff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(_diff_lbl, 12, DeusUiKit.L_PURPLE)
	vb.add_child(_diff_lbl)

	vb.add_child(DeusUiKit.make_warm_separator())

	_resume_btn = _make_btn("ResumeButton", "", DeusUiKit.L_OK, close_pause, true)
	_save_slots_btn = _make_btn("PauseSaveSlotsButton", "", DeusUiKit.L_ACCENT, _open_save_slots, false)
	_restart_btn = _make_btn("RestartStageButton", "", DeusUiKit.L_ACCENT, _restart_stage, false)
	_options_btn = _make_btn("PauseOptionsButton", "", DeusUiKit.L_WARN, _open_options, false)
	_fullscreen_btn = _make_btn(
		"PauseFullscreenButton", "", DeusUiKit.L_ACCENT, _toggle_fullscreen, false
	)
	_fullscreen_btn.visible = not PLATFORM.is_mobile()
	_controls_btn = _make_btn("PauseControlsButton", "", DeusUiKit.L_PURPLE, _toggle_controls, false)
	_map_btn = _make_btn("PauseSectorMapButton", "", DeusUiKit.L_OK, _go_sector_map, false)
	_menu_btn = _make_btn("PauseMainMenuButton", "", DeusUiKit.L_DANGER, _go_main_menu, false)
	var menu_btns: Array[Button] = [
		_resume_btn, _save_slots_btn, _restart_btn, _options_btn, _fullscreen_btn, _controls_btn, _map_btn, _menu_btn
	]
	for b: Button in menu_btns:
		vb.add_child(b)

	_controls_box = PanelContainer.new()
	_controls_box.name = "PauseControlsBox"
	_controls_box.visible = false
	var c_st: StyleBoxFlat = DeusUiKit.make_frost_subcard_style(DeusUiKit.L_PURPLE, 10, 12.0, 8.0)
	_controls_box.add_theme_stylebox_override("panel", c_st)
	_controls_lbl = Label.new()
	_controls_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(_controls_lbl, 11, DeusUiKit.L_TEXT_MUTED)
	_controls_box.add_child(_controls_lbl)
	vb.add_child(_controls_box)

	_options_panel = OPTIONS_SCRIPT.new() as PanelContainer
	_options_panel.name = "PauseOptionsPanel"
	add_child(_options_panel)
	_options_panel.visibility_changed.connect(_on_options_visibility_changed)

	_save_slots_panel = SAVE_SLOTS_SCRIPT.new() as PanelContainer
	_save_slots_panel.name = "PauseSaveSlotsPanel"
	add_child(_save_slots_panel)
	_apply_language_texts()


func _make_btn(node_name: String, txt: String, col: Color, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, 36.0)
	DeusUiKit.style_frost_button(b, 13, primary, col, 10)
	b.pressed.connect(func() -> void:
		UI_AUDIO.play_ui(self, "ui_click", -4.0)
		cb.call()
	)
	return b


func _apply_language_texts() -> void:
	LANG.apply_direction(_overlay)
	if _hdr_lbl != null:
		_hdr_lbl.text = LANG.pick("⏸ TACTICAL PAUSE", "⏸ إيقاف تكتيكي مؤقت")
	if _resume_btn != null:
		_resume_btn.text = LANG.pick("▶ Resume Battle", "▶ استئناف المعركة")
	if _save_slots_btn != null:
		_save_slots_btn.text = LANG.pick("💾 Save / Load", "💾 الحفظ والتحميل")
	if _restart_btn != null:
		_restart_btn.text = LANG.pick("🔄 Restart Stage", "🔄 إعادة المرحلة")
	if _options_btn != null:
		_options_btn.text = LANG.pick("⚙️ Settings & Difficulty", "⚙️ الإعدادات والصعوبة")
	if _fullscreen_btn != null:
		var hub: Node = get_node_or_null("/root/PlayerInputHub")
		var is_fs: bool = (
			hub != null and hub.has_method("is_fullscreen") and bool(hub.call("is_fullscreen"))
		)
		_fullscreen_btn.text = (
			LANG.pick("🖥️ Windowed [F11]", "🖥️ وضع النافذة [F11]")
			if is_fs
			else LANG.pick("🖥️ Fullscreen [F11]", "🖥️ ملء الشاشة [F11]")
		)
	if _controls_btn != null:
		_controls_btn.text = LANG.pick("🎮 Controls Guide", "🎮 دليل التحكم")
	if _map_btn != null:
		_map_btn.text = LANG.pick("🗺️ Sector Map", "🗺️ خريطة القطاعات")
	if _menu_btn != null:
		_menu_btn.text = LANG.pick("🏠 Main Menu", "🏠 القائمة الرئيسية")
	if _controls_lbl != null:
		var controls_en: String = (
			"• LMB / Drag: Select | RMB: Move/Attack (Double-Click: Sprint)\n"
			+ "• Touch: Tap unit to select | Tap ground to move (Double-Tap: Sprint) | Pinch: Zoom\n"
			+ "• [A] + LMB: Attack-Move | [X]: Hold | [R]: Walk/Sprint | [1-5]: Squads\n"
			+ "• [F]: Faction Protocol | [M]: Toggle Radar | [Tab]: Objectives\n"
			+ "• [E]: Hero Direct Control (WASD + Space Jump + 1/2/3 Weapon + LMB Fire)"
		)
		var controls_ar: String = (
			"• يسار / سحب: تحديد | يمين: حركة/هجوم (مزدوج: جري)\n"
			+ "• الهاتف: لمس الوحدة للتحديد | لمس الأرض للحركة (مزدوج: جري) | بإصبعين: تقريب وسحب\n"
			+ "• [A] + يسار: هجوم-تحرك | [X]: ثبات | [R]: مشي/جري | [1-5]: المجموعات\n"
			+ "• [F]: البروتوكول التكتيكي | [M]: إظهار/إخفاء الرادار | [Tab]: الأهداف\n"
			+ "• [E]: قيادة البطل (WASD + Space قفز + 1/2/3 سلاح + كليك إطلاق)"
		)
		_controls_lbl.text = LANG.pick(controls_en, controls_ar)
	_refresh_difficulty_badge()


func _refresh_difficulty_badge() -> void:
	if _diff_lbl != null:
		_diff_lbl.text = LANG.pick("Difficulty: %s", "الصعوبة: %s") % DIFFICULTY.get_label()


func _on_options_visibility_changed() -> void:
	if _options_panel != null and not _options_panel.visible:
		_apply_language_texts()


func is_paused() -> bool:
	return _paused


func open_pause() -> void:
	if _paused:
		return
	_paused = true
	_apply_language_texts()
	if _overlay != null:
		_overlay.visible = true
	_set_paused_safe(true)
	UI_AUDIO.play_ui(self, "ui_click", -5.0)
	pause_state_changed.emit(true)


func close_pause() -> void:
	if _options_panel != null:
		_options_panel.visible = false
	if _save_slots_panel != null:
		_save_slots_panel.visible = false
	if _controls_box != null:
		_controls_box.visible = false
	if not _paused and (_overlay == null or not _overlay.visible):
		return
	_paused = false
	if _overlay != null:
		_overlay.visible = false
	_set_paused_safe(false)
	UI_AUDIO.play_ui(self, "ui_confirm", -6.0)
	pause_state_changed.emit(false)


func toggle_pause() -> void:
	if _paused:
		close_pause()
	else:
		open_pause()


func _set_paused_safe(val: bool) -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = val


func _open_options() -> void:
	if _options_panel != null and _options_panel.has_method("open_panel"):
		_options_panel.call("open_panel")


func _open_save_slots() -> void:
	if _save_slots_panel != null and _save_slots_panel.has_method("open_panel"):
		_save_slots_panel.call("open_panel")


func _toggle_fullscreen() -> void:
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub != null and hub.has_method("toggle_fullscreen"):
		hub.call("toggle_fullscreen")
	_apply_language_texts()


func _toggle_controls() -> void:
	if _controls_box != null:
		_controls_box.visible = not _controls_box.visible


func _restart_stage() -> void:
	_set_paused_safe(false)
	_paused = false
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.reload_current_scene()


func _go_sector_map() -> void:
	_set_paused_safe(false)
	_paused = false
	FLOW.return_to_sector_map(get_tree())


func _go_main_menu() -> void:
	_set_paused_safe(false)
	_paused = false
	FLOW.go_to_scene(get_tree(), "res://scenes/main_menu/deus_main_menu.tscn")


func _on_back_requested() -> void:
	if not _paused and _building_mgr != null and _building_mgr.has_method("is_placing") and bool(_building_mgr.call("is_placing")):
		if _building_mgr.has_method("cancel_placement"):
			_building_mgr.call("cancel_placement")
		return
	if _save_slots_panel != null and _save_slots_panel.visible:
		_save_slots_panel.call("close_panel")
	elif _options_panel != null and _options_panel.visible:
		_options_panel.visible = false
		_refresh_difficulty_badge()
	else:
		toggle_pause()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			if not _paused and _building_mgr != null and _building_mgr.has_method("is_placing") and bool(_building_mgr.call("is_placing")):
				return
			_on_back_requested()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()
