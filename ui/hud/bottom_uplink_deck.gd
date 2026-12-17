class_name BottomUplinkDeck
extends CanvasLayer

## Touch-friendly iOS/Desktop Bottom Operator Uplink Deck.
## Provides instant wireless command buttons, Overclock Power Throttle slider,
## stage toggle access, and the Laptop Upgrade & Cloud modal launcher.

signal throttle_changed(new_throttle: float)
signal wireless_command_sent(command_name: String)
signal open_upgrade_dock_requested()

const MAIN_ARENA_SCENE_PATH: String = "res://scenes/campaign/sector_map_screen.tscn"
const STAGE_3D_SCENE_PATH: String = "res://arenas/stage3d/stage2_tennis_3d.tscn"
const STAGE_3_DEUS_EX_SCENE_PATH: String = "res://arenas/stage3_deus_ex/stage3_deus_ex.tscn"
const CYBERFORGE_ASSETS := preload("res://core/cyberforge_assets.gd")
const CONTROLS_GUIDE_SCRIPT := preload("res://ui/hud/controls_guide_overlay.gd")

var main_container: PanelContainer
var throttle_slider: HSlider
var status_label: Label
var stage_button: Button
var stage3d_button: Button
var stage3_button: Button
var guide_button: Button

var _controls_guide: CanvasLayer

var _btn_data: Button
var _btn_mirror: Button
var _btn_recharge: Button
var _btn_weapon: Button
var _btn_barrier: Button
var _btn_scramble: Button
var _active_stage: int = 1
var _is_3d_scene: bool = false
var _is_stage3_scene: bool = false


func _ready() -> void:
	layer = 15 # Renders above arena court/HUD and below major modal labs
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		var scene_path: String = tree.current_scene.scene_file_path
		_is_stage3_scene = scene_path == STAGE_3_DEUS_EX_SCENE_PATH or tree.current_scene.name == "Stage3DeusEx"
		_is_3d_scene = scene_path == STAGE_3D_SCENE_PATH or tree.current_scene is Node3D
	_build_touch_friendly_deck()
	_controls_guide = CONTROLS_GUIDE_SCRIPT.new() as CanvasLayer
	_controls_guide.name = "ControlsGuideOverlay"
	add_child(_controls_guide)
	if _is_stage3_scene:
		_active_stage = 3
	elif _is_3d_scene:
		_active_stage = 2
	_refresh_stage_labels()


