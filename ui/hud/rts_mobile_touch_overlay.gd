class_name RTSMobileTouchOverlay
extends CanvasLayer

## طبقة التحكم باللمس الموحّدة للهواتف (RTS + قيادة البطل المباشرة).
## - مخفية افتراضيًا على الكمبيوتر (visible = false) لحماية نظافة ساحة المعركة.
## - تظهر تلقائيًا على الهواتف أو عند ضبط وضع اللمس إلى "مفعّل دائمًا" من الإعدادات.
## - تدعم طي/إظهار الأزرار عبر أيقونة زاوية مدمجة مع احترام هوامش Safe Area.

const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")
const LANG := preload("res://scripts/core/rts_language.gd")


class TouchJoystick:
	extends Control

	signal joystick_engaged

	var max_radius: float = 48.0
	var _dragging: bool = false
	var _touch_index: int = -1
	var _knob_offset: Vector2 = Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(148.0, 148.0)

	func _exit_tree() -> void:
		_reset_stick()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
			_reset_stick()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed and _touch_index == -1:
				_touch_index = st.index
				_dragging = true
				joystick_engaged.emit()
				_update_stick(st.position)
				accept_event()
			elif not st.pressed and st.index == _touch_index:
				_reset_stick()
				accept_event()
		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			if _dragging and sd.index == _touch_index:
				_update_stick(sd.position)
				accept_event()
		elif event is InputEventMouseButton:
			if event.device == InputEvent.DEVICE_ID_EMULATION or _touch_index != -1:
				return
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true
					joystick_engaged.emit()
					_update_stick(mb.position)
					accept_event()
				elif _dragging:
					_reset_stick()
					accept_event()
		elif event is InputEventMouseMotion and _dragging:
			if event.device == InputEvent.DEVICE_ID_EMULATION or _touch_index != -1:
				return
			var mm := event as InputEventMouseMotion
			_update_stick(mm.position)
			accept_event()

	func _update_stick(local_pos: Vector2) -> void:
		var center: Vector2 = size * 0.5
		_knob_offset = (local_pos - center).limit_length(max_radius)
		var hub: Node = get_node_or_null("/root/PlayerInputHub")
		if hub != null and hub.has_method("set_virtual_move_vector"):
			hub.call("set_virtual_move_vector", _knob_offset / maxf(max_radius, 1.0))
		queue_redraw()

	func _reset_stick() -> void:
		_dragging = false
		_touch_index = -1
		_knob_offset = Vector2.ZERO
		var hub: Node = get_node_or_null("/root/PlayerInputHub")
		if hub != null and hub.has_method("set_virtual_move_vector"):
			hub.call("set_virtual_move_vector", Vector2.ZERO)
		queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var ring_col: Color = Color("#00FFA3") if _dragging else Color(0.0, 0.84, 1.0, 0.82)
		draw_circle(center, max_radius + 16.0, Color(0.05, 0.08, 0.14, 0.76))
		draw_arc(center, max_radius + 16.0, 0.0, TAU, 40, ring_col, 2.5, true)
		draw_arc(center, max_radius * 0.52, 0.0, TAU, 28, Color(0.0, 0.84, 1.0, 0.34), 1.4, true)
		for dir_vec: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var tip: Vector2 = center + dir_vec * (max_radius + 7.0)
			var perp := Vector2(-dir_vec.y, dir_vec.x) * 5.0
			var base: Vector2 = center + dir_vec * (max_radius + 1.0)
			draw_colored_polygon(PackedVector2Array([tip, base + perp, base - perp]), Color(0.45, 0.94, 1.0, 0.72))
		var knob_pos: Vector2 = center + _knob_offset
		draw_circle(knob_pos, 23.0, Color(0.0, 0.84, 1.0, 0.46 if _dragging else 0.28))
		draw_arc(knob_pos, 23.0, 0.0, TAU, 24, ring_col, 2.6, true)
		draw_circle(knob_pos, 7.5, Color.WHITE)
		var fnt: Font = ThemeDB.fallback_font
		if fnt != null:
			draw_string(
				fnt,
				Vector2(0.0, max_radius * 2.0 + 38.0),
				LANG.pick("HERO", "البطل"),
				HORIZONTAL_ALIGNMENT_CENTER,
				size.x,
				11,
				ring_col
			)


