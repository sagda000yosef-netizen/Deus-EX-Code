class_name TacticalTuningDock
extends CanvasLayer

## Clean Sci-Fi Engineering Lab UI for configuring AI Avatar ideology before/during matches.
## Procedurally constructed in GDScript with pause-safe processing (PROCESS_MODE_ALWAYS).

const PANEL_BG_COLOR: Color = Color("#0B101E")
const CARD_BG_COLOR: Color = Color(0.075, 0.11, 0.20, 0.96)
const BACKDROP_COLOR: Color = Color(0.02, 0.035, 0.08, 0.76)
const LOCAL_SAVE_MANAGER := preload("res://core/local_save_manager.gd")

const AVATAR_IDS: Array[String] = ["architect", "ghost", "dynamo", "spider", "scorpion"]
const AVATAR_BUTTON_TITLES: Dictionary = {
	"architect": "المعماري - ARCHITECT",
	"ghost": "الطيف - GHOST",
	"dynamo": "الدينامو - DYNAMO",
	"spider": "العنكبوت التكتيكي - SPIDER",
	"scorpion": "العقرب الحارس - SCORPION",
}
const AVATAR_COLORS: Dictionary = {
	"architect": Color("#00F0FF"),
	"ghost": Color("#B388FF"),
	"dynamo": Color("#FFD740"),
	"spider": Color("#39E6C1"),
	"scorpion": Color("#FF8A50"),
}

const WEIGHT_DEFS: Array[Dictionary] = [
	{"key": "capture_data_node", "label": "جمع عُقد البيانات (Capture Data Node)"},
	{"key": "maintain_energy_balance", "label": "الحفاظ على التوازن والشحن (Energy Balance)"},
	{"key": "control_prism_mirrors", "label": "السيطرة على مرايا الليزر (Control Mirrors)"},
	{"key": "disrupt_opponent", "label": "مناورة وتشويش الخصم (Disrupt Opponent)"},
	{"key": "evade_crowded_zones", "label": "المراوغة وتجنب الازدحام (Evade Crowds)"},
]

var current_editing_config: Dictionary = {}
var _selected_avatar_id: String = "architect"
var _syncing_ui: bool = false
var _has_deployed_once: bool = false

var _modal_backdrop: ColorRect
var _main_panel: PanelContainer
var _floating_open_button: Button
var _header_title_label: Label
var _header_accent_bar: ColorRect
var _role_desc_label: Label
var _base_stats_label: Label
var _cloud_status_label: Label
var _upload_button: Button
var _deploy_button: Button

var _avatar_buttons: Dictionary = {}
var _weight_sliders: Dictionary = {}
var _weight_value_labels: Dictionary = {}
var _retreat_slider: HSlider
var _retreat_value_label: Label
var _retreat_desc_label: Label


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS

	_build_ui()
	_load_initial_config()
	_connect_firebase_bridge()
	_refresh_ui_from_config()
	_set_dock_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_TAB:
			var should_open: bool = not _modal_backdrop.visible
			_set_dock_open(should_open)
			if get_viewport() != null:
				get_viewport().set_input_as_handled()


func _get_data_loader() -> Node:
	return get_node_or_null("/root/DataLoader")


func _get_telemetry_bus() -> Node:
	return get_node_or_null("/root/TelemetryBus")


func _get_firebase_bridge() -> Node:
	return get_node_or_null("/root/FirebaseBridge")


func _get_firebase_manager() -> Node:
	return get_node_or_null("/root/FirebaseManager")


func _get_active_avatar_color() -> Color:
	var col_var: Variant = AVATAR_COLORS.get(_selected_avatar_id, Color("#00F0FF"))
	if col_var is Color:
		return col_var as Color
	return Color("#00F0FF")


