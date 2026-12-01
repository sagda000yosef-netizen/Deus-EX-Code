class_name ControlsGuideOverlay
extends CanvasLayer

## شاشة الدليل التفاعلي للأسلحة والأدوات + شريط التلميح السريع + أزرار الهاتف (Virtual Joystick).
## تقرأ البيانات من res://data/controls_guide.json وترتبط بمركز الإدخال PlayerInputHub.

const GUIDE_JSON_PATH: String = "res://data/controls_guide.json"


class VirtualJoystickPad:
	extends Control

	## عصا تحكم لمسية افتراضية تدعم اللمس على الهاتف وكذلك السحب بالماوس أثناء المعاينة.
	var max_radius: float = 50.0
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
			var st: InputEventScreenTouch = event as InputEventScreenTouch
			if st.pressed and _touch_index == -1:
				_touch_index = st.index
				_dragging = true
				_update_stick(st.position)
				accept_event()
			elif not st.pressed and st.index == _touch_index:
				_reset_stick()
				accept_event()
		elif event is InputEventScreenDrag:
			var sd: InputEventScreenDrag = event as InputEventScreenDrag
			if _dragging and sd.index == _touch_index:
				_update_stick(sd.position)
				accept_event()
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true
					_update_stick(mb.position)
					accept_event()
				elif _dragging:
					_reset_stick()
					accept_event()
		elif event is InputEventMouseMotion and _dragging:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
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
		draw_circle(center, max_radius + 14.0, Color(0.04, 0.08, 0.16, 0.70))
		draw_arc(center, max_radius + 14.0, 0.0, TAU, 44, Color(0.0, 0.94, 1.0, 0.65), 2.2, true)
		draw_arc(center, max_radius * 0.52, 0.0, TAU, 32, Color(0.0, 0.94, 1.0, 0.28), 1.4, true)
		# مؤشرات الاتجاهات الأربعة على الحافة
		for dir_vec: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_circle(center + dir_vec * (max_radius + 4.0), 3.0, Color(0.45, 0.92, 1.0, 0.55))
		var knob_pos: Vector2 = center + _knob_offset
		draw_circle(knob_pos, 22.0, Color(0.0, 0.94, 1.0, 0.35 if _dragging else 0.22))
		draw_arc(knob_pos, 22.0, 0.0, TAU, 28, Color("#00F0FF"), 2.4, true)
		draw_circle(knob_pos, 8.0, Color("#FFFFFF"))


var _guide_data: Dictionary = {}
var _current_stage_num: int = 1
var _selected_mode: String = "keyboard"
var _selected_stage_key: String = "levels_2d"
var _is_guide_open: bool = false

var _hint_strip: PanelContainer
var _mode_cycle_btn: Button
var _hint_label: Label
var _manual_toggle_btn: Button
var _open_guide_btn: Button

var _mobile_layer_ctrl: Control
var _joystick: VirtualJoystickPad
var _touch_plant_btn: Button

var _modal_backdrop: Control
var _modal_items_box: VBoxContainer
var _modal_manual_btn: Button
var _mode_tab_btns: Dictionary = {}
var _stage_tab_btns: Dictionary = {}


func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_guide_json()
	var hub: Node = _get_hub()
	if hub != null:
		_selected_mode = str(hub.get("active_input_mode"))
	_build_ui()
	_connect_hub_signals()
	_refresh_all()


func _exit_tree() -> void:
	var hub: Node = _get_hub()
	if hub != null:
		if hub.is_connected("input_mode_changed", _on_hub_mode_changed):
			hub.disconnect("input_mode_changed", _on_hub_mode_changed)
		if hub.is_connected("manual_control_changed", _on_hub_manual_changed):
			hub.disconnect("manual_control_changed", _on_hub_manual_changed)
		if hub.is_connected("control_guide_toggled", toggle_guide):
			hub.disconnect("control_guide_toggled", toggle_guide)
		if hub.has_method("set_virtual_move_vector"):
			hub.call("set_virtual_move_vector", Vector2.ZERO)
		if hub.has_method("set_virtual_interact_held"):
			hub.call("set_virtual_interact_held", false)


func _unhandled_input(event: InputEvent) -> void:
	if _is_guide_open and event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			close_guide()
			get_viewport().set_input_as_handled()


