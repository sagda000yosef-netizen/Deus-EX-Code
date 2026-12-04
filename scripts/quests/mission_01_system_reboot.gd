class_name Mission01SystemReboot
extends Node2D

## المهمة الأولى من الحملة (GDD v1.0 | الفصل الأول: THE AWAKENING — SYSTEM REBOOT).
## تجمع الخريطة الإيزومترية، الكاميرا، الاقتصاد (ENERGY/ALLOYS)، بناء القاعدة (المباني الثلاثة بأصولها الشفافة)،
## إنتاج وحدات DEUS (بأصولها الشفافة)، والاشتباك مع دورية ARES مع مسار أهداف كامل وشاشة إتمام المهمة.

signal objective_updated(obj_index: int, completed: bool)
signal mission_completed()

const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const RTS_CAMERA_SCRIPT := preload("res://scripts/managers/rts_camera.gd")
const SELECTION_MGR_SCRIPT := preload("res://scripts/managers/rts_selection_manager.gd")
const ECONOMY_SCRIPT := preload("res://scripts/economy/rts_economy_manager.gd")
const BUILDING_MGR_SCRIPT := preload("res://scripts/managers/rts_building_manager.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")
const CONTEXT_MENU_SCRIPT := preload("res://ui/hud/rts_building_context_menu.gd")
const HERO_BRIDGE_SCRIPT := preload("res://scripts/managers/rts_hero_stage_bridge.gd")
const REACTIVE_BG_SCRIPT := preload("res://scripts/managers/rts_reactive_backdrop.gd")
const AUDIO_DECK_SCRIPT := preload("res://scripts/managers/rts_audio_deck.gd")
const PROTOCOL_SCRIPT := preload("res://scripts/managers/rts_faction_protocol.gd")
const OFFSCREEN_SCRIPT := preload("res://scripts/managers/rts_offscreen_indicators.gd")
const ONBOARDING_SCRIPT := preload("res://scripts/managers/rts_mission1_onboarding.gd")
const PAUSE_MENU_SCRIPT := preload("res://ui/hud/rts_pause_menu.gd")
const SQUAD_BAR_SCRIPT := preload("res://ui/hud/rts_squad_command_bar.gd")
const RADAR_SCRIPT := preload("res://scripts/managers/rts_radar_system.gd")
const DEBRIEF_SCRIPT := preload("res://ui/hud/rts_mission_debrief.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")

const BLD_CC_RES := preload("res://data/buildings/deus_command_center.tres")
const BLD_PP_RES := preload("res://data/buildings/deus_power_plant.tres")
const BLD_UF_RES := preload("res://data/buildings/deus_unit_factory.tres")

const UNIT_RECON_RES := preload("res://data/units/deus_recon_drone.tres")
const UNIT_BOT_RES := preload("res://data/units/deus_combat_bot.tres")
const UNIT_TANK_RES := preload("res://data/units/deus_medium_tank.tres")
const UNIT_ARES_RES := preload("res://data/units/ares_assault_bot.tres")

const SPRITE_RECON: String = "res://assets/processed/deus/units/deus_recon_drone.png"
const SPRITE_BOT: String = "res://assets/processed/deus/units/deus_combat_bot.png"
const SPRITE_TANK: String = "res://assets/processed/deus/vehicles/deus_medium_tank.png"
const SPRITE_ARES_BOT: String = "res://assets/processed/ares/units/ares_assault_bot.png"
const SPRITE_ARES_MECH: String = "res://assets/processed/ares/units/ares_heavy_mech.png"
const MISSION_02_SCENE_PATH: String = "res://scenes/battlefield/mission_02_lost_signal.tscn"

var iso_map: Node2D = null
var rts_camera: Camera2D = null
var economy: Node = null
var buildings_layer: Node2D = null
var units_layer: Node2D = null
var building_manager: Node2D = null
var selection_manager: Node2D = null
var offscreen_indicators: Control = null
var onboarding: Node2D = null
var pause_menu: CanvasLayer = null
var squad_bar: PanelContainer = null
var radar_widget: Control = null
var mission_debrief: Node = null

var obj1_power_built: bool = false
var obj2_factory_and_unit: bool = false
var obj3_ares_neutralized: bool = false
var is_mission_complete: bool = false
var produced_unit_count: int = 0