func _build_touch_friendly_deck() -> void:
	var root_ctrl: Control = Control.new()
	root_ctrl.name = "BottomUplinkRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# Bottom container respecting iOS safe area padding
	var margin_wrapper: MarginContainer = MarginContainer.new()
	margin_wrapper.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin_wrapper.offset_top = -126.0
	margin_wrapper.offset_bottom = 0.0
	margin_wrapper.add_theme_constant_override("margin_left", 14)
	margin_wrapper.add_theme_constant_override("margin_right", 14)
	margin_wrapper.add_theme_constant_override("margin_bottom", 14)
	margin_wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(margin_wrapper)

	main_container = PanelContainer.new()
	main_container.mouse_filter = Control.MOUSE_FILTER_STOP
	var style_box: StyleBoxFlat = StyleBoxFlat.new()
	style_box.bg_color = Color("#0D1322").lerp(Color("#000000"), 0.3)
	style_box.border_color = Color("#00F0FF")
	style_box.set_border_width_all(2)
	style_box.set_corner_radius_all(18)
	style_box.content_margin_left = 12.0
	style_box.content_margin_right = 12.0
	style_box.content_margin_top = 10.0
	style_box.content_margin_bottom = 10.0
	main_container.add_theme_stylebox_override("panel", style_box)
	margin_wrapper.add_child(main_container)

	var scroll_bar: ScrollContainer = ScrollContainer.new()
	scroll_bar.name = "DeckScroll"
	scroll_bar.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_bar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_bar.custom_minimum_size = Vector2(0.0, 62.0)
	scroll_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	main_container.add_child(scroll_bar)

	# Main horizontal deck: Upgrade Button + Stage Switch + 3D Switch | Wireless Commands | Power Throttle
	var h_layout: HBoxContainer = HBoxContainer.new()
	h_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	h_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_layout.add_theme_constant_override("separation", 8)
	h_layout.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll_bar.add_child(h_layout)

	# 1. Laptop Code & Cloud Upgrade + Stage Toggle + 3D Toggle
	var upgrade_btn: Button = _create_touch_button("اللابتوب\nوالسحابة", Color("#112233"), Color("#00F0FF"), CYBERFORGE_ASSETS.ASSET_TERMINAL)
	upgrade_btn.pressed.connect(func() -> void:
		_pulse_deck()
		open_upgrade_dock_requested.emit()
	)
	h_layout.add_child(upgrade_btn)

	stage_button = _create_touch_button("🎾 حلبة\nالتنس 2", Color("#10241A"), Color("#CCFF00"))
	stage_button.pressed.connect(_on_stage_button_pressed)
	h_layout.add_child(stage_button)

	stage3d_button = _create_touch_button("2.5D\nالعادي" if _is_3d_scene else "ملعب\n3D", Color("#141E36"), Color("#38BDF8"), CYBERFORGE_ASSETS.ASSET_DRONE)
	stage3d_button.pressed.connect(_on_stage3d_button_pressed)
	h_layout.add_child(stage3d_button)

	stage3_button = _create_touch_button(
		"2.5D\nالرئيسي" if _is_stage3_scene else "مرحلة 3\nDeus EX",
		Color("#22122A"),
		Color("#F59E0B"),
		CYBERFORGE_ASSETS.ASSET_PLASMA_KATANA
	)
	stage3_button.pressed.connect(_on_stage3_button_pressed)
	h_layout.add_child(stage3_button)

	guide_button = _create_touch_button("🎮 دليل\nالتحكم", Color("#102030"), Color("#38BDF8"))
	guide_button.pressed.connect(_on_guide_button_pressed)
	h_layout.add_child(guide_button)

	h_layout.add_child(_create_vertical_separator())

	# 2. Direct Touch-Friendly Wireless Commands
	var commands_grid: HBoxContainer = HBoxContainer.new()
	commands_grid.add_theme_constant_override("separation", 7)
	commands_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	h_layout.add_child(commands_grid)

	_btn_data = _create_touch_button("جمع\nالبيانات", Color("#102A22"), Color("#00FFA3"), CYBERFORGE_ASSETS.ASSET_NEURAL_CHIP)
	_btn_data.pressed.connect(_on_cmd_1_pressed)
	commands_grid.add_child(_btn_data)

	_btn_mirror = _create_touch_button("💠 توجيه\nالمرآة", Color("#1A1530"), Color("#B388FF"))
	_btn_mirror.pressed.connect(_on_cmd_2_pressed)
	commands_grid.add_child(_btn_mirror)

	_btn_recharge = _create_touch_button("🔋 طلب\nالشحن", Color("#2A2210"), Color("#FFD740"))
	_btn_recharge.pressed.connect(_on_cmd_3_pressed)
	commands_grid.add_child(_btn_recharge)

	_btn_weapon = _create_touch_button("🌊 دفع\nحركي", Color("#301015"), Color("#FF3366"))
	_btn_weapon.pressed.connect(_on_cmd_4_pressed)
	commands_grid.add_child(_btn_weapon)

	_btn_barrier = _create_touch_button("🛡️ نشر\nالجدار", Color("#152030"), Color("#00F0FF"))
	_btn_barrier.pressed.connect(func() -> void: _send_command("deploy_light_barrier"))
	commands_grid.add_child(_btn_barrier)

	_btn_scramble = _create_touch_button("🌀 تشويش\nمنطقي", Color("#201030"), Color("#B388FF"))
	_btn_scramble.pressed.connect(func() -> void: _send_command("plant_virus" if _is_stage3_scene else "trigger_logic_scramble"))
	commands_grid.add_child(_btn_scramble)

	h_layout.add_child(_create_vertical_separator())

	# 3. Overclock Power & Speed Throttle Slider
	var throttle_vbox: VBoxContainer = VBoxContainer.new()
	throttle_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	throttle_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	h_layout.add_child(throttle_vbox)

	status_label = Label.new()
	status_label.text = "⚡ تردد الطاقة: 1.00x (متوازن)"
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.add_theme_color_override("font_color", Color("#00F0FF"))
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	throttle_vbox.add_child(status_label)

	throttle_slider = HSlider.new()
	throttle_slider.custom_minimum_size = Vector2(145.0, 28.0)
	throttle_slider.focus_mode = Control.FOCUS_NONE
	throttle_slider.mouse_filter = Control.MOUSE_FILTER_STOP
	throttle_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	throttle_slider.min_value = 0.5
	throttle_slider.max_value = 2.0
	throttle_slider.step = 0.25
	throttle_slider.value = 1.0
	throttle_slider.value_changed.connect(_on_throttle_slider_changed)
	throttle_vbox.add_child(throttle_slider)