func set_current_stage(stage_num: int) -> void:
	_current_stage_num = clampi(stage_num, 1, 3)
	_selected_stage_key = _stage_num_to_key(_current_stage_num)
	_refresh_all()


func set_hint_strip_collapsed(collapsed: bool) -> void:
	if _hint_strip != null:
		_hint_strip.visible = not collapsed


func _stage_num_to_key(stage_num: int) -> String:
	match stage_num:
		3:
			return "stage3"
		_:
			return "levels_2d"


func open_guide() -> void:
	_is_guide_open = true
	_selected_stage_key = _stage_num_to_key(_current_stage_num)
	var hub: Node = _get_hub()
	if hub != null:
		_selected_mode = str(hub.get("active_input_mode"))
	if _modal_backdrop != null:
		_modal_backdrop.visible = true
	_refresh_all()


func close_guide() -> void:
	_is_guide_open = false
	if _modal_backdrop != null:
		_modal_backdrop.visible = false
	_refresh_mobile_visibility()


func toggle_guide() -> void:
	if _is_guide_open:
		close_guide()
	else:
		open_guide()


func _load_guide_json() -> void:
	if FileAccess.file_exists(GUIDE_JSON_PATH):
		var raw: String = FileAccess.get_file_as_string(GUIDE_JSON_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			_guide_data = parsed as Dictionary


func _connect_hub_signals() -> void:
	var hub: Node = _get_hub()
	if hub == null:
		return
	if not hub.is_connected("input_mode_changed", _on_hub_mode_changed):
		hub.connect("input_mode_changed", _on_hub_mode_changed)
	if not hub.is_connected("manual_control_changed", _on_hub_manual_changed):
		hub.connect("manual_control_changed", _on_hub_manual_changed)
	if not hub.is_connected("control_guide_toggled", toggle_guide):
		hub.connect("control_guide_toggled", toggle_guide)


func _build_ui() -> void:
	var root_ctrl := Control.new()
	root_ctrl.name = "ControlsGuideRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	_build_hint_strip(root_ctrl)
	_build_mobile_controls(root_ctrl)
	_build_guide_modal(root_ctrl)


func _build_hint_strip(parent_ctrl: Control) -> void:
	_hint_strip = PanelContainer.new()
	_hint_strip.name = "LiveControlsHintStrip"
	_hint_strip.visible = false
	_hint_strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_strip.offset_left = 14.0
	_hint_strip.offset_top = -102.0
	_hint_strip.offset_right = -14.0
	_hint_strip.offset_bottom = -78.0
	_hint_strip.mouse_filter = Control.MOUSE_FILTER_PASS
	_hint_strip.add_theme_stylebox_override("panel", _make_box_style(Color(0.04, 0.07, 0.14, 0.86), Color(0.0, 0.94, 1.0, 0.55), 8, 1))
	parent_ctrl.add_child(_hint_strip)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_hint_strip.add_child(hbox)

	_mode_cycle_btn = _make_pill_button("⌨️ كيبورد", Color("#112238"), Color("#38BDF8"))
	_mode_cycle_btn.tooltip_text = "اضغط للتبديل بين الكيبورد / الهاتف / GamePad"
	_mode_cycle_btn.pressed.connect(_on_cycle_mode_pressed)
	hbox.add_child(_mode_cycle_btn)

	_hint_label = Label.new()
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.clip_text = true
	_hint_label.add_theme_font_size_override("font_size", 11)
	_hint_label.add_theme_color_override("font_color", Color("#E2E8F0"))
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_hint_label)

	_manual_toggle_btn = _make_pill_button("🕹️ يدوي كامل", Color("#102A22"), Color("#00FFA3"))
	_manual_toggle_btn.pressed.connect(_on_toggle_manual_pressed)
	hbox.add_child(_manual_toggle_btn)

	_open_guide_btn = _make_pill_button("📖 دليل التحكم [F1]", Color("#1B1434"), Color("#B388FF"))
	_open_guide_btn.pressed.connect(toggle_guide)
	hbox.add_child(_open_guide_btn)


