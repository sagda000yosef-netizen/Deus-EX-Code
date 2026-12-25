class_name RTSSquadCommandBar
extends PanelContainer

## شريط أوامر الفرقة المحددة (Squad Command Bar) أسفل وسط الشاشة:
## - يعرض الوحدات المحددة ومستوى تزامنها المباشر (حتى 5 بطاقات مدمجة).
## - أزرار سريعة لـ: هجوم-تحرك [A]، ثبات [X]، مشي/جري [R]، ومجموعات التحكم [1..5].

const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")
const LANG := preload("res://scripts/core/rts_language.gd")
const CLASSIC_FRAME := preload("res://ui/hud/rts_classic_hud_frame.gd")
const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")

var _selection_mgr: Node2D = null
var _selected_units: Array[Node2D] = []

var _toggle_btn: Button = null
var _details_box: HBoxContainer = null
var _count_lbl: Label = null
var _unit_pills_box: HBoxContainer = null
var _atk_move_btn: Button = null
var _stop_btn: Button = null
var _run_btn: Button = null
var _group_btns: Array[Button] = []
var _bottom_offset: float = -8.0
var _refresh_timer: float = 0.0
var _lang_cb: Callable = Callable()


func _ready() -> void:
	name = "RTSSquadCommandBar"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_lang_cb = Callable(self, "_apply_language_texts")
	LANG.subscribe(_lang_cb)


func _exit_tree() -> void:
	if _lang_cb.is_valid():
		LANG.unsubscribe(_lang_cb)


func _build_ui() -> void:
	add_theme_stylebox_override("panel", CLASSIC_FRAME.make_classic_panel_style(Color("#C8A45D"), 0.92, false))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	add_child(hbox)

	var is_touch: bool = PLATFORM.is_mobile() or PLATFORM.is_touch_ui_enabled()
	_toggle_btn = Button.new()
	_toggle_btn.name = "SquadToggleButton"
	_toggle_btn.text = LANG.pick("🎖 Squad (0) ▴", "🎖 الفرقة (0) ▴")
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.custom_minimum_size = Vector2(126.0 if is_touch else 116.0, 34.0 if is_touch else 24.0)
	_toggle_btn.add_theme_font_size_override("font_size", 12 if is_touch else 11)
	_toggle_btn.pressed.connect(_on_toggle_pressed)
	hbox.add_child(_toggle_btn)

	_details_box = HBoxContainer.new()
	_details_box.name = "SquadDetailsBox"
	_details_box.visible = false
	_details_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_box.add_theme_constant_override("separation", 6)
	hbox.add_child(_details_box)

	_count_lbl = Label.new()
	_count_lbl.name = "SquadCountLabel"
	_count_lbl.text = LANG.pick("Squad (0)", "الفرقة (0)")
	_count_lbl.custom_minimum_size = Vector2(68.0, 0.0)
	_count_lbl.add_theme_font_size_override("font_size", 11)
	_count_lbl.add_theme_color_override("font_color", Color("#00D4FF"))
	_details_box.add_child(_count_lbl)

	_unit_pills_box = HBoxContainer.new()
	_unit_pills_box.name = "SquadUnitPills"
	_unit_pills_box.add_theme_constant_override("separation", 4)
	_unit_pills_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_box.add_child(_unit_pills_box)

	_atk_move_btn = Button.new()
	_atk_move_btn.name = "AttackMoveButton"
	_atk_move_btn.text = "⚔ [A]"
	_atk_move_btn.tooltip_text = LANG.pick("Attack-Move Order (Auto-engage on path)", "أمر التقدم والاشتباك التلقائي (Attack-Move)")
	_atk_move_btn.focus_mode = Control.FOCUS_NONE
	_atk_move_btn.add_theme_font_size_override("font_size", 11)
	_atk_move_btn.pressed.connect(func() -> void:
		if _selection_mgr != null and _selection_mgr.has_method("set_attack_move_mode"):
			var cur: bool = bool(_selection_mgr.get("attack_move_mode"))
			_selection_mgr.call("set_attack_move_mode", not cur)
			UI_AUDIO.play_ui(self, "ui_click", -4.0)
	)
	_details_box.add_child(_atk_move_btn)

	_stop_btn = Button.new()
	_stop_btn.name = "HoldPositionButton"
	_stop_btn.text = "🛑 [X]"
	_stop_btn.tooltip_text = LANG.pick("Hold Position", "تثبيت الموقع (Hold Position)")
	_stop_btn.focus_mode = Control.FOCUS_NONE
	_stop_btn.add_theme_font_size_override("font_size", 11)
	_stop_btn.pressed.connect(func() -> void:
		if _selection_mgr != null and _selection_mgr.has_method("issue_stop"):
			_selection_mgr.call("issue_stop")
	)
	_details_box.add_child(_stop_btn)

	_run_btn = Button.new()
	_run_btn.name = "SprintToggleButton"
	_run_btn.text = "🏃 [R]"
	_run_btn.tooltip_text = LANG.pick("Toggle Walk / Sprint", "تبديل المشي / الجري للفرقة")
	_run_btn.focus_mode = Control.FOCUS_NONE
	_run_btn.add_theme_font_size_override("font_size", 11)
	_run_btn.pressed.connect(func() -> void:
		if _selection_mgr != null and _selection_mgr.has_method("toggle_run_mode"):
			_selection_mgr.call("toggle_run_mode")
			UI_AUDIO.play_ui(self, "ui_click", -5.0)
	)
	_details_box.add_child(_run_btn)

	_group_btns.clear()
	var g_sz := Vector2(34.0, 34.0) if is_touch else Vector2(22.0, 24.0)
	var g_fs: int = 12 if is_touch else 10
	for gid: int in range(1, 6):
		var gb := Button.new()
		gb.name = "GroupBtn_%d" % gid
		gb.text = "%d" % gid
		gb.custom_minimum_size = g_sz
		gb.focus_mode = Control.FOCUS_NONE
		gb.add_theme_font_size_override("font_size", g_fs)
		var cap_id: int = gid
		gb.pressed.connect(func() -> void:
			if _selection_mgr != null and _selection_mgr.has_method("select_control_group"):
				_selection_mgr.call("select_control_group", cap_id)
		)
		_details_box.add_child(gb)
		_group_btns.append(gb)

	CLASSIC_FRAME.style_hud_buttons(self, Color("#C8A45D"))