var _ares_units: Array[Node2D] = []
var _hud_layer: CanvasLayer = null
var _res_label: Label = null
var _obj_panel: PanelContainer = null
var _obj1_lbl: Label = null
var _obj2_lbl: Label = null
var _obj3_lbl: Label = null
var _victory_panel: PanelContainer = null
var _building_context_menu: Control = null
var _build_menu_panel: PanelContainer = null
var _notif_menu_panel: PanelContainer = null
var _notif_vbox: VBoxContainer = null
var _notif_btn: Button = null
var _unread_notifs: int = 0
var _notifications: Array[String] = []


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_TAB:
			if _obj_panel != null:
				_obj_panel.visible = not _obj_panel.visible


func _ready() -> void:
	_setup_core_systems()
	_spawn_initial_base_and_forces()
	_build_mission_hud()
	_refresh_objectives_ui()


func _setup_core_systems() -> void:
	iso_map = ISO_MAP_SCRIPT.new() as Node2D
	iso_map.name = "RTSIsoMap"
	iso_map.set("arena_plate_path", "res://assets/environment/terrain/arena_deus_reboot_citadel.png")
	iso_map.set("arena_rim_color", Color("#00D4FF"))
	add_child(iso_map)

	economy = ECONOMY_SCRIPT.new()
	economy.name = "RTSEconomyManager"
	add_child(economy)
	economy.call("setup_initial", 0, 420)
	economy.connect("resources_changed", _on_resources_changed)

	buildings_layer = Node2D.new()
	buildings_layer.name = "BuildingsLayer"
	buildings_layer.y_sort_enabled = true
	add_child(buildings_layer)

	units_layer = Node2D.new()
	units_layer.name = "UnitsLayer"
	units_layer.y_sort_enabled = true
	add_child(units_layer)

	building_manager = BUILDING_MGR_SCRIPT.new() as Node2D
	building_manager.name = "RTSBuildingManager"
	building_manager.set("iso_map", iso_map)
	building_manager.set("economy", economy)
	building_manager.set("buildings_layer", buildings_layer)
	building_manager.set("units_layer", units_layer)
	building_manager.connect("building_placed", _on_building_placed)
	building_manager.connect("unit_produced", _on_unit_produced)
	building_manager.connect("status_message", _on_status_message)
	add_child(building_manager)

	selection_manager = SELECTION_MGR_SCRIPT.new() as Node2D
	selection_manager.name = "RTSSelectionManager"
	selection_manager.set("iso_map", iso_map)
	selection_manager.set("units_container", units_layer)
	selection_manager.connect("selection_updated", _on_selection_updated)
	add_child(selection_manager)

	rts_camera = RTS_CAMERA_SCRIPT.new() as Camera2D
	rts_camera.name = "RTSCamera"
	add_child(rts_camera)
	var bounds: Rect2 = iso_map.call("get_map_world_bounds")
	var hq_pos: Vector2 = iso_map.call("get_deus_hq_world_pos")
	rts_camera.call("configure_bounds", bounds, hq_pos)


func _spawn_initial_base_and_forces() -> void:
	# 1. وضع مركز قيادة DEUS الأساسي
	building_manager.call("place_building", BLD_CC_RES, Vector2i(4, 4), false)

	# 2. فرقة DEUS الافتتاحية
	var deus_specs: Array[Dictionary] = [
		{"res": UNIT_RECON_RES, "sprite": SPRITE_RECON, "cell": Vector2i(7, 5), "name": "DEUS_Recon_01"},
		{"res": UNIT_BOT_RES, "sprite": SPRITE_BOT, "cell": Vector2i(5, 7), "name": "DEUS_Bot_01"},
		{"res": UNIT_TANK_RES, "sprite": SPRITE_TANK, "cell": Vector2i(7, 6), "name": "DEUS_Tank_01"},
	]
	var starter_sel: Array[Node2D] = []
	for sp: Dictionary in deus_specs:
		var u: CharacterBody2D = _spawn_combat_unit(sp["res"], "deus", str(sp["sprite"]), sp["cell"], str(sp["name"]))
		starter_sel.append(u)
	selection_manager.call("select_units", starter_sel)
	selection_manager.call("assign_control_group", 1)

	# 3. دورية ARES المعادية (هدف المهمة الثالث)
	var ares_cells: Array[Vector2i] = [Vector2i(14, 14), Vector2i(15, 15), Vector2i(13, 16)]
	for i: int in range(ares_cells.size()):
		var is_mech: bool = (i == 2)
		var sp_path: String = SPRITE_ARES_MECH if is_mech else SPRITE_ARES_BOT
		var sc: float = 0.165 if is_mech else 0.135
		var off_y: float = -24.0 if is_mech else -22.0
		var enemy: CharacterBody2D = _spawn_combat_unit(
			UNIT_ARES_RES,
			"ares",
			sp_path,
			ares_cells[i],
			"ARES_Patrol_%02d" % (i + 1),
			sc,
			off_y,
			false
		)
		enemy.set("permanent_neutralize_on_zero", true)
		enemy.connect("standby_changed", _on_ares_standby_changed)
		_ares_units.append(enemy)