func _load_initial_config(avatar_id: String = "") -> void:
	var local_save_data: Dictionary = LOCAL_SAVE_MANAGER.load_game_data()
	var target_avatar_id: String = avatar_id.strip_edges().to_lower()
	if target_avatar_id.is_empty():
		target_avatar_id = str(local_save_data.get("selected_archetype", "architect")).strip_edges().to_lower()
	if not AVATAR_IDS.has(target_avatar_id):
		target_avatar_id = "architect"

	var loader: Node = _get_data_loader()
	if loader != null and loader.has_method("get_avatar_config"):
		var loaded_var: Variant = loader.call("get_avatar_config", target_avatar_id)
		if loaded_var is Dictionary and not (loaded_var as Dictionary).is_empty():
			current_editing_config = (loaded_var as Dictionary).duplicate(true)

	if current_editing_config.is_empty():
		current_editing_config = {
			"id": target_avatar_id,
			"display_name_ar": "المعماري (The Architect)",
			"role_description": "وكيل تحليلي يركز على حساب المسارات الهندسية الدقيقة والسيطرة على عُقد البيانات بأقل استهلاك للطاقة.",
			"base_stats": {
				"max_sync_level": 110.0,
				"base_speed": 65.0,
				"scanner_radius": 550.0,
				"energy_efficiency": 1.25,
				"standby_recovery_seconds": 4.5,
			},
			"priority_weights": {
				"capture_data_node": 0.90,
				"maintain_energy_balance": 0.85,
				"control_prism_mirrors": 0.95,
				"disrupt_opponent": 0.25,
				"evade_crowded_zones": 0.80,
			},
			"tactical_thresholds": {
				"critical_sync_retreat_pct": 35.0,
				"safe_sync_resume_pct": 85.0,
				"min_opponent_safe_distance": 180.0,
			},
		}

	if (
		local_save_data.has("custom_weights")
		and local_save_data["custom_weights"] is Dictionary
		and str(local_save_data.get("selected_archetype", "")).strip_edges().to_lower() == target_avatar_id
	):
		current_editing_config["priority_weights"] = (local_save_data["custom_weights"] as Dictionary).duplicate(true)

	if (
		local_save_data.has("tactical_thresholds")
		and local_save_data["tactical_thresholds"] is Dictionary
		and str(local_save_data.get("selected_archetype", "")).strip_edges().to_lower() == target_avatar_id
	):
		var merged_thresholds: Dictionary = (current_editing_config.get("tactical_thresholds", {}) as Dictionary).duplicate(true)
		var saved_thresholds: Dictionary = local_save_data["tactical_thresholds"] as Dictionary
		for t_key: Variant in saved_thresholds.keys():
			merged_thresholds[t_key] = saved_thresholds[t_key]
		current_editing_config["tactical_thresholds"] = merged_thresholds

	_selected_avatar_id = target_avatar_id
	current_editing_config["id"] = _selected_avatar_id
	_update_sliders_from_config()


func _update_sliders_from_config() -> void:
	if _main_panel != null:
		_refresh_ui_from_config()


func _connect_firebase_bridge() -> void:
	var bridge: Node = _get_firebase_bridge()
	if bridge != null and not bridge.is_connected("agent_uploaded", _on_agent_uploaded):
		bridge.connect("agent_uploaded", _on_agent_uploaded)


func _build_ui() -> void:
	var ui_root: Control = Control.new()
	ui_root.name = "DockRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui_root)

	# Persistent top-right quick reopen pill shown while the dock is closed
	_floating_open_button = Button.new()
	_floating_open_button.name = "ReopenTacticalDockButton"
	_floating_open_button.text = "⚙️ تعديل الكود التكتيكي"
	_floating_open_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_floating_open_button.offset_left = -224.0
	_floating_open_button.offset_top = 12.0
	_floating_open_button.offset_right = -16.0
	_floating_open_button.offset_bottom = 48.0
	_floating_open_button.add_theme_font_size_override("font_size", 13)
	_floating_open_button.pressed.connect(func() -> void: _set_dock_open(true))
	ui_root.add_child(_floating_open_button)

	# Translucent backdrop that blocks arena clicks while lab is open
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.name = "LabBackdrop"
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = BACKDROP_COLOR
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(_modal_backdrop)

	var center_box: CenterContainer = CenterContainer.new()
	center_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_modal_backdrop.add_child(center_box)

	_main_panel = PanelContainer.new()
	_main_panel.name = "EngineeringLabPanel"
	_main_panel.custom_minimum_size = Vector2(780.0, 560.0)
	_main_panel.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BG_COLOR, Color("#00F0FF"), 16, 2))
	center_box.add_child(_main_panel)

	var outer_margin: MarginContainer = MarginContainer.new()
	outer_margin.add_theme_constant_override("margin_left", 22)
	outer_margin.add_theme_constant_override("margin_right", 22)
	outer_margin.add_theme_constant_override("margin_top", 18)
	outer_margin.add_theme_constant_override("margin_bottom", 18)
	_main_panel.add_child(outer_margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	outer_margin.add_child(root_vbox)

	_build_header_section(root_vbox)
	_build_avatar_selector_section(root_vbox)
	_build_weights_section(root_vbox)
	_build_threshold_section(root_vbox)
	_build_footer_actions(root_vbox)


func _build_header_section(parent_vbox: VBoxContainer) -> void:
	var header_box: VBoxContainer = VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 4)
	parent_vbox.add_child(header_box)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	header_box.add_child(top_row)

	_header_title_label = Label.new()
	_header_title_label.text = "مختبر برمجة الوكيل الذكي  //  AI TACTICAL TUNING LAB"
	_header_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title_label.add_theme_font_size_override("font_size", 19)
	_header_title_label.add_theme_color_override("font_color", Color.WHITE)
	top_row.add_child(_header_title_label)

	var hotkey_hint: Label = Label.new()
	hotkey_hint.text = "[Tab] فتح/إغلاق"
	hotkey_hint.add_theme_font_size_override("font_size", 12)
	hotkey_hint.add_theme_color_override("font_color", Color(0.65, 0.78, 0.92))
	top_row.add_child(hotkey_hint)

	_header_accent_bar = ColorRect.new()
	_header_accent_bar.custom_minimum_size = Vector2(0.0, 3.0)
	_header_accent_bar.color = Color("#00F0FF")
	header_box.add_child(_header_accent_bar)