var _camera: Camera2D = null
var _selection_mgr: Node2D = null
var _building_mgr: Node2D = null
var _hero_node: Node2D = null

var _root: Control = null
var _toggle_btn: Button = null
var _hero_toggle_btn: Button = null
var _rts_pad: Control = null
var _hero_pad: Control = null
var _mode_btn: Button = null
var _cancel_build_btn: Button = null
var _stance_btn: Button = null
var _joystick: TouchJoystick = null
var _pad_expanded: bool = true
var _hero_direct_active: bool = false
var _is_placing: bool = false
var _lang_cb: Callable = Callable()


func _ready() -> void:
	name = "RTSMobileTouchOverlay"
	layer = 26
	_build_ui()
	_connect_hub()
	_lang_cb = Callable(self, "_refresh_labels")
	LANG.subscribe(_lang_cb)
	refresh_visibility()


func _exit_tree() -> void:
	_disconnect_all()
	_reset_virtual_inputs()
	if _lang_cb.is_valid():
		LANG.unsubscribe(_lang_cb)


func mount(cfg: Dictionary) -> void:
	_disconnect_bound_sources()
	_camera = cfg.get("camera", null) as Camera2D
	_selection_mgr = cfg.get("selection_manager", null) as Node2D
	_building_mgr = cfg.get("building_manager", null) as Node2D
	_hero_node = cfg.get("hero_node", null) as Node2D

	if _hero_node != null and is_instance_valid(_hero_node):
		_hero_direct_active = bool(_hero_node.get("direct_control_active"))
		if _hero_node.has_signal("direct_control_changed"):
			if not _hero_node.is_connected("direct_control_changed", _on_hero_control_changed):
				_hero_node.connect("direct_control_changed", _on_hero_control_changed)

	if _building_mgr != null and is_instance_valid(_building_mgr):
		if _building_mgr.has_method("is_placing"):
			_is_placing = bool(_building_mgr.call("is_placing"))
		if _building_mgr.has_signal("placement_mode_changed"):
			if not _building_mgr.is_connected("placement_mode_changed", _on_placement_mode_changed):
				_building_mgr.connect("placement_mode_changed", _on_placement_mode_changed)

	if _selection_mgr != null and is_instance_valid(_selection_mgr):
		if _selection_mgr.has_signal("touch_order_mode_changed"):
			if not _selection_mgr.is_connected("touch_order_mode_changed", _on_touch_order_mode_changed):
				_selection_mgr.connect("touch_order_mode_changed", _on_touch_order_mode_changed)

	_refresh_labels()
	refresh_visibility()


func is_overlay_visible() -> bool:
	return _root != null and _root.visible


func is_rts_pad_visible() -> bool:
	return _root != null and _root.visible and _rts_pad != null and _rts_pad.visible


func is_hero_pad_visible() -> bool:
	return _root != null and _root.visible and _hero_pad != null and _hero_pad.visible


func is_joystick_visible() -> bool:
	return _root != null and _root.visible and _joystick != null and _joystick.visible


func set_pad_expanded(expanded: bool) -> void:
	_pad_expanded = expanded
	refresh_visibility()