func bind_selection_manager(sel_mgr: Node2D, bottom_offset: float = -8.0) -> void:
	_selection_mgr = sel_mgr
	_bottom_offset = bottom_offset
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_apply_collapsed_geometry()

	if sel_mgr != null:
		if sel_mgr.has_signal("selection_updated") and not sel_mgr.is_connected("selection_updated", _on_selection_updated):
			sel_mgr.connect("selection_updated", _on_selection_updated)
		if sel_mgr.has_signal("control_groups_updated") and not sel_mgr.is_connected("control_groups_updated", _on_groups_updated):
			sel_mgr.connect("control_groups_updated", _on_groups_updated)
		if sel_mgr.has_signal("attack_move_mode_changed") and not sel_mgr.is_connected("attack_move_mode_changed", _on_attack_move_mode_changed):
			sel_mgr.connect("attack_move_mode_changed", _on_attack_move_mode_changed)
		var cur_sel: Variant = sel_mgr.get("selected_units")
		if cur_sel is Array:
			_on_selection_updated(cur_sel as Array)
		if sel_mgr.has_method("get_control_groups_summary"):
			_on_groups_updated(sel_mgr.call("get_control_groups_summary") as Dictionary)


func _on_selection_updated(units: Array) -> void:
	_selected_units.clear()
	for item: Variant in units:
		if typeof(item) == TYPE_OBJECT and is_instance_valid(item) and item is Node2D:
			_selected_units.append(item as Node2D)
	_rebuild_pills()


func _on_groups_updated(summary: Dictionary) -> void:
	for i: int in range(_group_btns.size()):
		var gid: int = i + 1
		var cnt: int = int(summary.get(gid, 0))
		var b: Button = _group_btns[i]
		b.text = "%d(%d)" % [gid, cnt] if cnt > 0 else "%d" % gid
		b.modulate = Color("#00FFA3") if cnt > 0 else Color(0.65, 0.72, 0.82, 0.55)


func _on_toggle_pressed() -> void:
	if _details_box != null:
		_details_box.visible = not _details_box.visible
		_apply_collapsed_geometry()
		_update_toggle_text()


func _apply_collapsed_geometry() -> void:
	var is_open: bool = _details_box != null and _details_box.visible
	var is_touch: bool = PLATFORM.is_mobile() or PLATFORM.is_touch_ui_enabled()
	if is_open:
		var half_w: float = 395.0 if is_touch else 335.0
		var h: float = 48.0 if is_touch else 42.0
		offset_left = -half_w
		offset_right = half_w
		offset_top = _bottom_offset - h
		offset_bottom = _bottom_offset
	else:
		var half_cw: float = 82.0 if is_touch else 74.0
		var ch: float = 40.0 if is_touch else 34.0
		offset_left = -half_cw
		offset_right = half_cw
		offset_top = _bottom_offset - ch
		offset_bottom = _bottom_offset