func _build_avatar_selector_section(parent_vbox: VBoxContainer) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_style(CARD_BG_COLOR, Color(0.22, 0.30, 0.45, 0.8), 16, 1))
	parent_vbox.add_child(card)

	var card_margin: MarginContainer = MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", 14)
	card_margin.add_theme_constant_override("margin_right", 14)
	card_margin.add_theme_constant_override("margin_top", 10)
	card_margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(card_margin)

	var card_vbox: VBoxContainer = VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 8)
	card_margin.add_child(card_vbox)

	var section_title: Label = Label.new()
	section_title.text = "1. اختيار شخصية الأڤاتار (Avatar Archetype Selector)"
	section_title.add_theme_font_size_override("font_size", 13)
	section_title.add_theme_color_override("font_color", Color(0.75, 0.87, 1.0))
	card_vbox.add_child(section_title)

	var selector_hbox: HBoxContainer = HBoxContainer.new()
	selector_hbox.add_theme_constant_override("separation", 10)
	card_vbox.add_child(selector_hbox)

	for avatar_id: String in AVATAR_IDS:
		var btn: Button = Button.new()
		btn.text = str(AVATAR_BUTTON_TITLES.get(avatar_id, avatar_id.to_upper()))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 36.0)
		btn.add_theme_font_size_override("font_size", 13)
		btn.pressed.connect(func() -> void: _on_avatar_selected(avatar_id))
		selector_hbox.add_child(btn)
		_avatar_buttons[avatar_id] = btn

	_role_desc_label = Label.new()
	_role_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_role_desc_label.add_theme_font_size_override("font_size", 12)
	_role_desc_label.add_theme_color_override("font_color", Color(0.88, 0.93, 1.0))
	card_vbox.add_child(_role_desc_label)

	_base_stats_label = Label.new()
	_base_stats_label.add_theme_font_size_override("font_size", 12)
	_base_stats_label.add_theme_color_override("font_color", Color("#00F0FF"))
	card_vbox.add_child(_base_stats_label)