func refresh_visibility() -> void:
	if _root == null:
		return
	var hub: Node = _get_hub()
	var should_show: bool = (
		bool(hub.call("should_show_mobile_controls"))
		if (hub != null and hub.has_method("should_show_mobile_controls"))
		else PLATFORM.is_touch_ui_enabled()
	)
	_root.visible = should_show
	if not should_show:
		_reset_virtual_inputs()
		if _rts_pad != null:
			_rts_pad.visible = false
		if _hero_pad != null:
			_hero_pad.visible = false
		if _joystick != null:
			_joystick.visible = false
		return

	_apply_safe_margins()
	var has_hero: bool = _hero_node != null and is_instance_valid(_hero_node)
	if _joystick != null:
		_joystick.visible = _pad_expanded and has_hero
	if _hero_toggle_btn != null:
		_hero_toggle_btn.visible = has_hero
		_hero_toggle_btn.modulate = Color("#00FFA3") if _hero_direct_active else Color.WHITE
		_hero_toggle_btn.text = (
			LANG.pick("🦸 Hero ✓", "🦸 البطل ✓")
			if _hero_direct_active
			else LANG.pick("🦸 Hero", "🦸 البطل")
		)
	if _rts_pad != null:
		_rts_pad.visible = _pad_expanded and not _hero_direct_active
	if _hero_pad != null:
		_hero_pad.visible = _pad_expanded and _hero_direct_active
	if _cancel_build_btn != null:
		_cancel_build_btn.visible = _is_placing
	if _toggle_btn != null:
		_toggle_btn.text = LANG.pick(
			"📱 Touch ▾" if _pad_expanded else "📱 Touch ▴",
			"📱 اللمس ▾" if _pad_expanded else "📱 اللمس ▴"
		)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "MobileTouchRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)

	_toggle_btn = _make_touch_btn(
		"TouchOverlayToggleButton",
		"📱 اللمس ▾",
		Color("#162230"),
		Color("#00D4FF"),
		Vector2(88.0, 38.0),
		12
	)
	_toggle_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toggle_btn.offset_left = -98.0
	_toggle_btn.offset_right = -10.0
	_toggle_btn.offset_top = -48.0
	_toggle_btn.offset_bottom = -10.0
	_toggle_btn.pressed.connect(func() -> void: set_pad_expanded(not _pad_expanded))
	_root.add_child(_toggle_btn)

	_hero_toggle_btn = _make_touch_btn(
		"TouchHeroToggleButton",
		"🦸 البطل",
		Color("#102820"),
		Color("#00FFA3"),
		Vector2(92.0, 38.0),
		12
	)
	_hero_toggle_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hero_toggle_btn.offset_left = -196.0
	_hero_toggle_btn.offset_right = -104.0
	_hero_toggle_btn.offset_top = -48.0
	_hero_toggle_btn.offset_bottom = -10.0
	_hero_toggle_btn.pressed.connect(_on_hero_toggle_pressed)
	_root.add_child(_hero_toggle_btn)

	_joystick = TouchJoystick.new()
	_joystick.name = "HeroTouchJoystick"
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = 18.0
	_joystick.offset_right = 166.0
	_joystick.offset_top = -206.0
	_joystick.offset_bottom = -58.0
	_joystick.joystick_engaged.connect(_on_joystick_engaged)
	_root.add_child(_joystick)

	_build_rts_pad()
	_build_hero_pad()


