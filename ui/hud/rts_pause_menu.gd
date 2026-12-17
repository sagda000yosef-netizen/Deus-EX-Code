class_name RTSPauseMenu
extends CanvasLayer

## قائمة الإيقاف المؤقت الموحدة للمعارك (ESC Pause Menu).
## - توقف الشجرة بأمان وتوفر: استئناف / إعادة المرحلة / الإعدادات والصعوبة / دليل التحكم / خريطة القطاعات / القائمة الرئيسية.
## - تفك الإيقاف المؤقت دائماً عند الإغلاق أو الانتقال أو الخروج من الشجرة.

signal pause_state_changed(is_paused: bool)

const OPTIONS_SCRIPT := preload("res://ui/hud/deus_options_panel.gd")
const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")
const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const LANG := preload("res://scripts/core/rts_language.gd")

var _building_mgr: Node = null
var _stage_title_ar: String = ""
var _paused: bool = false

var _pause_btn: Button = null
var _overlay: Control = null
var _hdr_lbl: Label = null
var _title_lbl: Label = null
var _diff_lbl: Label = null
var _resume_btn: Button = null
var _restart_btn: Button = null
var _options_btn: Button = null
var _fullscreen_btn: Button = null
var _controls_btn: Button = null
var _map_btn: Button = null
var _menu_btn: Button = null
var _controls_box: PanelContainer = null
var _controls_lbl: Label = null
var _options_panel: PanelContainer = null


func _ready() -> void:
	name = "RTSPauseMenu"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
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
	_overlay.color = Color(0.01, 0.03, 0.08, 0.72)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.07, 0.14, 0.96)
	style.border_color = Color("#00D4FF")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(390.0, 0.0)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	panel.add_child(vb)

	_hdr_lbl = Label.new()
	_hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hdr_lbl.add_theme_font_size_override("font_size", 18)
	_hdr_lbl.add_theme_color_override("font_color", Color("#00D4FF"))
	vb.add_child(_hdr_lbl)

	_title_lbl = Label.new()
	_title_lbl.text = _stage_title_ar
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 12)
	_title_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	_title_lbl.visible = not _stage_title_ar.is_empty()
	vb.add_child(_title_lbl)

	_diff_lbl = Label.new()
	_diff_lbl.name = "PauseDifficultyLabel"
	_diff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_lbl.add_theme_font_size_override("font_size", 12)
	_diff_lbl.add_theme_color_override("font_color", Color("#00FFA3"))
	vb.add_child(_diff_lbl)

	_resume_btn = _make_btn("ResumeButton", "", Color("#00FFA3"), close_pause)
	_restart_btn = _make_btn("RestartStageButton", "", Color("#38BDF8"), _restart_stage)
	_options_btn = _make_btn("PauseOptionsButton", "", Color("#FDE047"), _open_options)
	_fullscreen_btn = _make_btn(
		"PauseFullscreenButton", "", Color("#38BDF8"), _toggle_fullscreen
	)
	_controls_btn = _make_btn("PauseControlsButton", "", Color("#CBD5E1"), _toggle_controls)
	_map_btn = _make_btn("PauseSectorMapButton", "", Color("#38BDF8"), _go_sector_map)
	_menu_btn = _make_btn("PauseMainMenuButton", "", Color("#F8FAFC"), _go_main_menu)
	var menu_btns: Array[Button] = [
		_resume_btn, _restart_btn, _options_btn, _fullscreen_btn, _controls_btn, _map_btn, _menu_btn
	]
	for b: Button in menu_btns:
		vb.add_child(b)

	_controls_box = PanelContainer.new()
	_controls_box.name = "PauseControlsBox"
	_controls_box.visible = false
	var c_st := StyleBoxFlat.new()
	c_st.bg_color = Color(0.05, 0.11, 0.20, 0.90)
	c_st.border_color = Color("#334155")
	c_st.set_border_width_all(1)
	c_st.set_corner_radius_all(8)
	c_st.content_margin_left = 10.0
	c_st.content_margin_right = 10.0
	c_st.content_margin_top = 8.0
	c_st.content_margin_bottom = 8.0
	_controls_box.add_theme_stylebox_override("panel", c_st)
	_controls_lbl = Label.new()
	_controls_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_controls_lbl.add_theme_font_size_override("font_size", 11)
	_controls_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	_controls_box.add_child(_controls_lbl)
	vb.add_child(_controls_box)

	_options_panel = OPTIONS_SCRIPT.new() as PanelContainer
	_options_panel.name = "PauseOptionsPanel"
	add_child(_options_panel)
	_options_panel.visibility_changed.connect(_on_options_visibility_changed)
	_apply_language_texts()


func _make_btn(node_name: String, txt: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, 34.0)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", col)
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
			+ "• [A] + LMB: Attack-Move | [X]: Hold | [R]: Walk/Sprint | [1-5]: Squads\n"
			+ "• [F]: Faction Protocol | [M]: Toggle Radar | [Tab]: Objectives\n"
			+ "• [E]: Hero Direct Control (WASD + Space Jump + 1/2/3 Weapon + LMB Fire)"
		)
		var controls_ar: String = (
			"• يسار / سحب: تحديد | يمين: حركة/هجوم (مزدوج: جري)\n"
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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			if not _paused and _building_mgr != null and _building_mgr.has_method("is_placing") and bool(_building_mgr.call("is_placing")):
				return
			if _options_panel != null and _options_panel.visible:
				_options_panel.visible = false
				_refresh_difficulty_badge()
			else:
				toggle_pause()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()