func _build_weights_section(parent_vbox: VBoxContainer) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_style(CARD_BG_COLOR, Color(0.22, 0.30, 0.45, 0.8), 16, 1))
	parent_vbox.add_child(card)

	var card_margin: MarginContainer = MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", 14)
	card_margin.add_theme_constant_override("margin_right", 14)
	card_margin.add_theme_constant_override("margin_top", 10)
	card_margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(card_margin)

	var card_vbox: VBoxContainer = VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 8)
	card_margin.add_child(card_vbox)

	var section_title: Label = Label.new()
	section_title.text = "2. برمجة أوزان الأولويات (Priority Weights)"
	section_title.add_theme_font_size_override("font_size", 13)
	section_title.add_theme_color_override("font_color", Color(0.75, 0.87, 1.0))
	card_vbox.add_child(section_title)

	for weight_def: Dictionary in WEIGHT_DEFS:
		var weight_key: String = str(weight_def.get("key", ""))
		var weight_label_text: String = str(weight_def.get("label", weight_key))

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card_vbox.add_child(row)

		var name_lbl: Label = Label.new()
		name_lbl.text = weight_label_text
		name_lbl.custom_minimum_size = Vector2(315.0, 0.0)
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
		row.add_child(name_lbl)

		var slider: HSlider = HSlider.new()
		slider.min_value = 0.05
		slider.max_value = 1.0
		slider.step = 0.05
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(260.0, 22.0)
		slider.value_changed.connect(
			func(new_val: float) -> void:
				_on_weight_slider_changed(weight_key, new_val)
		)
		row.add_child(slider)

		var val_lbl: Label = Label.new()
		val_lbl.custom_minimum_size = Vector2(56.0, 0.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.add_theme_font_size_override("font_size", 13)
		val_lbl.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(val_lbl)

		_weight_sliders[weight_key] = slider
		_weight_value_labels[weight_key] = val_lbl


func _build_threshold_section(parent_vbox: VBoxContainer) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_style(CARD_BG_COLOR, Color(0.22, 0.30, 0.45, 0.8), 16, 1))
	parent_vbox.add_child(card)

	var card_margin: MarginContainer = MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", 14)
	card_margin.add_theme_constant_override("margin_right", 14)
	card_margin.add_theme_constant_override("margin_top", 10)
	card_margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(card_margin)

	var card_vbox: VBoxContainer = VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 6)
	card_margin.add_child(card_vbox)

	var section_title: Label = Label.new()
	section_title.text = "3. عتبة التراجع للشحن (Tactical Retreat Threshold)"
	section_title.add_theme_font_size_override("font_size", 13)
	section_title.add_theme_color_override("font_color", Color(0.75, 0.87, 1.0))
	card_vbox.add_child(section_title)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card_vbox.add_child(row)

	_retreat_desc_label = Label.new()
	_retreat_desc_label.custom_minimum_size = Vector2(360.0, 0.0)
	_retreat_desc_label.add_theme_font_size_override("font_size", 12)
	_retreat_desc_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	row.add_child(_retreat_desc_label)

	_retreat_slider = HSlider.new()
	_retreat_slider.min_value = 15.0
	_retreat_slider.max_value = 60.0
	_retreat_slider.step = 1.0
	_retreat_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_retreat_slider.custom_minimum_size = Vector2(220.0, 22.0)
	_retreat_slider.value_changed.connect(_on_retreat_slider_changed)
	row.add_child(_retreat_slider)

	_retreat_value_label = Label.new()
	_retreat_value_label.custom_minimum_size = Vector2(56.0, 0.0)
	_retreat_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_retreat_value_label.add_theme_font_size_override("font_size", 13)
	_retreat_value_label.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(_retreat_value_label)


func _build_footer_actions(parent_vbox: VBoxContainer) -> void:
	_cloud_status_label = Label.new()
	_cloud_status_label.text = "الحالة: عدّل القيم واضغط اعتماد لتطبيق العقيدة على وكيلك."
	_cloud_status_label.add_theme_font_size_override("font_size", 12)
	_cloud_status_label.add_theme_color_override("font_color", Color(0.68, 0.85, 0.98))
	parent_vbox.add_child(_cloud_status_label)

	var buttons_row: HBoxContainer = HBoxContainer.new()
	buttons_row.add_theme_constant_override("separation", 12)
	parent_vbox.add_child(buttons_row)

	_upload_button = Button.new()
	_upload_button.text = "☁️ رفع الوكيل للسحابة (Sync to Firebase)"
	_upload_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upload_button.custom_minimum_size = Vector2(0.0, 42.0)
	_upload_button.add_theme_font_size_override("font_size", 13)
	_upload_button.pressed.connect(_on_upload_to_cloud_pressed)
	buttons_row.add_child(_upload_button)

	_deploy_button = Button.new()
	_deploy_button.text = "🚀 اعتماد الكود والانطلاق للحلبة (Deploy AI Agent)"
	_deploy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deploy_button.custom_minimum_size = Vector2(0.0, 42.0)
	_deploy_button.add_theme_font_size_override("font_size", 14)
	_deploy_button.pressed.connect(_on_deploy_pressed)
	buttons_row.add_child(_deploy_button)