func _spawn_combat_unit(
	u_res: Resource,
	f_id: String,
	s_path: String,
	cell: Vector2i,
	node_name: String,
	c_scale: float = 0.0,
	off_y: float = -10.0,
	faces_right: bool = true
) -> CharacterBody2D:
	var u: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	u.name = node_name
	u.set("unit_data", u_res)
	u.set("faction_id", f_id)
	u.set("sprite_path", s_path)
	u.set("native_faces_right", faces_right)
	u.set("sprite_offset_y", off_y)
	if c_scale > 0.0:
		u.set("custom_sprite_scale", c_scale)
	u.position = iso_map.call("cell_to_world", cell)

	var brain: Node = COMBAT_BRAIN_SCRIPT.new()
	brain.name = "RTSAvatarBrain"
	u.add_child(brain)
	units_layer.add_child(u)
	return u


func _on_building_placed(building: Node2D, building_id: String, _cell: Vector2i) -> void:
	if building != null and building.has_signal("building_double_clicked"):
		building.connect("building_double_clicked", _on_building_double_clicked)
	if building_id == "deus_power_plant" and not obj1_power_built:
		obj1_power_built = true
		objective_updated.emit(1, true)
	if building_id == "deus_unit_factory":
		_on_status_message("🏭 تم بناء مصنع الوحدات — انقر عليه مرتين (Double-Click) لإنتاج الوحدات القتالية!")
	_refresh_objectives_ui()
	_check_mission_victory()


func _on_building_double_clicked(building: Node2D) -> void:
	_close_dock_menus()
	if _building_context_menu != null:
		_building_context_menu.call("open_for_building", building)


func _on_context_produce_unit(unit_id: String) -> void:
	match unit_id:
		"deus_recon_drone":
			building_manager.call("produce_unit", UNIT_RECON_RES, SPRITE_RECON)
		"deus_combat_bot":
			building_manager.call("produce_unit", UNIT_BOT_RES, SPRITE_BOT)
		"deus_medium_tank":
			building_manager.call("produce_unit", UNIT_TANK_RES, SPRITE_TANK)
		_:
			_on_status_message("هذه الوحدة متاحة في المرحلة 3 (التعدين والاقتصاد).")


func _on_unit_produced(_u: Node2D, _unit_id: String) -> void:
	produced_unit_count += 1
	if bool(building_manager.call("has_building", "deus_unit_factory")) and produced_unit_count >= 1 and not obj2_factory_and_unit:
		obj2_factory_and_unit = true
		objective_updated.emit(2, true)
	_refresh_objectives_ui()
	_check_mission_victory()


func _on_ares_standby_changed(_u: Node2D, _is_standby: bool) -> void:
	var neutralized: int = _count_neutralized_ares()
	if neutralized >= _ares_units.size() and not _ares_units.is_empty() and not obj3_ares_neutralized:
		obj3_ares_neutralized = true
		objective_updated.emit(3, true)
	_refresh_objectives_ui()
	_check_mission_victory()


func _count_neutralized_ares() -> int:
	var c: int = 0
	for e: Node2D in _ares_units:
		if not is_instance_valid(e) or bool(e.get("is_in_standby")):
			c += 1
	return c


func _check_mission_victory() -> void:
	if is_mission_complete:
		return
	if obj1_power_built and obj2_factory_and_unit and obj3_ares_neutralized:
		is_mission_complete = true
		if mission_debrief != null:
			mission_debrief.call("attach_to_victory_panel", _victory_panel)
		if _victory_panel != null:
			_victory_panel.visible = true
		_report_stage_completed()
		mission_completed.emit()


## يسجل إكمال المرحلة في CampaignState (حفظ تلقائي + فتح المرحلة التالية).
func _report_stage_completed() -> void:
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null and cs.has_method("complete_stage"):
		cs.call("complete_stage", "mission_01_system_reboot")


