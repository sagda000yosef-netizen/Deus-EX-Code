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

var _building_mgr: Node = null
var _stage_title_ar: String = ""
var _paused: bool = false

var _pause_btn: Button = null
var _overlay: Control = null
var _title_lbl: Label = null
var _diff_lbl: Label = null
var _controls_box: PanelContainer = null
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

	var hdr := Label.new()
	hdr.text = "⏸ إيقاف تكتيكي مؤقت"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color("#00D4FF"))
	vb.add_child(hdr)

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

	vb.add_child(_make_btn("ResumeButton", "▶ استئناف المعركة", Color("#00FFA3"), close_pause))
	vb.add_child(_make_btn("RestartStageButton", "🔄 إعادة المرحلة", Color("#38BDF8"), _restart_stage))
	vb.add_child(_make_btn("PauseOptionsButton", "⚙️ الإعدادات والصعوبة", Color("#FDE047"), _open_options))
	vb.add_child(_make_btn("PauseControlsButton", "🎮 دليل التحكم", Color("#CBD5E1"), _toggle_controls))
	vb.add_child(_make_btn("PauseSectorMapButton", "🗺️ خريطة القطاعات", Color("#38BDF8"), _go_sector_map))
	vb.add_child(_make_btn("PauseMainMenuButton", "🏠 القائمة الرئيسية", Color("#F8FAFC"), _go_main_menu))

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
	var c_lbl := Label.new()
	c_lbl.text = "• يسار / سحب: تحديد | يمين: حركة/هجوم (مزدوج: جري)\n• [A] + يسار: هجوم-تحرك | [X]: ثبات | [R]: مشي/جري | [1-5]: المجموعات\n• [F]: البروتوكول التكتيكي | [M]: إظهار/إخفاء الرادار | [Tab]: الأهداف\n• [E]: قيادة البطل (WASD + Space قفز + 1/2/3 سلاح + كليك إطلاق)"
	c_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c_lbl.add_theme_font_size_override("font_size", 11)
	c_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	_controls_box.add_child(c_lbl)
	vb.add_child(_controls_box)

	_options_panel = OPTIONS_SCRIPT.new() as PanelContainer
	_options_panel.name = "PauseOptionsPanel"
	add_child(_options_panel)
	_options_panel.visibility_changed.connect(_on_options_visibility_changed)
	_refresh_difficulty_badge()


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


func _refresh_difficulty_badge() -> void:
	if _diff_lbl != null:
		_diff_lbl.text = "الصعوبة: %s" % DIFFICULTY.get_label_ar()


func _on_options_visibility_changed() -> void:
	if _options_panel != null and not _options_panel.visible:
		_refresh_difficulty_badge()


func is_paused() -> bool:
	return _paused


func open_pause() -> void:
	if _paused:
		return
	_paused = true
	_refresh_difficulty_badge()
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