func _on_avatar_selected(avatar_id: String) -> void:
	_selected_avatar_id = avatar_id
	var loader: Node = _get_data_loader()
	if loader != null and loader.has_method("get_avatar_config"):
		var preset_var: Variant = loader.call("get_avatar_config", avatar_id)
		if preset_var is Dictionary and not (preset_var as Dictionary).is_empty():
			current_editing_config = (preset_var as Dictionary).duplicate(true)
	current_editing_config["id"] = avatar_id
	_refresh_ui_from_config()
	_cloud_status_label.text = "تم تحميل القالب الافتراضي لشخصية: %s" % str(AVATAR_BUTTON_TITLES.get(avatar_id, avatar_id))


func _on_weight_slider_changed(weight_key: String, new_value: float) -> void:
	if _syncing_ui:
		return
	var weights_dict: Dictionary = _ensure_nested_dict("priority_weights")
	weights_dict[weight_key] = snappedf(new_value, 0.05)
	current_editing_config["priority_weights"] = weights_dict

	var lbl_var: Variant = _weight_value_labels.get(weight_key)
	if lbl_var is Label:
		(lbl_var as Label).text = "%d%%" % roundi(new_value * 100.0)


func _on_retreat_slider_changed(new_value: float) -> void:
	if _syncing_ui:
		return
	var thresholds_dict: Dictionary = _ensure_nested_dict("tactical_thresholds")
	var clamped_pct: float = clampf(new_value, 15.0, 60.0)
	thresholds_dict["critical_sync_retreat_pct"] = clamped_pct
	current_editing_config["tactical_thresholds"] = thresholds_dict
	_update_retreat_labels(clamped_pct)


func _ensure_nested_dict(key: String) -> Dictionary:
	var existing: Variant = current_editing_config.get(key)
	if existing is Dictionary:
		return (existing as Dictionary)
	var created: Dictionary = {}
	current_editing_config[key] = created
	return created


func _refresh_ui_from_config() -> void:
	_syncing_ui = true
	var accent_color: Color = _get_active_avatar_color()

	_main_panel.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BG_COLOR, accent_color, 16, 2))
	_header_accent_bar.color = accent_color
	_base_stats_label.add_theme_color_override("font_color", accent_color)
	_floating_open_button.add_theme_stylebox_override(
		"normal",
		_make_panel_style(Color(0.05, 0.08, 0.16, 0.92), accent_color, 12, 1)
	)
	_floating_open_button.add_theme_stylebox_override(
		"hover",
		_make_panel_style(Color(0.08, 0.14, 0.26, 0.98), accent_color, 12, 2)
	)

	# Update avatar selection buttons
	for avatar_id: String in AVATAR_IDS:
		var btn_var: Variant = _avatar_buttons.get(avatar_id)
		if not (btn_var is Button):
			continue
		var btn: Button = btn_var as Button
		var btn_color: Color = AVATAR_COLORS.get(avatar_id, accent_color) as Color
		var is_selected: bool = avatar_id == _selected_avatar_id
		var fill_color: Color = Color(btn_color.r, btn_color.g, btn_color.b, 0.24) if is_selected else Color(0.08, 0.11, 0.19, 0.95)
		var border_color: Color = btn_color if is_selected else Color(0.28, 0.36, 0.50, 0.7)
		var border_width: int = 2 if is_selected else 1
		btn.add_theme_stylebox_override("normal", _make_panel_style(fill_color, border_color, 12, border_width))
		btn.add_theme_stylebox_override("hover", _make_panel_style(Color(btn_color.r, btn_color.g, btn_color.b, 0.32), btn_color, 12, 2))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(btn_color.r, btn_color.g, btn_color.b, 0.38), btn_color, 12, 2))
		btn.add_theme_color_override("font_color", Color.WHITE if is_selected else Color(0.78, 0.85, 0.96))

	# Description & Base Stats
	_role_desc_label.text = str(current_editing_config.get("role_description", ""))
	var stats_dict: Dictionary = current_editing_config.get("base_stats", {}) as Dictionary
	var spd: float = float(stats_dict.get("base_speed", 260.0))
	var max_s: float = float(stats_dict.get("max_sync_level", 100.0))
	var scan: float = float(stats_dict.get("scanner_radius", 500.0))
	var eff: float = float(stats_dict.get("energy_efficiency", 1.0))
	_base_stats_label.text = (
		"القدرات الأساسية: السرعة %.0f | أقصى مزامنة %.0f | مدى المسح %.0f | كفاءة الطاقة %.2fx"
		% [spd, max_s, scan, eff]
	)

	# Priority Weight Sliders
	var weights_dict: Dictionary = current_editing_config.get("priority_weights", {}) as Dictionary
	for weight_def: Dictionary in WEIGHT_DEFS:
		var weight_key: String = str(weight_def.get("key", ""))
		var val: float = clampf(float(weights_dict.get(weight_key, 0.5)), 0.05, 1.0)
		var slider_var: Variant = _weight_sliders.get(weight_key)
		if slider_var is HSlider:
			var slider: HSlider = slider_var as HSlider
			slider.value = val
			_apply_slider_theme(slider, accent_color)
		var lbl_var: Variant = _weight_value_labels.get(weight_key)
		if lbl_var is Label:
			(lbl_var as Label).text = "%d%%" % roundi(val * 100.0)

	# Tactical Threshold Slider
	var thresholds_dict: Dictionary = current_editing_config.get("tactical_thresholds", {}) as Dictionary
	var retreat_pct: float = clampf(float(thresholds_dict.get("critical_sync_retreat_pct", 35.0)), 15.0, 60.0)
	_retreat_slider.value = retreat_pct
	_apply_slider_theme(_retreat_slider, accent_color)
	_update_retreat_labels(retreat_pct)

	# Action buttons styling
	_upload_button.add_theme_stylebox_override(
		"normal",
		_make_panel_style(Color(0.09, 0.14, 0.25, 0.96), Color(0.45, 0.72, 1.0, 0.85), 12, 1)
	)
	_upload_button.add_theme_stylebox_override(
		"hover",
		_make_panel_style(Color(0.14, 0.22, 0.38, 1.0), Color("#00F0FF"), 12, 2)
	)
	_deploy_button.add_theme_stylebox_override(
		"normal",
		_make_panel_style(Color(accent_color.r * 0.26, accent_color.g * 0.26, accent_color.b * 0.26, 0.96), accent_color, 12, 2)
	)
	_deploy_button.add_theme_stylebox_override(
		"hover",
		_make_panel_style(Color(accent_color.r * 0.38, accent_color.g * 0.38, accent_color.b * 0.38, 1.0), accent_color, 12, 2)
	)
	_syncing_ui = false