func _build_rts_pad() -> void:
	_rts_pad = PanelContainer.new()
	_rts_pad.name = "RTSTouchPad"
	_rts_pad.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_rts_pad.offset_left = -196.0
	_rts_pad.offset_right = -10.0
	_rts_pad.offset_top = -238.0
	_rts_pad.offset_bottom = -52.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.09, 0.14, 0.78)
	st.border_color = Color("#C8A45D")
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 6.0
	st.content_margin_right = 6.0
	st.content_margin_top = 6.0
	st.content_margin_bottom = 6.0
	_rts_pad.add_theme_stylebox_override("panel", st)
	_root.add_child(_rts_pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_rts_pad.add_child(vb)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	vb.add_child(grid)

	_mode_btn = _make_touch_btn(
		"TouchOrderModeButton",
		"🎯 ذكي",
		Color("#102436"),
		Color("#38BDF8"),
		Vector2(82.0, 40.0),
		12
	)
	_mode_btn.pressed.connect(_on_cycle_touch_order_mode)
	grid.add_child(_mode_btn)

	var all_btn := _make_touch_btn(
		"TouchSelectAllButton",
		"👥 الكل",
		Color("#102820"),
		Color("#00FFA3"),
		Vector2(82.0, 40.0),
		12
	)
	all_btn.pressed.connect(func() -> void:
		if _selection_mgr != null and _selection_mgr.has_method("select_all_player_units"):
			_selection_mgr.call("select_all_player_units")
	)
	grid.add_child(all_btn)

	var atk_btn := _make_touch_btn(
		"TouchAttackMoveButton",
		"⚔ هجوم",
		Color("#2A1612"),
		Color("#F97316"),
		Vector2(82.0, 40.0),
		12
	)
	atk_btn.pressed.connect(func() -> void:
		if _selection_mgr != null and _selection_mgr.has_method("set_attack_move_mode"):
			var cur: bool = bool(_selection_mgr.get("attack_move_mode"))
			_selection_mgr.call("set_attack_move_mode", not cur)
	)
	grid.add_child(atk_btn)

	var stop_btn := _make_touch_btn(
		"TouchStopButton",
		"🛑 ثبات",
		Color("#2A1418"),
		Color("#EF4444"),
		Vector2(82.0, 40.0),
		12
	)
	stop_btn.pressed.connect(func() -> void:
		if _selection_mgr != null and _selection_mgr.has_method("issue_stop"):
			_selection_mgr.call("issue_stop")
	)
	grid.add_child(stop_btn)

	var run_btn := _make_touch_btn(
		"TouchRunButton",
		"🏃 جري",
		Color("#262010"),
		Color("#F59E0B"),
		Vector2(82.0, 40.0),
		12
	)
	run_btn.pressed.connect(func() -> void:
		if _selection_mgr != null and _selection_mgr.has_method("toggle_run_mode"):
			_selection_mgr.call("toggle_run_mode")
	)
	grid.add_child(run_btn)

	var zoom_row := HBoxContainer.new()
	zoom_row.add_theme_constant_override("separation", 4)
	grid.add_child(zoom_row)

	var z_out := _make_touch_btn(
		"TouchZoomOutButton",
		"➖",
		Color("#141E2B"),
		Color("#94A3B8"),
		Vector2(39.0, 40.0),
		13
	)
	z_out.pressed.connect(func() -> void:
		if _camera != null and _camera.has_method("zoom_by_step"):
			_camera.call("zoom_by_step", -1.0)
	)
	zoom_row.add_child(z_out)

	var z_in := _make_touch_btn(
		"TouchZoomInButton",
		"➕",
		Color("#141E2B"),
		Color("#00D4FF"),
		Vector2(39.0, 40.0),
		13
	)
	z_in.pressed.connect(func() -> void:
		if _camera != null and _camera.has_method("zoom_by_step"):
			_camera.call("zoom_by_step", 1.0)
	)
	zoom_row.add_child(z_in)

	_cancel_build_btn = _make_touch_btn(
		"TouchCancelBuildButton",
		"❌ إلغاء البناء",
		Color("#3A1418"),
		Color("#EF4444"),
		Vector2(169.0, 38.0),
		12
	)
	_cancel_build_btn.visible = false
	_cancel_build_btn.pressed.connect(func() -> void:
		if _building_mgr != null and _building_mgr.has_method("cancel_placement"):
			_building_mgr.call("cancel_placement")
	)
	vb.add_child(_cancel_build_btn)


func _build_hero_pad() -> void:
	_hero_pad = Control.new()
	_hero_pad.name = "HeroTouchPad"
	_hero_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hero_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_pad.visible = false
	_root.add_child(_hero_pad)

	var right_box := VBoxContainer.new()
	right_box.name = "HeroActionButtons"
	right_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_box.offset_left = -208.0
	right_box.offset_right = -12.0
	right_box.offset_top = -224.0
	right_box.offset_bottom = -54.0
	right_box.add_theme_constant_override("separation", 6)
	right_box.alignment = BoxContainer.ALIGNMENT_END
	_hero_pad.add_child(right_box)

	var weapon_row := HBoxContainer.new()
	weapon_row.add_theme_constant_override("separation", 6)
	weapon_row.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_child(weapon_row)
	for slot_idx: int in range(1, 4):
		var w_btn := _make_touch_btn(
			"TouchWeaponBtn_%d" % slot_idx,
			"[%d]" % slot_idx,
			Color("#142234"),
			Color("#38BDF8"),
			Vector2(50.0, 44.0),
			13
		)
		var cap_slot: int = slot_idx
		w_btn.pressed.connect(func() -> void:
			var hub: Node = _get_hub()
			if hub != null and hub.has_method("emit_virtual_quick_slot"):
				hub.call("emit_virtual_quick_slot", cap_slot)
		)
		weapon_row.add_child(w_btn)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	act_row.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_child(act_row)

	var sub_vb := VBoxContainer.new()
	sub_vb.add_theme_constant_override("separation", 6)
	act_row.add_child(sub_vb)

	var jump_btn := _make_touch_btn(
		"TouchJumpButton",
		"⬆ قفز",
		Color("#102820"),
		Color("#00FFA3"),
		Vector2(86.0, 44.0),
		12
	)
	jump_btn.pressed.connect(func() -> void:
		var hub: Node = _get_hub()
		if hub != null and hub.has_method("emit_virtual_jump"):
			hub.call("emit_virtual_jump")
	)
	sub_vb.add_child(jump_btn)

	_stance_btn = _make_touch_btn(
		"TouchStanceButton",
		"🧍 وقوف",
		Color("#242014"),
		Color("#F59E0B"),
		Vector2(86.0, 44.0),
		12
	)
	_stance_btn.pressed.connect(_on_cycle_hero_stance)
	sub_vb.add_child(_stance_btn)

	var fire_btn := _make_touch_btn(
		"TouchFireButton",
		"🔥 إطلاق",
		Color("#3A1420"),
		Color("#FF3366"),
		Vector2(78.0, 94.0),
		13
	)
	fire_btn.button_down.connect(func() -> void:
		var hub: Node = _get_hub()
		if hub != null:
			if hub.has_method("set_virtual_fire_held"):
				hub.call("set_virtual_fire_held", true)
			if hub.has_method("emit_virtual_primary_action"):
				hub.call("emit_virtual_primary_action")
	)
	fire_btn.button_up.connect(func() -> void:
		var hub: Node = _get_hub()
		if hub != null and hub.has_method("set_virtual_fire_held"):
			hub.call("set_virtual_fire_held", false)
	)
	act_row.add_child(fire_btn)


func _make_touch_btn(
	node_name: String,
	label_txt: String,
	bg_col: Color,
	border_col: Color,
	min_sz: Vector2,
	font_sz: int
) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = label_txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color.WHITE)
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", st)
	var st_press := st.duplicate() as StyleBoxFlat
	st_press.bg_color = bg_col.lerp(border_col, 0.35)
	b.add_theme_stylebox_override("pressed", st_press)
	b.add_theme_stylebox_override("hover", st_press)
	return b


