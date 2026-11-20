class_name LaptopCommandConsole
extends CanvasLayer

## Unified collapsible bottom Laptop Command Console.
## Controls Power & Weapon Throttle (1x / 1.5x / 2x), Stage 1 & Stage 2 (Cyber-Tennis)
## direct wireless orders, stage switching, and opens TacticalTuningDock.

const PANEL_BG: Color = Color(0.043, 0.063, 0.118, 0.92)
const CYAN_ACCENT: Color = Color("#00F0FF")
const GOLD_ACCENT: Color = Color("#FFD740")
const GREEN_ACCENT: Color = Color("#00FFA3")
const TENNIS_LIME: Color = Color("#CCFF00")

var _deck_holder: Control
var _deck_panel: PanelContainer
var _toggle_button: Button
var _stage_switch_button: Button
var _stage1_orders_box: HBoxContainer
var _stage2_orders_box: HBoxContainer
var _is_collapsed: bool = false
var _slide_tween: Tween

var _throttle_buttons: Dictionary = {}
var _current_throttle: float = 1.0
var _active_stage: int = 1


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_console_ui()
	_refresh_throttle_buttons()
	_refresh_stage_controls()


func _build_console_ui() -> void:
	var root_ctrl: Control = Control.new()
	root_ctrl.name = "LaptopConsoleRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	_deck_holder = Control.new()
	_deck_holder.name = "LaptopDeckHolder"
	_deck_holder.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_deck_holder.offset_top = -92.0
	_deck_holder.offset_bottom = 0.0
	_deck_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_deck_holder)

	_toggle_button = Button.new()
	_toggle_button.text = "💻 إخفاء لابتوب القيادة"
	_toggle_button.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toggle_button.offset_left = -88.0
	_toggle_button.offset_right = 88.0
	_toggle_button.offset_top = 0.0
	_toggle_button.offset_bottom = 22.0
	_toggle_button.add_theme_font_size_override("font_size", 10)
	_toggle_button.add_theme_stylebox_override("normal", _make_style(PANEL_BG, CYAN_ACCENT, 10, 1))
	_toggle_button.add_theme_stylebox_override("hover", _make_style(Color(0.08, 0.14, 0.24, 0.96), CYAN_ACCENT, 10, 1))
	_toggle_button.pressed.connect(_on_toggle_pressed)
	_deck_holder.add_child(_toggle_button)

	var margin_box: MarginContainer = MarginContainer.new()
	margin_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin_box.offset_top = -66.0
	margin_box.offset_bottom = -6.0
	margin_box.add_theme_constant_override("margin_left", 18)
	margin_box.add_theme_constant_override("margin_right", 18)
	margin_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck_holder.add_child(margin_box)

	_deck_panel = PanelContainer.new()
	_deck_panel.custom_minimum_size = Vector2(0.0, 56.0)
	_deck_panel.add_theme_stylebox_override("panel", _make_style(PANEL_BG, CYAN_ACCENT, 14, 1))
	margin_box.add_child(_deck_panel)

	var main_hbox: HBoxContainer = HBoxContainer.new()
	main_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	main_hbox.add_theme_constant_override("separation", 8)
	_deck_panel.add_child(main_hbox)

	# 1) Power & Virtual Weapon Throttle
	var throttle_box: HBoxContainer = HBoxContainer.new()
	throttle_box.add_theme_constant_override("separation", 5)
	main_hbox.add_child(throttle_box)

	var throttle_specs: Array[Dictionary] = [
		{"val": 1.0, "label": "🐢 1x هادئ", "col": GREEN_ACCENT},
		{"val": 1.5, "label": "⚡ 1.5x متوازن", "col": CYAN_ACCENT},
		{"val": 2.0, "label": "🔥 2x طاقة قصوى", "col": GOLD_ACCENT},
	]
	for spec: Dictionary in throttle_specs:
		var t_val: float = float(spec["val"])
		var t_btn: Button = Button.new()
		t_btn.text = str(spec["label"])
		t_btn.custom_minimum_size = Vector2(92.0, 36.0)
		t_btn.add_theme_font_size_override("font_size", 11)
		t_btn.pressed.connect(func() -> void: _on_throttle_selected(t_val))
		throttle_box.add_child(t_btn)
		_throttle_buttons[t_val] = t_btn

	main_hbox.add_child(VSeparator.new())

	# 2a) Stage 1 Wireless Orders
	_stage1_orders_box = HBoxContainer.new()
	_stage1_orders_box.add_theme_constant_override("separation", 5)
	main_hbox.add_child(_stage1_orders_box)

	var stage1_specs: Array[Dictionary] = [
		{"key": "COLLECT_DATA", "label": "🎯 اجمع البيانات"},
		{"key": "CONTROL_MIRROR", "label": "💠 وجّه المرآة"},
		{"key": "RECHARGE_SYNC", "label": "🔋 انسحب للشحن"},
		{"key": "FIRE_WEAPON", "label": "🌊 أطلق السلاح"},
	]
	for order_def: Dictionary in stage1_specs:
		var order_key: String = str(order_def["key"])
		var o_btn: Button = Button.new()
		o_btn.text = str(order_def["label"])
		o_btn.custom_minimum_size = Vector2(98.0, 36.0)
		o_btn.add_theme_font_size_override("font_size", 11)
		o_btn.add_theme_stylebox_override("normal", _make_style(Color(0.08, 0.13, 0.24, 0.95), Color(0.32, 0.72, 0.96, 0.75), 10, 1))
		o_btn.add_theme_stylebox_override("hover", _make_style(Color(0.12, 0.22, 0.36, 1.0), CYAN_ACCENT, 10, 2))
		o_btn.pressed.connect(func() -> void: _issue_wireless_order(order_key))
		_stage1_orders_box.add_child(o_btn)

	# 2b) Stage 2 Cyber-Tennis Tactical Orders
	_stage2_orders_box = HBoxContainer.new()
	_stage2_orders_box.add_theme_constant_override("separation", 6)
	_stage2_orders_box.visible = false
	main_hbox.add_child(_stage2_orders_box)

	var stage2_specs: Array[Dictionary] = [
		{"key": "TENNIS_SMASH", "label": "⚡ ضربة ساحقة - Smash"},
		{"key": "TENNIS_CROSS", "label": "📐 زاوية قطرية - Cross"},
		{"key": "TENNIS_MIRROR_AIM", "label": "🎯 توجيه نحو مرآة التعجيل"},
	]
	for t_def: Dictionary in stage2_specs:
		var shot_key: String = str(t_def["key"])
		var t_btn: Button = Button.new()
		t_btn.text = str(t_def["label"])
		t_btn.custom_minimum_size = Vector2(132.0, 36.0)
		t_btn.add_theme_font_size_override("font_size", 11)
		t_btn.add_theme_stylebox_override("normal", _make_style(Color(0.08, 0.16, 0.22, 0.95), Color(TENNIS_LIME.r, TENNIS_LIME.g, TENNIS_LIME.b, 0.80), 10, 1))
		t_btn.add_theme_stylebox_override("hover", _make_style(Color(0.12, 0.24, 0.30, 1.0), TENNIS_LIME, 10, 2))
		t_btn.pressed.connect(func() -> void: _issue_wireless_order(shot_key))
		_stage2_orders_box.add_child(t_btn)

	main_hbox.add_child(VSeparator.new())

	# 3) Stage 2 Tennis Transition & Code Upgrade Buttons
	_stage_switch_button = Button.new()
	_stage_switch_button.text = "🎾 المرحلة 2: التنس ورد الفعل"
	_stage_switch_button.custom_minimum_size = Vector2(166.0, 36.0)
	_stage_switch_button.add_theme_font_size_override("font_size", 11)
	_stage_switch_button.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.22, 0.14, 0.96), TENNIS_LIME, 10, 1))
	_stage_switch_button.add_theme_stylebox_override("hover", _make_style(Color(0.14, 0.30, 0.18, 1.0), TENNIS_LIME, 10, 2))
	_stage_switch_button.pressed.connect(_on_stage_switch_pressed)
	main_hbox.add_child(_stage_switch_button)

	var upgrade_btn: Button = Button.new()
	upgrade_btn.text = "💻 الكود والسحابة"
	upgrade_btn.custom_minimum_size = Vector2(114.0, 36.0)
	upgrade_btn.add_theme_font_size_override("font_size", 11)
	upgrade_btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.14, 0.28, 0.96), Color("#B388FF"), 10, 1))
	upgrade_btn.add_theme_stylebox_override("hover", _make_style(Color(0.16, 0.22, 0.40, 1.0), Color("#B388FF"), 10, 2))
	upgrade_btn.pressed.connect(_on_open_upgrade_lab_pressed)
	main_hbox.add_child(upgrade_btn)