func _build_mission_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "Mission01HUD"
	_hud_layer.layer = 16
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.08, 0.16, 0.74)
	style.border_color = Color(0.0, 0.83, 1.0, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0

	# الشريط العلوي المدمج: عنوان المهمة + الموارد
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 10.0
	top.offset_top = 6.0
	top.offset_right = -10.0
	top.offset_bottom = 42.0
	top.add_theme_stylebox_override("panel", style)
	root.add_child(top)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 8)
	top.add_child(top_hbox)

	var toggle_obj_btn := Button.new()
	toggle_obj_btn.text = "📋 الأهداف [Tab]"
	toggle_obj_btn.focus_mode = Control.FOCUS_NONE
	toggle_obj_btn.add_theme_font_size_override("font_size", 11)
	toggle_obj_btn.pressed.connect(func() -> void:
		if _obj_panel != null:
			_obj_panel.visible = not _obj_panel.visible
	)
	top_hbox.add_child(toggle_obj_btn)

	var t_lbl := Label.new()
	t_lbl.text = "المهمة 1: SYSTEM REBOOT"
	t_lbl.add_theme_font_size_override("font_size", 13)
	t_lbl.add_theme_color_override("font_color", Color("#00D4FF"))
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(t_lbl)

	_res_label = Label.new()
	# القيم الفعلية: مركز القيادة يمنح +40 طاقة (القدرة 40) والمعادن الابتدائية 420
	_res_label.text = "⚡ 0/40 | 🔩 420 | 💾 0"
	_res_label.add_theme_font_size_override("font_size", 12)
	_res_label.add_theme_color_override("font_color", Color("#F8FAFC"))
	top_hbox.add_child(_res_label)

	var top_hub_btn := Button.new()
	top_hub_btn.name = "TopMiningDiplomacyButton"
	top_hub_btn.text = "⛏️ المرحلة 3"
	top_hub_btn.focus_mode = Control.FOCUS_NONE
	top_hub_btn.add_theme_font_size_override("font_size", 11)
	top_hub_btn.pressed.connect(func() -> void:
		var tree: SceneTree = get_tree()
		if tree != null and ResourceLoader.exists("res://scenes/battlefield/deus_mining_diplomacy_hub.tscn"):
			tree.change_scene_to_file("res://scenes/battlefield/deus_mining_diplomacy_hub.tscn")
	)
	top_hbox.add_child(top_hub_btn)

	var top_next_btn := Button.new()
	top_next_btn.name = "TopNextMissionButton"
	top_next_btn.text = "📡 المرحلة 2 ▶"
	top_next_btn.focus_mode = Control.FOCUS_NONE
	top_next_btn.add_theme_font_size_override("font_size", 11)
	top_next_btn.pressed.connect(_go_to_mission_02)
	top_hbox.add_child(top_next_btn)
	FLOW.make_map_button(top_hbox)

	var hero_bridge: Node = HERO_BRIDGE_SCRIPT.new()
	hero_bridge.name = "RTSHeroStageBridge"
	add_child(hero_bridge)
	var hero_ref: Node2D = hero_bridge.call("mount", iso_map, units_layer, rts_camera, Vector2i(5, 5))

	var bg_layer: CanvasLayer = REACTIVE_BG_SCRIPT.new() as CanvasLayer
	bg_layer.name = "RTSReactiveBackdrop"
	bg_layer.set("default_bg_id", "deus_reboot_citadel")
	add_child(bg_layer)
	bg_layer.call("bind_targets", rts_camera, hero_ref)

	var protocol: Node2D = PROTOCOL_SCRIPT.new() as Node2D
	protocol.name = "RTSFactionProtocol"
	add_child(protocol)
	protocol.call("configure", "deus", units_layer, buildings_layer, null, rts_camera)
	protocol.call("mount_ui", top_hbox, root)

	var audio_deck: Node = AUDIO_DECK_SCRIPT.new()
	audio_deck.name = "RTSAudioDeck"
	add_child(audio_deck)
	audio_deck.call("mount_ui", top_hbox, root)
	audio_deck.call("bind_stage_signals", building_manager, selection_manager, null, hero_ref)

	# لوحة أهداف المهمة المدمجة القابلة للطي (أعلى اليسار)
	_obj_panel = PanelContainer.new()
	_obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_obj_panel.offset_left = 8.0
	_obj_panel.offset_top = 48.0
	_obj_panel.offset_right = 280.0
	_obj_panel.offset_bottom = 148.0
	_obj_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_obj_panel)

	var obj_vbox := VBoxContainer.new()
	obj_vbox.add_theme_constant_override("separation", 5)
	_obj_panel.add_child(obj_vbox)

	var obj_title := Label.new()
	obj_title.text = "أهداف المهمة — SYSTEM REBOOT"
	obj_title.add_theme_font_size_override("font_size", 12)
	obj_title.add_theme_color_override("font_color", Color("#38BDF8"))
	obj_vbox.add_child(obj_title)

	_obj1_lbl = Label.new()
	_obj2_lbl = Label.new()
	_obj3_lbl = Label.new()
	for lbl: Label in [_obj1_lbl, _obj2_lbl, _obj3_lbl]:
		lbl.add_theme_font_size_override("font_size", 11)
		obj_vbox.add_child(lbl)

	# قائمة النقر المزدوج بالصور المصغّرة للمنشآت (مصنع الوحدات يعرض صور الوحدات الثلاث)
	_building_context_menu = CONTEXT_MENU_SCRIPT.new() as Control
	_building_context_menu.name = "RTSBuildingContextMenu"
	_building_context_menu.connect("produce_unit_requested", _on_context_produce_unit)
	root.add_child(_building_context_menu)

	# شريط أيقونتين مصغّر في أقصى أسفل يسار الشاشة (مثل المرحلة 3 تمامًا)
	var dock_style := style.duplicate() as StyleBoxFlat
	dock_style.content_margin_left = 6.0
	dock_style.content_margin_right = 6.0
	dock_style.content_margin_top = 4.0
	dock_style.content_margin_bottom = 4.0

	var dock := PanelContainer.new()
	dock.name = "BottomLeftDock"
	dock.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	dock.offset_left = 8.0
	dock.offset_top = -42.0
	dock.offset_right = 232.0
	dock.offset_bottom = -8.0
	dock.add_theme_stylebox_override("panel", dock_style)
	root.add_child(dock)

	var dock_hbox := HBoxContainer.new()
	dock_hbox.add_theme_constant_override("separation", 6)
	dock.add_child(dock_hbox)

	var build_btn := Button.new()
	build_btn.name = "BuildMenuButton"
	build_btn.text = "🏗️ المنشآت ▴"
	build_btn.focus_mode = Control.FOCUS_NONE
	build_btn.custom_minimum_size = Vector2(96.0, 24.0)
	build_btn.add_theme_font_size_override("font_size", 11)
	build_btn.pressed.connect(func() -> void: _toggle_dock_menu("build"))
	dock_hbox.add_child(build_btn)

	_notif_btn = Button.new()
	_notif_btn.text = "🔔 الإشعارات (0) ▴"
	_notif_btn.focus_mode = Control.FOCUS_NONE
	_notif_btn.custom_minimum_size = Vector2(106.0, 24.0)
	_notif_btn.add_theme_font_size_override("font_size", 11)
	_notif_btn.pressed.connect(func() -> void: _toggle_dock_menu("notif"))
	dock_hbox.add_child(_notif_btn)

	# القائمة المنسدلة للمنشآت (أعلى يسار الشريط السفلي)
	_build_menu_panel = PanelContainer.new()
	_build_menu_panel.visible = false
	_build_menu_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_build_menu_panel.offset_left = 8.0
	_build_menu_panel.offset_right = 310.0
	_build_menu_panel.offset_top = -170.0
	_build_menu_panel.offset_bottom = -48.0
	_build_menu_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_build_menu_panel)

	var bm_vbox := VBoxContainer.new()
	bm_vbox.add_theme_constant_override("separation", 6)
	_build_menu_panel.add_child(bm_vbox)

	var bm_hdr := Label.new()
	bm_hdr.text = "🏗️ بناء منشآت المهمة 1 (انقر مرتين على المصنع للإنتاج)"
	bm_hdr.add_theme_font_size_override("font_size", 10)
	bm_hdr.add_theme_color_override("font_color", Color("#00D4FF"))
	bm_vbox.add_child(bm_hdr)

	var btn_pp := Button.new()
	btn_pp.name = "BuildPowerPlantButton"
	btn_pp.text = "⚡ محطة طاقة DEUS (120 🔩)"
	btn_pp.focus_mode = Control.FOCUS_NONE
	btn_pp.pressed.connect(func() -> void:
		_close_dock_menus()
		building_manager.call("start_placement", BLD_PP_RES)
	)
	bm_vbox.add_child(btn_pp)

	var btn_uf := Button.new()
	btn_uf.name = "BuildUnitFactoryButton"
	btn_uf.text = "🏭 مصنع وحدات DEUS (180 🔩 | 40 ⚡)"
	btn_uf.focus_mode = Control.FOCUS_NONE
	btn_uf.pressed.connect(func() -> void:
		_close_dock_menus()
		building_manager.call("start_placement", BLD_UF_RES)
	)
	bm_vbox.add_child(btn_uf)

	# مؤشرات حافة الشاشة للأهداف والهجمات + التوجيه التفاعلي لأول 90 ثانية
	offscreen_indicators = OFFSCREEN_SCRIPT.new() as Control
	offscreen_indicators.name = "RTSOffscreenIndicators"
	root.add_child(offscreen_indicators)
	offscreen_indicators.call("configure", rts_camera, units_layer, buildings_layer, "deus")
	offscreen_indicators.call("track_node_group", "ares_patrol", _ares_units, "دورية ARES", Color("#FB923C"), "⚔", 2)

	onboarding = ONBOARDING_SCRIPT.new() as Node2D
	onboarding.name = "RTSMission1Onboarding"
	add_child(onboarding)
	onboarding.call("setup", {
		"iso_map": iso_map,
		"selection_manager": selection_manager,
		"building_manager": building_manager,
		"protocol": protocol,
		"hero": hero_ref,
		"indicators": offscreen_indicators,
		"hud_root": root,
		"ares_units": _ares_units,
		"build_menu_btn": build_btn,
		"build_menu_panel": _build_menu_panel,
		"power_plant_btn": btn_pp,
		"unit_factory_btn": btn_uf,
		"protocol_btn": top_hbox.get_node_or_null("FactionProtocolButton"),
	})

	# الخريطة المصغرة القابلة للطي + شريط الفرقة المحددة + قائمة الإيقاف المؤقت + مقوّم الأداء
	radar_widget = RADAR_SCRIPT.mount_collapsible_radar(root, top_hbox, iso_map, units_layer, buildings_layer, rts_camera, selection_manager, null, "top_right", 48.0, true)

	squad_bar = SQUAD_BAR_SCRIPT.new() as PanelContainer
	root.add_child(squad_bar)
	squad_bar.call("bind_selection_manager", selection_manager, -8.0)

	pause_menu = PAUSE_MENU_SCRIPT.new() as CanvasLayer
	add_child(pause_menu)
	pause_menu.call("mount", top_hbox, building_manager, "المهمة 1: SYSTEM REBOOT")

	mission_debrief = DEBRIEF_SCRIPT.new()
	mission_debrief.name = "RTSMissionDebrief"
	add_child(mission_debrief)
	mission_debrief.call("configure", "mission_01_system_reboot", units_layer, 240.0)

	# القائمة المنسدلة للإشعارات
	_notif_menu_panel = PanelContainer.new()
	_notif_menu_panel.visible = false
	_notif_menu_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_notif_menu_panel.offset_left = 8.0
	_notif_menu_panel.offset_right = 350.0
	_notif_menu_panel.offset_top = -230.0
	_notif_menu_panel.offset_bottom = -48.0
	_notif_menu_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_notif_menu_panel)

	var n_scroll := ScrollContainer.new()
	_notif_menu_panel.add_child(n_scroll)
	_notif_vbox = VBoxContainer.new()
	_notif_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notif_vbox.add_theme_constant_override("separation", 4)
	n_scroll.add_child(_notif_vbox)
	_on_status_message("استيقظ DEUS: ابنِ محطة الطاقة ثم مصنع الوحدات (وانقر عليه مرتين للإنتاج)، وحيّد دورية ARES.")

	# لوحة النصر (تظهر عند إتمام الأهداف الثلاثة)
	_victory_panel = PanelContainer.new()
	_victory_panel.name = "VictoryPanel"
	_victory_panel.visible = false
	_victory_panel.set_anchors_preset(Control.PRESET_CENTER)
	_victory_panel.offset_left = -260.0
	_victory_panel.offset_top = -120.0
	_victory_panel.offset_right = 260.0
	_victory_panel.offset_bottom = 120.0
	_victory_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_victory_panel)

	var v_box := VBoxContainer.new()
	v_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v_box.add_theme_constant_override("separation", 10)
	_victory_panel.add_child(v_box)

	var v_title := Label.new()
	v_title.text = "✅ MISSION COMPLETE — SYSTEM REBOOT"
	v_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_title.add_theme_font_size_override("font_size", 18)
	v_title.add_theme_color_override("font_color", Color("#00FFA3"))
	v_box.add_child(v_title)

	var v_desc := Label.new()
	v_desc.text = "تمت إعادة تشغيل قطاع DEUS وتحييد دورية ARES.\nتم التقاط إشارة مشفرة مجهولة المصدر: THE PRIME CODE...\nالمرحلة القادمة: المهمة 2 — LOST SIGNAL."
	v_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v_desc.add_theme_font_size_override("font_size", 13)
	v_box.add_child(v_desc)

	var next_m2_btn := Button.new()
	next_m2_btn.name = "NextMission02Button"
	next_m2_btn.text = "▶ الانتقال إلى المهمة 2: LOST SIGNAL"
	next_m2_btn.focus_mode = Control.FOCUS_NONE
	next_m2_btn.custom_minimum_size = Vector2(280.0, 38.0)
	next_m2_btn.pressed.connect(_go_to_mission_02)
	v_box.add_child(next_m2_btn)


