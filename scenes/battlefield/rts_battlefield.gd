class_name RTSBattlefield
extends Node2D

## ساحة المعركة الاستراتيجية الإيزومترية — DEUS EX CODE (GDD v1.0 | Phase 1 & 2).
## تجمع الخريطة الإيزومترية، الكاميرا، وحدات DEUS (مع فصل KineticUnit / AvatarBrain)،
## ونظام التحديد وأوامر الحركة ومجموعات الوحدات مع واجهة HUD نظيفة.

const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const RTS_CAMERA_SCRIPT := preload("res://scripts/managers/rts_camera.gd")
const SELECTION_MGR_SCRIPT := preload("res://scripts/managers/rts_selection_manager.gd")
const KINETIC_UNIT_SCRIPT := preload("res://scripts/units/rts_kinetic_unit.gd")
const AVATAR_BRAIN_SCRIPT := preload("res://scripts/ai/rts_avatar_brain.gd")
const RADAR_SCRIPT := preload("res://scripts/managers/rts_radar_system.gd")

const DEUS_FACTION_RES := preload("res://data/factions/deus_faction.tres")
const UNIT_RECON_RES := preload("res://data/units/deus_recon_drone.tres")
const UNIT_BOT_RES := preload("res://data/units/deus_combat_bot.tres")
const UNIT_TANK_RES := preload("res://data/units/deus_medium_tank.tres")

var iso_map: Node2D = null
var rts_camera: Camera2D = null
var units_layer: Node2D = null
var selection_manager: Node2D = null

var _hud_layer: CanvasLayer = null
var _selection_label: Label = null
var _order_label: Label = null
var _group_buttons: Dictionary = {}


func _ready() -> void:
	_setup_world()
	_spawn_deus_starter_squad()
	_setup_selection_manager()
	_build_rts_hud()
	# تحديد التشكيلة المبدئية في المجموعة 1 ليسهل على اللاعب التجربة فورًا
	var starter: Array[Node2D] = []
	for child: Node in units_layer.get_children():
		if child is Node2D:
			starter.append(child as Node2D)
	if not starter.is_empty():
		selection_manager.call("select_units", starter)
		selection_manager.call("assign_control_group", 1)


func _setup_world() -> void:
	iso_map = ISO_MAP_SCRIPT.new() as Node2D
	iso_map.name = "RTSIsoMap"
	add_child(iso_map)

	units_layer = Node2D.new()
	units_layer.name = "UnitsLayer"
	units_layer.y_sort_enabled = true
	add_child(units_layer)

	rts_camera = RTS_CAMERA_SCRIPT.new() as Camera2D
	rts_camera.name = "RTSCamera"
	add_child(rts_camera)

	var bounds: Rect2 = iso_map.call("get_map_world_bounds")
	var hq_pos: Vector2 = iso_map.call("get_deus_hq_world_pos")
	rts_camera.call("configure_bounds", bounds, hq_pos)


func _spawn_deus_starter_squad() -> void:
	var spawn_specs: Array[Dictionary] = [
		{"res": UNIT_RECON_RES, "cell": Vector2i(3, 4), "name": "DEUS_Recon_01"},
		{"res": UNIT_RECON_RES, "cell": Vector2i(5, 3), "name": "DEUS_Recon_02"},
		{"res": UNIT_BOT_RES, "cell": Vector2i(4, 5), "name": "DEUS_Bot_01"},
		{"res": UNIT_BOT_RES, "cell": Vector2i(5, 5), "name": "DEUS_Bot_02"},
		{"res": UNIT_TANK_RES, "cell": Vector2i(4, 3), "name": "DEUS_Tank_01"},
	]

	for spec: Dictionary in spawn_specs:
		var unit: CharacterBody2D = KINETIC_UNIT_SCRIPT.new() as CharacterBody2D
		unit.name = str(spec["name"])
		unit.set("unit_data", spec["res"])
		unit.position = iso_map.call("cell_to_world", spec["cell"])

		var brain: Node = AVATAR_BRAIN_SCRIPT.new()
		brain.name = "RTSAvatarBrain"
		unit.add_child(brain)
		units_layer.add_child(unit)


func _setup_selection_manager() -> void:
	selection_manager = SELECTION_MGR_SCRIPT.new() as Node2D
	selection_manager.name = "RTSSelectionManager"
	selection_manager.set("iso_map", iso_map)
	selection_manager.set("units_container", units_layer)
	selection_manager.connect("selection_updated", _on_selection_updated)
	selection_manager.connect("control_groups_updated", _on_control_groups_updated)
	selection_manager.connect("move_order_issued", _on_move_order_issued)
	add_child(selection_manager)