func _on_toggle_pressed() -> void:
	_is_collapsed = not _is_collapsed
	_toggle_button.text = "💻 فتح لابتوب القيادة" if _is_collapsed else "💻 إخفاء لابتوب القيادة"

	if _slide_tween != null and _slide_tween.is_running():
		_slide_tween.kill()

	var target_top: float = -24.0 if _is_collapsed else -92.0
	var target_bottom: float = 68.0 if _is_collapsed else 0.0
	_slide_tween = create_tween()
	_slide_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_slide_tween.set_parallel(true)
	_slide_tween.tween_property(_deck_holder, "offset_top", target_top, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(_deck_holder, "offset_bottom", target_bottom, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_stage_switch_pressed() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var gm: Node = tree.get_first_node_in_group("game_manager")
	if gm != null and gm.has_method("toggle_arena_stage"):
		var new_stage: int = int(gm.call("toggle_arena_stage"))
		_active_stage = new_stage
		_refresh_stage_controls()


func _refresh_stage_controls() -> void:
	var is_stage2: bool = _active_stage == 2
	if _stage1_orders_box != null:
		_stage1_orders_box.visible = not is_stage2
	if _stage2_orders_box != null:
		_stage2_orders_box.visible = is_stage2
	if _stage_switch_button != null:
		_stage_switch_button.text = "🏟️ العودة للمرحلة 1: الحلبة" if is_stage2 else "🎾 المرحلة 2: التنس ورد الفعل"


func _on_throttle_selected(throttle_value: float) -> void:
	_current_throttle = throttle_value
	_refresh_throttle_buttons()

	var player_bot: KineticBot = _find_player_bot()
	if player_bot != null:
		player_bot.set_power_throttle(throttle_value)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("wireless_command_sent", _get_player_team_id(), "THROTTLE %.1fx" % throttle_value)


func _issue_wireless_order(order_key: String) -> void:
	var player_bot: KineticBot = _find_player_bot()
	if player_bot != null:
		var brain: Node = player_bot.get_node_or_null("AgentBrain")
		if brain != null and brain.has_method("issue_wireless_order"):
			brain.call("issue_wireless_order", order_key, 6.0)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("wireless_command_sent", _get_player_team_id(), order_key)


func _on_open_upgrade_lab_pressed() -> void:
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("wireless_command_sent", _get_player_team_id(), "CODE_UPGRADE")

	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	var candidates: Array[Node] = tree.root.find_children("*", "CanvasLayer", true, false)
	for node: Node in candidates:
		if node.has_method("open_dock"):
			node.call("open_dock")
			return


func _refresh_throttle_buttons() -> void:
	var color_map: Dictionary = {
		1.0: GREEN_ACCENT,
		1.5: CYAN_ACCENT,
		2.0: GOLD_ACCENT,
	}
	for t_key: Variant in _throttle_buttons.keys():
		var t_val: float = float(t_key)
		var btn: Button = _throttle_buttons[t_key] as Button
		if btn == null:
			continue
		var accent: Color = color_map.get(t_val, CYAN_ACCENT) as Color
		var is_active: bool = is_equal_approx(t_val, _current_throttle)
		var fill: Color = Color(accent.r, accent.g, accent.b, 0.28) if is_active else Color(0.07, 0.11, 0.19, 0.95)
		var border: Color = accent if is_active else Color(0.26, 0.35, 0.48, 0.7)
		btn.add_theme_stylebox_override("normal", _make_style(fill, border, 10, 2 if is_active else 1))
		btn.add_theme_stylebox_override("hover", _make_style(Color(accent.r, accent.g, accent.b, 0.36), accent, 10, 2))
		btn.add_theme_color_override("font_color", Color.WHITE if is_active else Color(0.80, 0.88, 0.96))


func _get_player_team_id() -> int:
	var tree: SceneTree = get_tree()
	if tree != null:
		var gm: Node = tree.get_first_node_in_group("game_manager")
		if gm != null:
			var p_var: Variant = gm.get("player_team_id")
			if p_var != null:
				return int(p_var)
	return 0


func _find_player_bot() -> KineticBot:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var p_team: int = _get_player_team_id()
	for node: Node in tree.get_nodes_in_group("kinetic_bots"):
		if not (node is KineticBot) or not is_instance_valid(node):
			continue
		var bot: KineticBot = node as KineticBot
		if bot.get("auto_patrol") == true or bot.is_benched:
			continue
		if bot.team_id == p_team or bot.is_player_controlled_ai:
			return bot
	return null


func _make_style(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_w)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style