func _apply_safe_margins() -> void:
	var m: Dictionary = PLATFORM.get_safe_area_margins(_root.get_viewport())
	var m_left: float = float(m.get("left", 0.0))
	var m_right: float = float(m.get("right", 0.0))
	var m_bottom: float = float(m.get("bottom", 0.0))
	if _toggle_btn != null:
		_toggle_btn.offset_right = -10.0 - m_right
		_toggle_btn.offset_left = _toggle_btn.offset_right - 88.0
		_toggle_btn.offset_bottom = -10.0 - m_bottom
		_toggle_btn.offset_top = _toggle_btn.offset_bottom - 38.0
	if _hero_toggle_btn != null:
		_hero_toggle_btn.offset_right = -104.0 - m_right
		_hero_toggle_btn.offset_left = _hero_toggle_btn.offset_right - 92.0
		_hero_toggle_btn.offset_bottom = -10.0 - m_bottom
		_hero_toggle_btn.offset_top = _hero_toggle_btn.offset_bottom - 38.0
	if _rts_pad != null:
		_rts_pad.offset_right = -10.0 - m_right
		_rts_pad.offset_left = _rts_pad.offset_right - 186.0
		_rts_pad.offset_bottom = -54.0 - m_bottom
		_rts_pad.offset_top = _rts_pad.offset_bottom - 186.0
	if _joystick != null:
		_joystick.offset_left = 18.0 + m_left
		_joystick.offset_right = _joystick.offset_left + 148.0
		_joystick.offset_bottom = -58.0 - m_bottom
		_joystick.offset_top = _joystick.offset_bottom - 148.0


func _on_hero_toggle_pressed() -> void:
	if _hero_node == null or not is_instance_valid(_hero_node):
		return
	if _hero_node.has_method("set_direct_control"):
		_hero_node.call("set_direct_control", not _hero_direct_active)


func _on_joystick_engaged() -> void:
	if _hero_node == null or not is_instance_valid(_hero_node):
		return
	if not _hero_direct_active and _hero_node.has_method("set_direct_control"):
		_hero_node.call("set_direct_control", true)


func _on_cycle_touch_order_mode() -> void:
	if _selection_mgr == null or not _selection_mgr.has_method("set_touch_order_mode"):
		return
	var cur: String = str(_selection_mgr.get("touch_order_mode"))
	var nxt: String = "select" if cur == "smart" else ("move" if cur == "select" else "smart")
	_selection_mgr.call("set_touch_order_mode", nxt)
	_refresh_labels()


func _on_cycle_hero_stance() -> void:
	var hub: Node = _get_hub()
	if hub == null or not hub.has_method("get_virtual_stance"):
		return
	var nxt: int = (int(hub.call("get_virtual_stance")) + 1) % 3
	hub.call("set_virtual_stance", nxt)
	_refresh_labels()