func _go_to_mission_02() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and ResourceLoader.exists(MISSION_02_SCENE_PATH):
		tree.change_scene_to_file(MISSION_02_SCENE_PATH)


func _refresh_objectives_ui() -> void:
	if _obj1_lbl != null:
		_obj1_lbl.text = ("%s 1. بناء محطة طاقة DEUS" % ("✅" if obj1_power_built else "⬜"))
		_obj1_lbl.add_theme_color_override("font_color", Color("#00FFA3") if obj1_power_built else Color("#F8FAFC"))
	if _obj2_lbl != null:
		_obj2_lbl.text = ("%s 2. بناء مصنع الوحدات وإنتاج وحدة تعزيز" % ("✅" if obj2_factory_and_unit else "⬜"))
		_obj2_lbl.add_theme_color_override("font_color", Color("#00FFA3") if obj2_factory_and_unit else Color("#F8FAFC"))
	if _obj3_lbl != null:
		var n_cnt: int = _count_neutralized_ares()
		_obj3_lbl.text = ("%s 3. تحييد دورية ARES (%d/%d)" % ["✅" if obj3_ares_neutralized else "⬜", n_cnt, _ares_units.size()])
		_obj3_lbl.add_theme_color_override("font_color", Color("#00FFA3") if obj3_ares_neutralized else Color("#F8FAFC"))