func _update_retreat_labels(retreat_pct: float) -> void:
	var pct_int: int = roundi(retreat_pct)
	_retreat_desc_label.text = "الانسحاب لإعادة الشحن عندما تنخفض المزامنة تحت: %d%%" % pct_int
	_retreat_value_label.text = "%d%%" % pct_int


func _on_upload_to_cloud_pressed() -> void:
	_gather_slider_values_into_config()
	var bridge: Node = _get_firebase_bridge()
	if bridge == null:
		_persist_pending_local_sync()
		_cloud_status_label.text = "⚠️ FirebaseBridge غير متاح — تم الحفظ محلياً للمزامنة لاحقاً."
		return

	var player_id: String = "architect_local_01"
	var firebase: Node = _get_firebase_manager()
	if firebase != null:
		var uid_str: String = str(firebase.get("user_id")).strip_edges()
		if not uid_str.is_empty():
			player_id = uid_str

	_upload_button.disabled = true
	_cloud_status_label.text = "⏳ جاري رفع عقيدة الوكيل (%s) إلى سحابة Firebase..." % _selected_avatar_id
	bridge.call("upload_player_agent", player_id, current_editing_config.duplicate(true))


func _on_agent_uploaded(success: bool) -> void:
	if _upload_button != null:
		_upload_button.disabled = false
	if _cloud_status_label == null:
		return
	if success:
		var save_data: Dictionary = LOCAL_SAVE_MANAGER.load_game_data()
		save_data["pending_sync"] = false
		LOCAL_SAVE_MANAGER.save_game_data(save_data)
		_cloud_status_label.text = "✅ تم حفظ ورفع عقيدة الوكيل (%s) إلى سحابة Firebase بنجاح!" % _selected_avatar_id
		_cloud_status_label.add_theme_color_override("font_color", Color("#34E89E"))
	else:
		_persist_pending_local_sync()
		_cloud_status_label.text = "⚠️ تعذر الرفع الآن — تم تعيين pending_sync للمزامنة التلقائية فور عودة الاتصال."
		_cloud_status_label.add_theme_color_override("font_color", Color("#FFD740"))