func _update_toggle_text() -> void:
	if _toggle_btn == null:
		return
	var is_open: bool = _details_box != null and _details_box.visible
	_toggle_btn.text = LANG.pick(
		"🎖 Squad (%d) ▾" if is_open else "🎖 Squad (%d) ▴",
		"🎖 الفرقة (%d) ▾" if is_open else "🎖 الفرقة (%d) ▴"
	) % _selected_units.size()


func _apply_language_texts() -> void:
	LANG.apply_direction(self)
	_update_toggle_text()
	if _atk_move_btn != null:
		_atk_move_btn.tooltip_text = LANG.pick("Attack-Move Order (Auto-engage on path)", "أمر التقدم والاشتباك التلقائي (Attack-Move)")
		var active: bool = _selection_mgr != null and bool(_selection_mgr.get("attack_move_mode"))
		_atk_move_btn.text = LANG.pick("⚔ Pick Target!", "⚔ اختر هدف!") if active else "⚔ [A]"
	if _stop_btn != null:
		_stop_btn.tooltip_text = LANG.pick("Hold Position", "تثبيت الموقع (Hold Position)")
	if _run_btn != null:
		_run_btn.tooltip_text = LANG.pick("Toggle Walk / Sprint", "تبديل المشي / الجري للفرقة")
	_rebuild_pills()


func _on_attack_move_mode_changed(active: bool) -> void:
	if _atk_move_btn != null:
		_atk_move_btn.modulate = Color("#F97316") if active else Color.WHITE
		_atk_move_btn.text = LANG.pick("⚔ Pick Target!", "⚔ اختر هدف!") if active else "⚔ [A]"


func _rebuild_pills() -> void:
	var valid_units: Array[Node2D] = []
	for item: Variant in _selected_units:
		if typeof(item) == TYPE_OBJECT and is_instance_valid(item) and item is Node2D:
			valid_units.append(item as Node2D)
	_selected_units = valid_units
	_update_toggle_text()
	if _count_lbl != null:
		_count_lbl.text = LANG.pick("Squad (%d)", "الفرقة (%d)") % _selected_units.size()
	if _unit_pills_box == null:
		return
	for ch: Node in _unit_pills_box.get_children():
		_unit_pills_box.remove_child(ch)
		ch.queue_free()

	var shown: int = mini(5, _selected_units.size())
	for i: int in range(shown):
		var u: Node2D = _selected_units[i]
		var pill := VBoxContainer.new()
		pill.custom_minimum_size = Vector2(36.0, 26.0)
		pill.add_theme_constant_override("separation", 2)

		var nm := Label.new()
		var u_class: String = str(u.call("get_unit_class")) if u.has_method("get_unit_class") else "bot"
		if u_class == "medium_tank":
			nm.text = LANG.pick("Tank", "مدرعة")
		elif u_class == "recon":
			nm.text = LANG.pick("Recon", "استطلاع")
		else:
			nm.text = LANG.pick("Bot", "مقاتل")
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 9)
		pill.add_child(nm)

		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(36.0, 6.0)
		var max_v: Variant = u.get("max_sync")
		var cur_v: Variant = u.get("sync_level")
		bar.max_value = float(max_v) if max_v != null else 100.0
		bar.value = float(cur_v) if cur_v != null else 100.0
		pill.add_child(bar)
		pill.set_meta("unit_ref", u)
		pill.set_meta("sync_bar", bar)
		_unit_pills_box.add_child(pill)

	if _selected_units.size() > 5:
		var more := Label.new()
		more.text = "+%d" % (_selected_units.size() - 5)
		more.add_theme_font_size_override("font_size", 10)
		more.add_theme_color_override("font_color", Color("#94A3B8"))
		_unit_pills_box.add_child(more)


func _process(delta: float) -> void:
	_refresh_timer -= delta
	if _refresh_timer > 0.0:
		return
	_refresh_timer = 0.25
	if _unit_pills_box == null:
		return
	var has_freed: bool = false
	for ch: Node in _unit_pills_box.get_children():
		if not ch.has_meta("unit_ref") or not ch.has_meta("sync_bar"):
			continue
		var u_v: Variant = ch.get_meta("unit_ref")
		var bar_v: Variant = ch.get_meta("sync_bar")
		if typeof(u_v) != TYPE_OBJECT or not is_instance_valid(u_v) or not (u_v is Node2D):
			has_freed = true
			continue
		if typeof(bar_v) == TYPE_OBJECT and is_instance_valid(bar_v) and bar_v is ProgressBar:
			var cur_v: Variant = (u_v as Node2D).get("sync_level")
			if cur_v != null:
				(bar_v as ProgressBar).value = float(cur_v)
	if has_freed:
		_rebuild_pills()