func _build_mobile_controls(parent_ctrl: Control) -> void:
	_mobile_layer_ctrl = Control.new()
	_mobile_layer_ctrl.name = "MobileTouchControls"
	_mobile_layer_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mobile_layer_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mobile_layer_ctrl.visible = false
	parent_ctrl.add_child(_mobile_layer_ctrl)

	_joystick = VirtualJoystickPad.new()
	_joystick.name = "VirtualJoystick"
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = 20.0
	_joystick.offset_top = -256.0
	_joystick.offset_right = 168.0
	_joystick.offset_bottom = -108.0
	_mobile_layer_ctrl.add_child(_joystick)

	var action_box := HBoxContainer.new()
	action_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	action_box.offset_left = -246.0
	action_box.offset_top = -186.0
	action_box.offset_right = -18.0
	action_box.offset_bottom = -112.0
	action_box.add_theme_constant_override("separation", 8)
	action_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mobile_layer_ctrl.add_child(action_box)

	var atk_btn := _make_touch_pad_button("⚡ هجوم\nضربة", Color("#301018"), Color("#FF3366"))
	atk_btn.pressed.connect(func() -> void:
		var hub: Node = _get_hub()
		if hub != null and hub.has_method("emit_virtual_primary_action"):
			hub.call("emit_virtual_primary_action")
	)
	action_box.add_child(atk_btn)

	var bar_btn := _make_touch_pad_button("🛡️\nحاجز", Color("#122436"), Color("#00F0FF"))
	bar_btn.pressed.connect(func() -> void:
		var hub: Node = _get_hub()
		if hub != null and hub.has_method("emit_virtual_quick_slot"):
			hub.call("emit_virtual_quick_slot", 5)
	)
	action_box.add_child(bar_btn)

	_touch_plant_btn = _make_touch_pad_button("💾 زرع\nتشويش", Color("#102A22"), Color("#00FFA3"))
	_touch_plant_btn.button_down.connect(func() -> void:
		var hub: Node = _get_hub()
		if hub != null:
			hub.call("set_virtual_interact_held", true)
			hub.call("emit_virtual_quick_slot", 6)
	)
	_touch_plant_btn.button_up.connect(func() -> void:
		var hub: Node = _get_hub()
		if hub != null:
			hub.call("set_virtual_interact_held", false)
	)
	action_box.add_child(_touch_plant_btn)


func _build_guide_modal(parent_ctrl: Control) -> void:
	_modal_backdrop = Control.new()
	_modal_backdrop.name = "ControlsGuideModal"
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.visible = false
	parent_ctrl.add_child(_modal_backdrop)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.03, 0.07, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_modal_backdrop.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820.0, 500.0)
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.08, 0.16, 0.98), Color("#00F0FF"), 14, 2, 16.0))
	center.add_child(panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 10)
	panel.add_child(main_vbox)

	# رأس النافذة
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	main_vbox.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = "🎮 الدليل الإرشادي للتحكم والأسلحة والأدوات"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color("#00F0FF"))
	header.add_child(title_lbl)

	var close_top_btn := _make_pill_button("✕ إغلاق", Color("#2A121C"), Color("#FF3366"), 13)
	close_top_btn.pressed.connect(close_guide)
	header.add_child(close_top_btn)

	# ألسنة وضع الإدخال (كيبورد | هاتف | GamePad)
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	main_vbox.add_child(mode_row)
	var modes_d: Dictionary = _guide_data.get("modes", {}) as Dictionary
	for mode_id: String in ["keyboard", "mobile", "gamepad"]:
		var m_info: Dictionary = modes_d.get(mode_id, {}) as Dictionary
		var btn := _make_pill_button(str(m_info.get("label_ar", mode_id)), Color("#101B2E"), Color("#38BDF8"), 13)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			_selected_mode = mode_id
			var hub: Node = _get_hub()
			if hub != null and hub.has_method("set_input_mode"):
				hub.call("set_input_mode", mode_id, mode_id == "mobile")
			_rebuild_modal_content()
		)
		mode_row.add_child(btn)
		_mode_tab_btns[mode_id] = btn

	# ألسنة المراحل الجانبية 2D وغرفة Deus EX
	var stage_row := HBoxContainer.new()
	stage_row.add_theme_constant_override("separation", 8)
	main_vbox.add_child(stage_row)
	var stage_names: Dictionary = {
		"levels_2d": "🏃 المراحل 2D",
		"stage3": "⚔️ غرفة Deus EX",
	}
	for s_key: String in ["levels_2d", "stage3"]:
		var s_btn := _make_pill_button(str(stage_names.get(s_key, s_key)), Color("#0F1B26"), Color("#00FFA3"), 12)
		s_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_btn.pressed.connect(func() -> void:
			_selected_stage_key = s_key
			_rebuild_modal_content()
		)
		stage_row.add_child(s_btn)
		_stage_tab_btns[s_key] = s_btn

	# منطقة المحتوى القابلة للتمرير
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)

	_modal_items_box = VBoxContainer.new()
	_modal_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_items_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_modal_items_box)

	# تذييل النافذة
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	main_vbox.add_child(footer)

	_modal_manual_btn = _make_pill_button("🕹️ التحكم الكامل باللاعب: مفعّل", Color("#102A22"), Color("#00FFA3"), 13)
	_modal_manual_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_manual_btn.pressed.connect(_on_toggle_manual_pressed)
	footer.add_child(_modal_manual_btn)

	var done_btn := _make_pill_button("متابعة اللعب ✓", Color("#11283B"), Color("#00F0FF"), 13)
	done_btn.pressed.connect(close_guide)
	footer.add_child(done_btn)