func _create_touch_button(text: String, bg_col: Color, border_col: Color, icon_path: String = "") -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(74.0, 56.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not icon_path.is_empty():
		var icon_tex: Texture2D = CYBERFORGE_ASSETS.load_ui_icon(icon_path, 20)
		if icon_tex != null:
			btn.icon = icon_tex
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			btn.custom_minimum_size = Vector2(78.0, 60.0)

	var btn_style: StyleBoxFlat = StyleBoxFlat.new()
	btn_style.bg_color = bg_col
	btn_style.border_color = border_col
	btn_style.set_border_width_all(1)
	btn_style.set_corner_radius_all(10)
	btn.add_theme_stylebox_override("normal", btn_style)

	var hover_style: StyleBoxFlat = btn_style.duplicate() as StyleBoxFlat
	hover_style.bg_color = bg_col.lerp(border_col, 0.3)
	btn.add_theme_stylebox_override("pressed", hover_style)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	btn.add_theme_color_override("font_color", Color("#FFFFFF"))
	btn.add_theme_font_size_override("font_size", 11)
	return btn


func _create_vertical_separator() -> Control:
	var sep: Control = Control.new()
	sep.custom_minimum_size = Vector2(4.0, 48.0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line: ColorRect = ColorRect.new()
	line.color = Color("#223344")
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sep.add_child(line)
	return sep


func _on_cmd_1_pressed() -> void:
	if _is_stage3_scene:
		_send_command("rubber_rounds")
	else:
		_send_command("tennis_smash" if _active_stage == 2 else "collect_data")


func _on_cmd_2_pressed() -> void:
	if _is_stage3_scene:
		_send_command("stun_blade")
	else:
		_send_command("tennis_cross" if _active_stage == 2 else "control_mirror")


func _on_cmd_3_pressed() -> void:
	if _is_stage3_scene:
		_send_command("stun_dagger")
	else:
		_send_command("tennis_mirror_aim" if _active_stage == 2 else "recharge_sync")


func _on_cmd_4_pressed() -> void:
	_send_command("stun_grenade" if _is_stage3_scene else "virtual_weapon_push")


func _on_stage_button_pressed() -> void:
	_pulse_deck()
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var gm: Node = tree.get_first_node_in_group("game_manager")
	if gm != null and gm.has_method("toggle_arena_stage"):
		_active_stage = int(gm.call("toggle_arena_stage"))
		_refresh_stage_labels()
	elif (_is_3d_scene or _is_stage3_scene) and ResourceLoader.exists(MAIN_ARENA_SCENE_PATH):
		tree.paused = false
		tree.change_scene_to_file(MAIN_ARENA_SCENE_PATH)


func _on_stage3d_button_pressed() -> void:
	_pulse_deck()
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	tree.paused = false
	if _is_3d_scene:
		if ResourceLoader.exists(MAIN_ARENA_SCENE_PATH):
			tree.change_scene_to_file(MAIN_ARENA_SCENE_PATH)
	elif ResourceLoader.exists(STAGE_3D_SCENE_PATH):
		tree.change_scene_to_file(STAGE_3D_SCENE_PATH)


func _on_stage3_button_pressed() -> void:
	_pulse_deck()
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	tree.paused = false
	if _is_stage3_scene:
		if ResourceLoader.exists(MAIN_ARENA_SCENE_PATH):
			tree.change_scene_to_file(MAIN_ARENA_SCENE_PATH)
	elif ResourceLoader.exists(STAGE_3_DEUS_EX_SCENE_PATH):
		tree.change_scene_to_file(STAGE_3_DEUS_EX_SCENE_PATH)


func _refresh_stage_labels() -> void:
	if _is_stage3_scene:
		if stage_button != null:
			stage_button.text = "🏟️ الحلبة\nالأولى 1"
		if _btn_data != null:
			_btn_data.text = "[1] طلقة\nمطاطية"
			_btn_data.icon = null
		if _btn_mirror != null:
			_btn_mirror.text = "[2] سيف\nإغماء"
			_btn_mirror.icon = CYBERFORGE_ASSETS.load_ui_icon(CYBERFORGE_ASSETS.ASSET_PLASMA_KATANA, 20)
		if _btn_recharge != null:
			_btn_recharge.text = "[3] خنجر\nسريع"
		if _btn_weapon != null:
			_btn_weapon.text = "[4] قنبلة\nإغماء"
			_btn_weapon.icon = CYBERFORGE_ASSETS.load_ui_icon(CYBERFORGE_ASSETS.ASSET_EMP_GRENADE, 20)
		if _btn_barrier != null:
			_btn_barrier.text = "[Q] حاجز\nضوئي"
		if _btn_scramble != null:
			_btn_scramble.text = "[E] زرع\nالفيروس"
			_btn_scramble.icon = CYBERFORGE_ASSETS.load_ui_icon(CYBERFORGE_ASSETS.ASSET_NEURAL_CHIP, 20)
		_sync_guide_stage()
		return

	var is_stage2: bool = _active_stage == 2
	if stage_button != null:
		stage_button.text = "🏟️ الحلبة\nالأولى 1" if is_stage2 else "🎾 حلبة\nالتنس 2"
	if _btn_data != null:
		_btn_data.text = "[1] ضربة\nساحقة" if is_stage2 else "[1] جمع\nالبيانات"
	if _btn_mirror != null:
		_btn_mirror.text = "[2] زاوية\nقطرية" if is_stage2 else "[2] توجيه\nالمرآة"
	if _btn_recharge != null:
		_btn_recharge.text = "[3] مرآة\nالتعجيل" if is_stage2 else "[3] طلب\nالشحن"
	if _btn_weapon != null:
		_btn_weapon.text = "[4] دفع\nحركي"
	if _btn_barrier != null:
		_btn_barrier.text = "[Q] نشر\nالجدار"
	if _btn_scramble != null:
		_btn_scramble.text = "[E] تشويش\nمنطقي"
	_sync_guide_stage()


func _sync_guide_stage() -> void:
	if _controls_guide != null and _controls_guide.has_method("set_current_stage"):
		var s_num: int = 3 if _is_stage3_scene else (2 if (_is_3d_scene or _active_stage == 2) else 1)
		_controls_guide.call("set_current_stage", s_num)


func _on_guide_button_pressed() -> void:
	_pulse_deck()
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub != null and hub.has_method("request_toggle_guide"):
		hub.call("request_toggle_guide")
	elif _controls_guide != null and _controls_guide.has_method("toggle_guide"):
		_controls_guide.call("toggle_guide")


func adjust_throttle_by(delta_step: float) -> void:
	if throttle_slider != null:
		throttle_slider.value = clampf(throttle_slider.value + delta_step, throttle_slider.min_value, throttle_slider.max_value)


func _pulse_deck() -> void:
	if main_container != null:
		var tw: Tween = create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		main_container.self_modulate = Color(1.22, 1.28, 1.35, 1.0)
		tw.tween_property(main_container, "self_modulate", Color.WHITE, 0.14)


func _send_command(cmd_name: String) -> void:
	# تفعيل الاهتزاز اللمسي الخفيف (Haptic Feedback) المخصص للأزرار على iOS/Android
	Input.vibrate_handheld(25)
	wireless_command_sent.emit(cmd_name)
	_pulse_deck()


func _on_throttle_slider_changed(val: float) -> void:
	var mode_text: String = "متوازن"
	if val <= 0.5:
		mode_text = "موفر للطاقة (بطيء)"
	elif val >= 1.75:
		mode_text = "طاقة قصوى (استنزاف عالي!)"
	elif val > 1.0:
		mode_text = "هجومي مسرع"

	if status_label != null:
		status_label.text = "⚡ تردد الطاقة: %.2fx (%s)" % [val, mode_text]
	throttle_changed.emit(val)