func _refresh_labels() -> void:
	if _mode_btn != null:
		var mode: String = str(_selection_mgr.get("touch_order_mode")) if _selection_mgr != null else "smart"
		match mode:
			"select":
				_mode_btn.text = LANG.pick("⬚ Select", "⬚ تحديد")
			"move":
				_mode_btn.text = LANG.pick("➔ Move", "➔ تحريك")
			_:
				_mode_btn.text = LANG.pick("🎯 Smart", "🎯 ذكي")
	if _stance_btn != null:
		var hub: Node = _get_hub()
		var st_i: int = int(hub.call("get_virtual_stance")) if (hub != null and hub.has_method("get_virtual_stance")) else 0
		match st_i:
			1:
				_stance_btn.text = LANG.pick("🧎 Crouch", "🧎 انخفاض")
			2:
				_stance_btn.text = LANG.pick("🐛 Crawl", "🐛 زحف")
			_:
				_stance_btn.text = LANG.pick("🧍 Stand", "🧍 وقوف")
	if _cancel_build_btn != null:
		_cancel_build_btn.text = LANG.pick("❌ Cancel Build", "❌ إلغاء البناء")
	if _toggle_btn != null:
		_toggle_btn.text = LANG.pick(
			"📱 Touch ▾" if _pad_expanded else "📱 Touch ▴",
			"📱 اللمس ▾" if _pad_expanded else "📱 اللمس ▴"
		)


func _on_hero_control_changed(active: bool) -> void:
	_hero_direct_active = active
	if not active:
		_reset_virtual_inputs()
	refresh_visibility()


func _on_placement_mode_changed(active: bool, _name_ar: String) -> void:
	_is_placing = active
	refresh_visibility()


func _on_touch_order_mode_changed(_mode: String) -> void:
	_refresh_labels()


func _on_hub_mode_changed(_mode: String) -> void:
	refresh_visibility()


func _connect_hub() -> void:
	var hub: Node = _get_hub()
	if hub == null:
		return
	if hub.has_signal("input_mode_changed") and not hub.is_connected("input_mode_changed", _on_hub_mode_changed):
		hub.connect("input_mode_changed", _on_hub_mode_changed)
	if hub.has_signal("touch_controls_mode_changed") and not hub.is_connected("touch_controls_mode_changed", _on_hub_mode_changed):
		hub.connect("touch_controls_mode_changed", _on_hub_mode_changed)


func _disconnect_bound_sources() -> void:
	if _hero_node != null and is_instance_valid(_hero_node):
		if _hero_node.has_signal("direct_control_changed") and _hero_node.is_connected("direct_control_changed", _on_hero_control_changed):
			_hero_node.disconnect("direct_control_changed", _on_hero_control_changed)
	if _building_mgr != null and is_instance_valid(_building_mgr):
		if _building_mgr.has_signal("placement_mode_changed") and _building_mgr.is_connected("placement_mode_changed", _on_placement_mode_changed):
			_building_mgr.disconnect("placement_mode_changed", _on_placement_mode_changed)
	if _selection_mgr != null and is_instance_valid(_selection_mgr):
		if _selection_mgr.has_signal("touch_order_mode_changed") and _selection_mgr.is_connected("touch_order_mode_changed", _on_touch_order_mode_changed):
			_selection_mgr.disconnect("touch_order_mode_changed", _on_touch_order_mode_changed)


func _disconnect_all() -> void:
	_disconnect_bound_sources()
	var hub: Node = _get_hub()
	if hub != null:
		if hub.has_signal("input_mode_changed") and hub.is_connected("input_mode_changed", _on_hub_mode_changed):
			hub.disconnect("input_mode_changed", _on_hub_mode_changed)
		if hub.has_signal("touch_controls_mode_changed") and hub.is_connected("touch_controls_mode_changed", _on_hub_mode_changed):
			hub.disconnect("touch_controls_mode_changed", _on_hub_mode_changed)


func _reset_virtual_inputs() -> void:
	var hub: Node = _get_hub()
	if hub == null:
		return
	if hub.has_method("set_virtual_move_vector"):
		hub.call("set_virtual_move_vector", Vector2.ZERO)
	if hub.has_method("set_virtual_fire_held"):
		hub.call("set_virtual_fire_held", false)


func _get_hub() -> Node:
	return get_node_or_null("/root/PlayerInputHub")