func _build_rts_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "RTSHudLayer"
	_hud_layer.layer = 15
	add_child(_hud_layer)

	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.04, 0.08, 0.16, 0.90)
	panel_style.border_color = Color("#00D4FF")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 14.0
	panel_style.content_margin_right = 14.0
	panel_style.content_margin_top = 8.0
	panel_style.content_margin_bottom = 8.0

	# الشريط العلوي: الفصيل + المهمة + الموارد
	var top_bar := PanelContainer.new()
	top_bar.name = "TopResourceBar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 12.0
	top_bar.offset_top = 10.0
	top_bar.offset_right = -12.0
	top_bar.offset_bottom = 58.0
	top_bar.add_theme_stylebox_override("panel", panel_style)
	root.add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 18)
	top_bar.add_child(top_hbox)

	var title_lbl := Label.new()
	title_lbl.text = "DEUS EX CODE — SYSTEM REBOOT (المرحلة 1 & 2)"
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", Color("#00D4FF"))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(title_lbl)

	var energy_val: int = int(DEUS_FACTION_RES.get("starting_energy"))
	var alloys_val: int = int(DEUS_FACTION_RES.get("starting_alloys"))
	var res_lbl := Label.new()
	res_lbl.name = "ResourceSummaryLabel"
	res_lbl.text = "⚡ ENERGY: %d   |   🔩 ALLOYS: %d   |   💾 DATA: 0   |   💠 CORE: 0" % [energy_val, alloys_val]
	res_lbl.add_theme_font_size_override("font_size", 13)
	res_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	top_hbox.add_child(res_lbl)

	# الشريط السفلي: حالة التحديد + مجموعات الوحدات 1..5 + تعليمات التحكم
	var bottom_bar := PanelContainer.new()
	bottom_bar.name = "BottomCommandBar"
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.offset_left = 12.0
	bottom_bar.offset_top = -98.0
	bottom_bar.offset_right = -12.0
	bottom_bar.offset_bottom = -12.0
	bottom_bar.add_theme_stylebox_override("panel", panel_style)
	root.add_child(bottom_bar)

	var bottom_vbox := VBoxContainer.new()
	bottom_vbox.add_theme_constant_override("separation", 6)
	bottom_bar.add_child(bottom_vbox)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 12)
	bottom_vbox.add_child(row1)

	_selection_label = Label.new()
	_selection_label.name = "SelectionLabel"
	_selection_label.text = "الوحدات المحددة: 0"
	_selection_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selection_label.add_theme_font_size_override("font_size", 13)
	_selection_label.add_theme_color_override("font_color", Color("#00FFA3"))
	row1.add_child(_selection_label)

	_order_label = Label.new()
	_order_label.name = "OrderStatusLabel"
	_order_label.text = "جاهز لتلقي أوامر الحركة (كليك يمين)"
	_order_label.add_theme_font_size_override("font_size", 12)
	_order_label.add_theme_color_override("font_color", Color("#94A3B8"))
	row1.add_child(_order_label)

	var groups_box := HBoxContainer.new()
	groups_box.add_theme_constant_override("separation", 6)
	row1.add_child(groups_box)

	for gid: int in range(1, 6):
		var gb := Button.new()
		gb.name = "GroupBtn_%d" % gid
		gb.text = "[%d] (0)" % gid
		gb.focus_mode = Control.FOCUS_NONE
		gb.custom_minimum_size = Vector2(68.0, 28.0)
		gb.pressed.connect(_on_group_button_pressed.bind(gid))
		groups_box.add_child(gb)
		_group_buttons[gid] = gb

	var controls_lbl := Label.new()
	controls_lbl.text = (
		"WASD/الأسهم: تحريك الكاميرا | عجلة الماوس: تقريب | نقر/سحب يسار: تحديد (+Shift)"
		+ " | كليك يمين: تحريك بتشكيل | Ctrl+1..5: حفظ مجموعة | 1..5: استدعاء | X: إيقاف | Home: القاعدة"
	)
	controls_lbl.add_theme_font_size_override("font_size", 11)
	controls_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	bottom_vbox.add_child(controls_lbl)

	RADAR_SCRIPT.mount_collapsible_radar(root, top_hbox, iso_map, units_layer, null, rts_camera, selection_manager, null, "top_right", 64.0, false)


func _on_group_button_pressed(group_id: int) -> void:
	if selection_manager != null:
		selection_manager.call("select_control_group", group_id)


func _on_selection_updated(units: Array[Node2D]) -> void:
	if _selection_label == null:
		return
	if units.is_empty():
		_selection_label.text = "الوحدات المحددة: 0"
		return
	var names: Array[String] = []
	for u: Node2D in units:
		if is_instance_valid(u) and u.has_method("get_display_name_ar"):
			names.append(str(u.call("get_display_name_ar")))
	_selection_label.text = "المحدد (%d): %s" % [units.size(), "، ".join(names.slice(0, 4))]


func _on_control_groups_updated(summary: Dictionary) -> void:
	for gid: int in range(1, 6):
		var btn: Button = _group_buttons.get(gid) as Button
		if btn != null:
			var count: int = int(summary.get(gid, 0))
			btn.text = "[%d] (%d)" % [gid, count]


func _on_move_order_issued(world_target: Vector2, unit_count: int) -> void:
	if _order_label != null and iso_map != null:
		var cell: Vector2i = iso_map.call("world_to_cell", world_target)
		_order_label.text = "أمر حركة لـ %d وحدات -> الخلية (%d, %d)" % [unit_count, cell.x, cell.y]