func _refresh_all() -> void:
	_refresh_hint_strip()
	_refresh_mobile_visibility()
	_rebuild_modal_content()


func _refresh_hint_strip() -> void:
	var hub: Node = _get_hub()
	var mode_id: String = str(hub.get("active_input_mode")) if hub != null else _selected_mode
	var manual_on: bool = bool(hub.get("manual_control_enabled")) if hub != null else true
	var stages_d: Dictionary = _guide_data.get("stages", {}) as Dictionary
	var stage_d: Dictionary = stages_d.get(_stage_num_to_key(_current_stage_num), {}) as Dictionary
	var hints_d: Dictionary = stage_d.get("quick_hint", {}) as Dictionary
	var modes_d: Dictionary = _guide_data.get("modes", {}) as Dictionary
	var mode_info: Dictionary = modes_d.get(mode_id, {}) as Dictionary

	if _mode_cycle_btn != null:
		_mode_cycle_btn.text = str(mode_info.get("short_ar", mode_id))
	if _hint_label != null:
		_hint_label.text = str(hints_d.get(mode_id, "WASD/الأسهم للحركة • Space/Click للإجراء الأساسي • F1 للدليل"))
	if _manual_toggle_btn != null:
		_manual_toggle_btn.text = "🕹️ يدوي كامل" if manual_on else "🤖 مساعد AI"
	if _modal_manual_btn != null:
		_modal_manual_btn.text = "🕹️ التحكم الكامل باللاعب: مفعّل (حر)" if manual_on else "🤖 وضع المساعدة الآلية: مفعّل (تحكم مع دعم AI)"


func _refresh_mobile_visibility() -> void:
	if _mobile_layer_ctrl == null:
		return
	var hub: Node = _get_hub()
	var show_touch: bool = hub != null and hub.has_method("should_show_mobile_controls") and hub.call("should_show_mobile_controls") == true
	_mobile_layer_ctrl.visible = show_touch and not _is_guide_open


func _rebuild_modal_content() -> void:
	if _modal_items_box == null:
		return
	for child: Node in _modal_items_box.get_children():
		child.queue_free()

	for m_key: Variant in _mode_tab_btns.keys():
		var b: Button = _mode_tab_btns[m_key] as Button
		if b != null:
			b.modulate = Color(1.15, 1.15, 1.25, 1.0) if str(m_key) == _selected_mode else Color(0.68, 0.72, 0.80, 0.9)
	for s_key: Variant in _stage_tab_btns.keys():
		var sb: Button = _stage_tab_btns[s_key] as Button
		if sb != null:
			sb.modulate = Color(1.15, 1.20, 1.15, 1.0) if str(s_key) == _selected_stage_key else Color(0.68, 0.72, 0.80, 0.9)

	var stages_d: Dictionary = _guide_data.get("stages", {}) as Dictionary
	var stage_d: Dictionary = stages_d.get(_selected_stage_key, {}) as Dictionary
	if stage_d.is_empty():
		return

	# بطاقة هدف المرحلة وقواعدها
	_add_info_card(
		str(stage_d.get("title_ar", "")),
		str(stage_d.get("objective_ar", "")),
		Color("#00FFA3")
	)

	# بطاقة التحرك والتصويب لجهاز الإدخال المختار
	var mov_d: Dictionary = stage_d.get("movement", {}) as Dictionary
	_add_info_card(
		"🕹️ التحرك والتوجيه (%s)" % _selected_mode.to_upper(),
		str(mov_d.get(_selected_mode, "")),
		Color("#38BDF8")
	)

	# بطاقات الأسلحة والأدوات المتاحة في المرحلة
	var items_arr: Variant = stage_d.get("items", [])
	if items_arr is Array:
		for entry: Variant in items_arr as Array:
			if entry is Dictionary:
				_add_weapon_item_card(entry as Dictionary)