func _persist_pending_local_sync() -> void:
	_gather_slider_values_into_config()
	var save_data: Dictionary = LOCAL_SAVE_MANAGER.load_game_data()
	save_data["selected_archetype"] = current_editing_config.get("id", "architect")
	save_data["custom_weights"] = (current_editing_config.get("priority_weights", {}) as Dictionary).duplicate(true)
	save_data["tactical_thresholds"] = (current_editing_config.get("tactical_thresholds", {}) as Dictionary).duplicate(true)
	save_data["pending_sync"] = true
	LOCAL_SAVE_MANAGER.save_game_data(save_data)


func _gather_slider_values_into_config() -> void:
	current_editing_config["id"] = _selected_avatar_id

	var weights_dict: Dictionary = _ensure_nested_dict("priority_weights")
	for weight_key_var: Variant in _weight_sliders.keys():
		var weight_key: String = str(weight_key_var)
		var slider_var: Variant = _weight_sliders.get(weight_key)
		if slider_var is HSlider:
			weights_dict[weight_key] = snappedf((slider_var as HSlider).value, 0.05)
	current_editing_config["priority_weights"] = weights_dict

	var thresholds_dict: Dictionary = _ensure_nested_dict("tactical_thresholds")
	if _retreat_slider != null:
		thresholds_dict["critical_sync_retreat_pct"] = clampf(_retreat_slider.value, 15.0, 60.0)
	current_editing_config["tactical_thresholds"] = thresholds_dict


func _on_deploy_button_pressed() -> void:
	_on_deploy_pressed()


func _on_deploy_pressed() -> void:
	_gather_slider_values_into_config()
	var deployed_copy: Dictionary = current_editing_config.duplicate(true)
	deployed_copy["id"] = _selected_avatar_id

	var loader: Node = _get_data_loader()
	if loader != null and loader.has_method("save_custom_player_config"):
		# Save locally and flag pending_sync = true via DataLoader._sync_config_to_local_save()
		loader.call("save_custom_player_config", deployed_copy)
	else:
		_persist_pending_local_sync()
		if loader != null:
			loader.set("active_player_config", deployed_copy.duplicate(true))

	var bus: Node = _get_telemetry_bus()
	if bus != null:
		bus.emit_signal("player_agent_deployed", deployed_copy)

	_set_dock_open(false)
	_start_match_manager_if_needed()


func open_dock() -> void:
	_load_initial_config()
	_refresh_ui_from_config()
	_set_dock_open(true)


func _set_dock_open(should_open: bool) -> void:
	visible = should_open
	if _modal_backdrop != null:
		_modal_backdrop.visible = should_open
	if _floating_open_button != null:
		_floating_open_button.visible = false

	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = should_open


func _start_match_manager_if_needed() -> void:
	var should_start: bool = not _has_deployed_once
	_has_deployed_once = true

	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	var managers: Array[Node] = tree.root.find_children("*", "MatchManager", true, false)
	for node: Node in managers:
		if node is MatchManager:
			var manager: MatchManager = node as MatchManager
			if should_start or not manager.is_match_running:
				manager.start_match()
			return


func _apply_slider_theme(slider: HSlider, accent_color: Color) -> void:
	var track_bg: StyleBoxFlat = StyleBoxFlat.new()
	track_bg.bg_color = Color(0.14, 0.19, 0.30, 1.0)
	track_bg.corner_radius_top_left = 4
	track_bg.corner_radius_top_right = 4
	track_bg.corner_radius_bottom_left = 4
	track_bg.corner_radius_bottom_right = 4
	track_bg.content_margin_top = 4.0
	track_bg.content_margin_bottom = 4.0
	slider.add_theme_stylebox_override("slider", track_bg)

	var fill_bg: StyleBoxFlat = StyleBoxFlat.new()
	fill_bg.bg_color = accent_color
	fill_bg.corner_radius_top_left = 4
	fill_bg.corner_radius_top_right = 4
	fill_bg.corner_radius_bottom_left = 4
	fill_bg.corner_radius_bottom_right = 4
	fill_bg.content_margin_top = 4.0
	fill_bg.content_margin_bottom = 4.0
	slider.add_theme_stylebox_override("grabber_area", fill_bg)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_bg)


func _make_panel_style(bg_color: Color, border_color: Color, radius: int = 16, border_width: int = 2) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = border_width
	style.border_width_right = border_width
	style.border_width_top = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style