func _toggle_dock_menu(which: String) -> void:
	var open_build: bool = which == "build" and not _build_menu_panel.visible
	var open_notif: bool = which == "notif" and not _notif_menu_panel.visible
	_close_dock_menus()
	if open_build:
		_build_menu_panel.visible = true
	elif open_notif:
		_notif_menu_panel.visible = true
		_unread_notifs = 0
		_update_notif_ui()


func _close_dock_menus() -> void:
	if _build_menu_panel != null:
		_build_menu_panel.visible = false
	if _notif_menu_panel != null:
		_notif_menu_panel.visible = false


func _on_resources_changed(e_used: int, e_cap: int, alloys_val: int, data_val: int, _core_val: int) -> void:
	if _res_label != null:
		_res_label.text = "⚡ %d/%d | 🔩 %d | 💾 %d" % [e_used, e_cap, alloys_val, data_val]


func _on_selection_updated(_units: Array[Node2D]) -> void:
	pass


func _on_status_message(msg: String) -> void:
	if msg.is_empty():
		return
	_notifications.push_front("• " + msg)
	if _notifications.size() > 12:
		_notifications.resize(12)
	if _notif_menu_panel == null or not _notif_menu_panel.visible:
		_unread_notifs += 1
	_update_notif_ui()


func _update_notif_ui() -> void:
	if _notif_btn != null:
		_notif_btn.text = "🔔 الإشعارات (%d) ▴" % _unread_notifs
		_notif_btn.modulate = Color("#FDE047") if _unread_notifs > 0 else Color.WHITE
	if _notif_vbox != null:
		for c: Node in _notif_vbox.get_children():
			c.queue_free()
		for entry: String in _notifications:
			var l := Label.new()
			l.text = entry
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_font_size_override("font_size", 10)
			_notif_vbox.add_child(l)