func _add_info_card(heading: String, body: String, accent: Color) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box_style(Color(0.07, 0.11, 0.20, 0.92), accent, 10, 1, 10.0))
	_modal_items_box.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var h_lbl := Label.new()
	h_lbl.text = heading
	h_lbl.add_theme_font_size_override("font_size", 14)
	h_lbl.add_theme_color_override("font_color", accent)
	vbox.add_child(h_lbl)

	var b_lbl := Label.new()
	b_lbl.text = body
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.add_theme_font_size_override("font_size", 12)
	b_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	vbox.add_child(b_lbl)


func _add_weapon_item_card(item: Dictionary) -> void:
	var accent := Color(str(item.get("color", "#00F0FF")))
	var keys_d: Dictionary = item.get("keys", {}) as Dictionary
	var key_badge: String = str(keys_d.get(_selected_mode, "-"))

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box_style(Color(0.08, 0.12, 0.22, 0.90), Color(accent.r, accent.g, accent.b, 0.65), 10, 1, 10.0))
	_modal_items_box.add_child(card)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_theme_constant_override("separation", 3)
	hbox.add_child(info_box)

	var name_lbl := Label.new()
	name_lbl.text = str(item.get("name_ar", ""))
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", accent)
	info_box.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = str(item.get("desc_ar", ""))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	info_box.add_child(desc_lbl)

	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(215.0, 42.0)
	badge.add_theme_stylebox_override("panel", _make_box_style(Color(0.04, 0.07, 0.14, 0.98), accent, 8, 1, 8.0))
	hbox.add_child(badge)

	var key_lbl := Label.new()
	key_lbl.text = key_badge
	key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	key_lbl.add_theme_font_size_override("font_size", 12)
	key_lbl.add_theme_color_override("font_color", Color("#FFFFFF"))
	badge.add_child(key_lbl)


func _on_hub_mode_changed(mode_id: String) -> void:
	_selected_mode = mode_id
	_refresh_all()


func _on_hub_manual_changed(_enabled: bool) -> void:
	_refresh_hint_strip()


func _on_cycle_mode_pressed() -> void:
	var hub: Node = _get_hub()
	if hub == null:
		return
	var cur: String = str(hub.get("active_input_mode"))
	var next_mode: String = "mobile" if cur == "keyboard" else ("gamepad" if cur == "mobile" else "keyboard")
	if hub.has_method("set_input_mode"):
		hub.call("set_input_mode", next_mode, next_mode == "mobile")


func _on_toggle_manual_pressed() -> void:
	var hub: Node = _get_hub()
	if hub != null and hub.has_method("toggle_manual_control"):
		hub.call("toggle_manual_control")


func _get_hub() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("PlayerInputHub")


func _make_box_style(bg: Color, border: Color, radius: int, border_w: int, pad: float = 4.0) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(radius)
	st.content_margin_left = pad
	st.content_margin_right = pad
	st.content_margin_top = pad * 0.65
	st.content_margin_bottom = pad * 0.65
	return st


func _make_pill_button(txt: String, bg: Color, border: Color, font_sz: int = 11) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var st := _make_box_style(bg, border, 7, 1, 8.0)
	var hv := st.duplicate() as StyleBoxFlat
	hv.bg_color = bg.lerp(border, 0.28)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", font_sz)
	return btn


func _make_touch_pad_button(txt: String, bg: Color, border: Color) -> Button:
	var btn := _make_pill_button(txt, bg, border, 12)
	btn.custom_minimum_size = Vector2(72.0, 72.0)
	return btn
