class_name MissionGaiaEquilibrium
extends "res://scripts/quests/rts_mission_base.gd"

## مهمة فصيل GAIA المخصّصة: التوازن الحيوي (Bio-Equilibrium).
## تدمج جميع مباني GAIA الثمانية وجميع وحداتها الست (أمامي + خلفي) مع البطل القائد [E]
## وشريط إنتاج كامل بالصور المصغّرة، ودرون الصيانة ومروحية الإجلاء لـ GAIA.

signal objective_updated(obj_index: int, completed: bool)

const MAINT_DRONE_SCRIPT := preload("res://scripts/units/rts_maintenance_drone.gd")
const MEDEVAC_HELI_SCRIPT := preload("res://scripts/units/rts_medevac_helicopter.gd")
const CONTEXT_MENU_SCRIPT := preload("res://ui/hud/rts_building_context_menu.gd")
const MINING_SCRIPT := preload("res://scripts/economy/rts_mining_system.gd")
const HUD_FRAME := preload("res://ui/hud/rts_classic_hud_frame.gd")

const BLD_HQ_RES := preload("res://data/buildings/gaia_hq.tres")
const GAIA_BLD_PP_RES := preload("res://data/buildings/gaia_power_plant.tres")
const GAIA_BLD_UF_RES := preload("res://data/buildings/gaia_unit_factory.tres")
const BLD_CAVE_RES := preload("res://data/buildings/gaia_mining_cave.tres")
const BLD_LAB_RES := preload("res://data/buildings/gaia_research_center.tres")
const BLD_TOWER_RES := preload("res://data/buildings/gaia_diplomatic_tower.tres")
const BLD_BANK_RES := preload("res://data/buildings/gaia_bank.tres")
const BLD_MARKET_RES := preload("res://data/buildings/gaia_financial_market.tres")

const UNIT_TROOPER_RES := preload("res://data/units/gaia_trooper.tres")
const UNIT_CHAMPION_RES := preload("res://data/units/gaia_champion.tres")
const UNIT_VEHICLE_RES := preload("res://data/units/gaia_vehicle.tres")
const GAIA_UNIT_RECON_RES := preload("res://data/units/gaia_recon_drone.tres")
const UNIT_MAINT_RES := preload("res://data/units/gaia_maintenance_drone.tres")
const UNIT_MEDEVAC_RES := preload("res://data/units/gaia_medevac_helicopter.tres")

const GAIA_EMBLEM_PATH: String = "res://assets/processed/gaia/icons/gaia_emblem.svg"
const SPRITE_TROOPER: String = "res://assets/processed/gaia/units/gaia_trooper.png"
const SPRITE_CHAMPION: String = "res://assets/processed/gaia/units/gaia_champion.png"
const SPRITE_VEHICLE: String = "res://assets/processed/gaia/vehicles/gaia_vehicle.png"
const GAIA_SPRITE_RECON: String = "res://assets/processed/gaia/units/gaia_recon_drone.png"
const SPRITE_MAINT: String = "res://assets/processed/gaia/units/gaia_maintenance_drone.png"
const SPRITE_MAINT_BACK: String = "res://assets/processed/gaia/units/gaia_maintenance_drone_back.png"
const SPRITE_MEDEVAC: String = "res://assets/processed/gaia/vehicles/gaia_medevac_helicopter.png"
const SPRITE_MEDEVAC_BACK: String = "res://assets/processed/gaia/vehicles/gaia_medevac_helicopter_back.png"

const EXPANSION_IDS: Array[String] = [
	"gaia_mining_cave",
	"gaia_research_center",
	"gaia_diplomatic_tower",
	"gaia_bank",
	"gaia_financial_market",
]

var mining_system: Node2D = null

var obj1_core_infra: bool = false
var obj2_expand_and_train: bool = false
var obj3_ares_neutralized: bool = false
var produced_unit_count: int = 0

var _hq_node: Node2D = null
var _research_center_node: Node2D = null
var _maint_drone: Node2D = null
var _medevac_heli: Node2D = null
var _medevac_helis: Array[Node2D] = []
var _ares_units: Array[Node2D] = []

var _obj1_lbl: Label = null
var _obj2_lbl: Label = null
var _obj3_lbl: Label = null
var _building_context_menu: Control = null
var _notif_menu_panel: PanelContainer = null
var _notif_vbox: VBoxContainer = null
var _notif_btn: Button = null
var _unread_notifs: int = 0
var _notifications: Array[String] = []


func _get_building_catalog() -> Array[Dictionary]:
	return [
		{
			"id": "gaia_power_plant", "res": GAIA_BLD_PP_RES, "label": "طاقة حيوية",
			"cost": "120🔩", "icon": "res://assets/processed/gaia/buildings/gaia_power_plant.png",
		},
		{
			"id": "gaia_unit_factory", "res": GAIA_BLD_UF_RES, "label": "مصنع وحدات",
			"cost": "180🔩", "icon": "res://assets/processed/gaia/buildings/gaia_unit_factory.png",
		},
		{
			"id": "gaia_mining_cave", "res": BLD_CAVE_RES, "label": "كهف تعدين",
			"cost": "150🔩", "icon": "res://assets/processed/gaia/buildings/gaia_mining_cave.png",
		},
		{
			"id": "gaia_research_center", "res": BLD_LAB_RES, "label": "مركز أبحاث",
			"cost": "160🔩", "icon": "res://assets/processed/gaia/buildings/gaia_research_center.png",
		},
		{
			"id": "gaia_diplomatic_tower", "res": BLD_TOWER_RES, "label": "برج علاقات",
			"cost": "200🔩", "icon": "res://assets/processed/gaia/buildings/gaia_diplomatic_tower.png",
		},
		{
			"id": "gaia_bank", "res": BLD_BANK_RES, "label": "بنك بذور",
			"cost": "140🔩", "icon": "res://assets/processed/gaia/buildings/gaia_bank.png",
		},
		{
			"id": "gaia_financial_market", "res": BLD_MARKET_RES, "label": "سوق حيوي",
			"cost": "180🔩", "icon": "res://assets/processed/gaia/buildings/gaia_financial_market.png",
		},
	]


func _get_unit_catalog() -> Array[Dictionary]:
	return [
		{"id": "gaia_trooper", "res": UNIT_TROOPER_RES, "label": "حارس GAIA", "cost": "60🔩", "icon": SPRITE_TROOPER},
		{"id": "gaia_recon_drone", "res": GAIA_UNIT_RECON_RES, "label": "درون استطلاع", "cost": "65🔩", "icon": GAIA_SPRITE_RECON},
		{"id": "gaia_maintenance_drone", "res": UNIT_MAINT_RES, "label": "درون صيانة", "cost": "85🔩", "icon": SPRITE_MAINT},
		{"id": "gaia_champion", "res": UNIT_CHAMPION_RES, "label": "بطل التوازن", "cost": "95🔩", "icon": SPRITE_CHAMPION},
		{"id": "gaia_vehicle", "res": UNIT_VEHICLE_RES, "label": "مركبة GAIA", "cost": "130🔩", "icon": SPRITE_VEHICLE},
		{"id": "gaia_medevac_helicopter", "res": UNIT_MEDEVAC_RES, "label": "مروحية إنقاذ", "cost": "145🔩", "icon": SPRITE_MEDEVAC},
	]


func _get_mission_config() -> Dictionary:
	return {
		"enable_fog": false,
		"mount_economy_base": false,
		"arena_plate_path": "res://assets/environment/terrain/arena_gaia_bio_domain.png",
		"arena_rim_color": Color("#00FFA3"),
		"starting_energy": 80,
		"starting_alloys": 700,
		"building_visual_faction_id": "gaia",
	}


func _setup_extra_world_systems() -> void:
	building_manager.connect("unit_produced", _on_unit_produced)

	mining_system = MINING_SCRIPT.new() as Node2D
	mining_system.name = "RTSMiningSystem"
	mining_system.set("spawn_own_shuttles", true)
	mining_system.call("configure_for_faction", "gaia")
	mining_system.connect("shipment_delivered", _on_mining_shuttle_delivered)
	add_child(mining_system)


func _spawn_mission_entities() -> void:
	_hq_node = building_manager.call("place_building", BLD_HQ_RES, Vector2i(4, 4), false) as Node2D
	hq_node = _hq_node
	if mining_system != null and _hq_node != null:
		mining_system.call("set_hq_node", _hq_node)

	var starter_specs: Array[Dictionary] = [
		{"res": UNIT_TROOPER_RES, "sprite": SPRITE_TROOPER, "cell": Vector2i(6, 6), "name": "GAIA_Trooper_01"},
		{"res": UNIT_CHAMPION_RES, "sprite": SPRITE_CHAMPION, "cell": Vector2i(7, 5), "name": "GAIA_Champion_01"},
		{"res": GAIA_UNIT_RECON_RES, "sprite": GAIA_SPRITE_RECON, "cell": Vector2i(7, 7), "name": "GAIA_Recon_01"},
		{"res": UNIT_VEHICLE_RES, "sprite": SPRITE_VEHICLE, "cell": Vector2i(5, 7), "name": "GAIA_Vehicle_01"},
	]
	var starter_sel: Array[Node2D] = []
	for sp: Dictionary in starter_specs:
		var u: CharacterBody2D = _spawn_combat_unit(
			sp["res"],
			"deus",
			str(sp["sprite"]),
			sp["cell"],
			str(sp["name"]),
			0.0,
			-10.0,
			true,
			"gaia"
		)
		starter_sel.append(u)
	selection_manager.call("select_units", starter_sel)
	selection_manager.call("assign_control_group", 1)

	var hq_world: Vector2 = _hq_node.global_position if _hq_node != null else iso_map.call("cell_to_world", Vector2i(4, 4))
	_maint_drone = _spawn_gaia_maintenance_drone(hq_world + Vector2(80.0, 26.0), "GAIA_MaintDrone_01")
	_medevac_heli = _spawn_gaia_medevac(hq_world + Vector2(115.0, -30.0), "GAIA_Medevac_01")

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
			false,
			"ares"
		)
		enemy.set("permanent_neutralize_on_zero", true)
		enemy.connect("standby_changed", _on_ares_standby_changed)
		_ares_units.append(enemy)


func _register_offscreen_markers() -> void:
	offscreen_indicators.call("track_node_group", "ares_patrol", _ares_units, "دورية ARES", Color("#FB923C"), "⚔", 2)


func _spawn_gaia_maintenance_drone(pos: Vector2, node_name: String) -> Node2D:
	var drone: Node2D = MAINT_DRONE_SCRIPT.new() as Node2D
	drone.name = node_name
	drone.set("front_texture_path", SPRITE_MAINT)
	drone.set("back_texture_path", SPRITE_MAINT_BACK)
	drone.set("home_pos", pos)
	drone.set("enable_ore_hauling", true)
	drone.set("hq_node", _hq_node)
	var cave_ids: Array[String] = ["gaia_mining_cave"]
	drone.set("mining_cave_ids", cave_ids)
	drone.connect("ore_delivered", _on_drone_ore_delivered)
	drone.position = pos
	units_layer.add_child(drone)
	return drone


func _spawn_gaia_medevac(pos: Vector2, node_name: String) -> Node2D:
	var heli: Node2D = MEDEVAC_HELI_SCRIPT.new() as Node2D
	heli.name = node_name
	heli.set("front_texture_path", SPRITE_MEDEVAC)
	heli.set("back_texture_path", SPRITE_MEDEVAC_BACK)
	heli.set("research_building_id", "gaia_research_center")
	heli.set("hq_node", _hq_node)
	heli.set("research_center", _research_center_node)
	heli.set("home_pos", pos)
	heli.position = pos
	heli.connect("unit_recycled", _on_medevac_recycled)
	units_layer.add_child(heli)
	_medevac_helis.append(heli)
	return heli


func request_build_gaia_building(building_id: String) -> void:
	for entry: Dictionary in _get_building_catalog():
		if str(entry["id"]) == building_id:
			building_manager.call("start_placement", entry["res"])
			return
	_on_status_message("منشأة غير معروفة: " + building_id)


func produce_gaia_unit(unit_id: String) -> Node2D:
	match unit_id:
		"gaia_trooper":
			return building_manager.call("produce_unit", UNIT_TROOPER_RES, SPRITE_TROOPER)
		"gaia_champion":
			return building_manager.call("produce_unit", UNIT_CHAMPION_RES, SPRITE_CHAMPION)
		"gaia_vehicle":
			return building_manager.call("produce_unit", UNIT_VEHICLE_RES, SPRITE_VEHICLE)
		"gaia_recon_drone":
			return building_manager.call("produce_unit", GAIA_UNIT_RECON_RES, GAIA_SPRITE_RECON)
		"gaia_maintenance_drone", "gaia_medevac_helicopter":
			return _produce_gaia_support_unit(unit_id)
		_:
			_on_status_message("وحدة غير معروفة: " + unit_id)
			return null


func _produce_gaia_support_unit(unit_id: String) -> Node2D:
	var factory: Node2D = building_manager.call("get_first_factory")
	if factory == null:
		_on_status_message("يجب بناء مصنع وحدات GAIA أولاً!")
		return null

	var is_medevac: bool = (unit_id == "gaia_medevac_helicopter")
	var u_res: Resource = UNIT_MEDEVAC_RES if is_medevac else UNIT_MAINT_RES
	var cost: int = int(u_res.get("alloy_cost"))
	var upkeep: int = int(u_res.get("energy_upkeep"))
	if economy != null:
		if not bool(economy.call("can_afford", cost, upkeep)):
			_on_status_message("المعادن أو الطاقة غير كافية لإنتاج: " + str(u_res.get("display_name_ar")))
			return null
		economy.call("spend_alloys", cost)
		economy.call("add_energy_upkeep", upkeep)

	var spawn_pos: Vector2 = factory.call("get_spawn_world_pos")
	if iso_map != null:
		spawn_pos = iso_map.call("clamp_world_position", spawn_pos)

	var node_name: String = "%s_%d" % [unit_id, units_layer.get_child_count() + 1]
	var spawned: Node2D = _spawn_gaia_medevac(spawn_pos, node_name) if is_medevac else _spawn_gaia_maintenance_drone(spawn_pos, node_name)
	_on_unit_produced(spawned, unit_id)
	_on_status_message("تم إنتاج: " + str(u_res.get("display_name_ar")))
	return spawned


func _on_medevac_recycled(tech_name_ar: String, _xp_gained: int, alloys_gained: int, data_gained: int, _delivered_to_lab: bool) -> void:
	if economy != null:
		economy.call("add_salvage_resources", alloys_gained, data_gained)
	_on_status_message("♻️ مروحية GAIA أعادت التدوير: %s (+%d🔩 +%d💾)" % [tech_name_ar, alloys_gained, data_gained])


func _on_building_placed(building: Node2D, building_id: String, _cell: Vector2i) -> void:
	if building != null and building.has_signal("building_double_clicked"):
		building.connect("building_double_clicked", _on_building_double_clicked)
	if building_id == "gaia_mining_cave":
		if mining_system != null:
			mining_system.call("register_mining_cave", building)
		_on_status_message("⛏️ تم تشغيل كهف التعدين الحيوي — انطلق درون تعدين GAIA الآلي لنقل الخامات إلى القلعة!")
	if building_id == "gaia_research_center":
		_research_center_node = building
		for h: Node2D in _medevac_helis:
			if is_instance_valid(h):
				h.call("set_research_center", building)
	if building_id == "gaia_unit_factory":
		_on_status_message("🏭 تم بناء مصنع وحدات GAIA — يمكنك الآن إنتاج كل الوحدات الست من الشريط السفلي أو بالنقر المزدوج!")

	_evaluate_objectives()
	_refresh_objectives_ui()
	_check_mission_victory()


func _on_building_double_clicked(building: Node2D) -> void:
	if _notif_menu_panel != null:
		_notif_menu_panel.visible = false
	if _building_context_menu != null:
		_building_context_menu.call("open_for_building", building)


func _on_unit_produced(_u: Node2D, _unit_id: String) -> void:
	produced_unit_count += 1
	_evaluate_objectives()
	_refresh_objectives_ui()
	_check_mission_victory()


func _on_ares_standby_changed(_u: Node2D, _is_standby: bool) -> void:
	_evaluate_objectives()
	_refresh_objectives_ui()
	_check_mission_victory()


func _evaluate_objectives() -> void:
	if bool(building_manager.call("has_building", "gaia_power_plant")) and bool(building_manager.call("has_building", "gaia_unit_factory")):
		if not obj1_core_infra:
			obj1_core_infra = true
			objective_updated.emit(1, true)

	var has_expansion: bool = false
	for exp_id: String in EXPANSION_IDS:
		if bool(building_manager.call("has_building", exp_id)):
			has_expansion = true
			break
	if has_expansion and produced_unit_count >= 1 and not obj2_expand_and_train:
		obj2_expand_and_train = true
		objective_updated.emit(2, true)

	var neutralized: int = _count_neutralized_ares()
	if neutralized >= _ares_units.size() and not _ares_units.is_empty() and not obj3_ares_neutralized:
		obj3_ares_neutralized = true
		objective_updated.emit(3, true)


func _count_neutralized_ares() -> int:
	var c: int = 0
	for e: Node2D in _ares_units:
		if not is_instance_valid(e) or bool(e.get("is_in_standby")):
			c += 1
	return c


func _check_mission_victory() -> void:
	if is_mission_complete:
		return
	if obj1_core_infra and obj2_expand_and_train and obj3_ares_neutralized:
		_complete_mission("mission_gaia_equilibrium", [], "", false)


func _build_mission_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "MissionGaiaHUD"
	_hud_layer.layer = 16
	add_child(_hud_layer)

	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	var style := _create_hud_style(Color(0.05, 0.09, 0.11, 0.84), Color("#00FFA3"))

	var top := PanelContainer.new()
	top.name = "TopBar"
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 10.0
	top.offset_top = 6.0
	top.offset_right = -10.0
	top.offset_bottom = 44.0
	top.add_theme_stylebox_override("panel", style)
	root.add_child(top)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 8)
	top.add_child(top_hbox)

	if ResourceLoader.exists(GAIA_EMBLEM_PATH):
		var emblem := TextureRect.new()
		emblem.name = "GaiaEmblemIcon"
		emblem.texture = load(GAIA_EMBLEM_PATH) as Texture2D
		emblem.custom_minimum_size = Vector2(26.0, 26.0)
		emblem.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top_hbox.add_child(emblem)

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
	t_lbl.text = "GAIA — التوازن الحيوي (BIO-EQUILIBRIUM)"
	t_lbl.add_theme_font_size_override("font_size", 13)
	t_lbl.add_theme_color_override("font_color", Color("#00FFA3"))
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(t_lbl)

	_res_label = Label.new()
	_res_label.name = "ResourceSummaryLabel"
	_res_label.text = "⚡ 0/120 | 🔩 700 | 💎 0 | 💾 0"
	_res_label.add_theme_font_size_override("font_size", 12)
	_res_label.add_theme_color_override("font_color", Color("#F8FAFC"))
	top_hbox.add_child(_res_label)

	_mount_shared_hud_systems(
		top_hbox,
		root,
		Vector2i(6, 5),
		"gaia_bio_domain",
		"gaia",
		-1,
		true,
		true
	)

	radar_widget = RADAR_SCRIPT.mount_collapsible_radar(
		root, top_hbox, iso_map, units_layer, buildings_layer, rts_camera, selection_manager, null, "top_right", 50.0, false
	)

	squad_bar = SQUAD_BAR_SCRIPT.new() as PanelContainer
	root.add_child(squad_bar)
	squad_bar.call("bind_selection_manager", selection_manager, -8.0)

	pause_menu = PAUSE_MENU_SCRIPT.new() as CanvasLayer
	add_child(pause_menu)
	pause_menu.call("mount", top_hbox, building_manager, "المرحلة 7: التوازن الحيوي GAIA")

	mission_debrief = DEBRIEF_SCRIPT.new()
	mission_debrief.name = "RTSMissionDebrief"
	add_child(mission_debrief)
	mission_debrief.call("configure", "mission_gaia_equilibrium", units_layer, 300.0)

	_notif_btn = Button.new()
	_notif_btn.name = "NotifToggleButton"
	_notif_btn.text = "🔔 الإشعارات (0)"
	_notif_btn.focus_mode = Control.FOCUS_NONE
	_notif_btn.add_theme_font_size_override("font_size", 11)
	_notif_btn.pressed.connect(func() -> void:
		_notif_menu_panel.visible = not _notif_menu_panel.visible
		if _notif_menu_panel.visible:
			_unread_notifs = 0
			_update_notif_ui()
	)
	top_hbox.add_child(_notif_btn)
	var prev_btn := Button.new()
	prev_btn.name = "PrevStage6Button"
	prev_btn.text = "◀ مرحلة 6"
	prev_btn.focus_mode = Control.FOCUS_NONE
	prev_btn.pressed.connect(func() -> void:
		_go_scene("res://scenes/battlefield/deus_mining_diplomacy_hub.tscn")
	)
	top_hbox.add_child(prev_btn)
	var next_btn := Button.new()
	next_btn.name = "NextStage8Button"
	next_btn.text = "مرحلة 8 ▶"
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.pressed.connect(func() -> void:
		_go_scene("res://scenes/battlefield/mission_08_oracles_vision.tscn")
	)
	top_hbox.add_child(next_btn)
	FLOW.make_map_button(top_hbox)

	_obj_panel = PanelContainer.new()
	_obj_panel.name = "ObjectivesPanel"
	_obj_panel.visible = false
	_obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_obj_panel.offset_left = 10.0
	_obj_panel.offset_top = 50.0
	_obj_panel.offset_right = 335.0
	_obj_panel.offset_bottom = 154.0
	_obj_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_obj_panel)

	var obj_vbox := VBoxContainer.new()
	obj_vbox.add_theme_constant_override("separation", 5)
	_obj_panel.add_child(obj_vbox)

	var obj_title := Label.new()
	obj_title.text = "🌿 أهداف مهمة GAIA"
	obj_title.add_theme_font_size_override("font_size", 12)
	obj_title.add_theme_color_override("font_color", Color("#00FFA3"))
	obj_vbox.add_child(obj_title)

	_obj1_lbl = Label.new()
	_obj2_lbl = Label.new()
	_obj3_lbl = Label.new()
	for lbl: Label in [_obj1_lbl, _obj2_lbl, _obj3_lbl]:
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		obj_vbox.add_child(lbl)

	_building_context_menu = CONTEXT_MENU_SCRIPT.new() as Control
	_building_context_menu.name = "RTSBuildingContextMenu"
	_building_context_menu.set("mining_system", mining_system)
	_building_context_menu.connect("produce_unit_requested", produce_gaia_unit)
	_building_context_menu.connect("build_building_requested", request_build_gaia_building)
	root.add_child(_building_context_menu)

	_notif_menu_panel = PanelContainer.new()
	_notif_menu_panel.name = "NotificationsPanel"
	_notif_menu_panel.visible = false
	_notif_menu_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_notif_menu_panel.offset_left = -350.0
	_notif_menu_panel.offset_top = 50.0
	_notif_menu_panel.offset_right = -10.0
	_notif_menu_panel.offset_bottom = 220.0
	_notif_menu_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_notif_menu_panel)

	var n_scroll := ScrollContainer.new()
	_notif_menu_panel.add_child(n_scroll)
	_notif_vbox = VBoxContainer.new()
	_notif_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notif_vbox.add_theme_constant_override("separation", 4)
	n_scroll.add_child(_notif_vbox)

	# الشريط السفلي لإنتاج منشآت ووحدات GAIA — يبدأ مطويًا ويفتح عبر زر منسدل لعدم حجب الساحة
	var dock := PanelContainer.new()
	dock.name = "GaiaProductionDock"
	dock.visible = false
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_left = 10.0
	dock.offset_right = -10.0
	dock.offset_top = -168.0
	dock.offset_bottom = -50.0
	dock.add_theme_stylebox_override("panel", style)
	root.add_child(dock)

	var toggle_gaia_dock_btn := Button.new()
	toggle_gaia_dock_btn.name = "ToggleGaiaDockButton"
	toggle_gaia_dock_btn.text = "🌿 منشآت ووحدات GAIA ▴"
	toggle_gaia_dock_btn.focus_mode = Control.FOCUS_NONE
	toggle_gaia_dock_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	toggle_gaia_dock_btn.offset_left = 10.0
	toggle_gaia_dock_btn.offset_right = 210.0
	toggle_gaia_dock_btn.offset_top = -42.0
	toggle_gaia_dock_btn.offset_bottom = -8.0
	toggle_gaia_dock_btn.add_theme_font_size_override("font_size", 11)
	toggle_gaia_dock_btn.pressed.connect(func() -> void:
		dock.visible = not dock.visible
		toggle_gaia_dock_btn.text = "🌿 منشآت ووحدات GAIA ▾" if dock.visible else "🌿 منشآت ووحدات GAIA ▴"
	)
	root.add_child(toggle_gaia_dock_btn)

	var dock_vbox := VBoxContainer.new()
	dock_vbox.add_theme_constant_override("separation", 6)
	dock.add_child(dock_vbox)

	var bld_row := HBoxContainer.new()
	bld_row.name = "GaiaBuildingsRow"
	bld_row.add_theme_constant_override("separation", 6)
	dock_vbox.add_child(bld_row)

	var bld_hdr := Label.new()
	bld_hdr.text = "🏗️ منشآت GAIA:"
	bld_hdr.custom_minimum_size = Vector2(104.0, 0.0)
	bld_hdr.add_theme_font_size_override("font_size", 11)
	bld_hdr.add_theme_color_override("font_color", Color("#FBBF24"))
	bld_row.add_child(bld_hdr)

	for b_spec: Dictionary in _get_building_catalog():
		var bid: String = str(b_spec["id"])
		var btn := _make_icon_dock_button(
			"BuildBtn_" + bid,
			"%s\n%s" % [str(b_spec["label"]), str(b_spec["cost"])],
			str(b_spec["icon"]),
			func() -> void: request_build_gaia_building(bid)
		)
		bld_row.add_child(btn)

	var unit_row := HBoxContainer.new()
	unit_row.name = "GaiaUnitsRow"
	unit_row.add_theme_constant_override("separation", 6)
	dock_vbox.add_child(unit_row)

	var unit_hdr := Label.new()
	unit_hdr.text = "⚔️ وحدات GAIA:"
	unit_hdr.custom_minimum_size = Vector2(104.0, 0.0)
	unit_hdr.add_theme_font_size_override("font_size", 11)
	unit_hdr.add_theme_color_override("font_color", Color("#00FFA3"))
	unit_row.add_child(unit_hdr)

	for u_spec: Dictionary in _get_unit_catalog():
		var uid: String = str(u_spec["id"])
		var btn := _make_icon_dock_button(
			"ProduceBtn_" + uid,
			"%s\n%s" % [str(u_spec["label"]), str(u_spec["cost"])],
			str(u_spec["icon"]),
			func() -> void: produce_gaia_unit(uid)
		)
		unit_row.add_child(btn)

	_victory_panel = PanelContainer.new()
	_victory_panel.name = "VictoryPanel"
	_victory_panel.visible = false
	_victory_panel.set_anchors_preset(Control.PRESET_CENTER)
	_victory_panel.offset_left = -260.0
	_victory_panel.offset_top = -115.0
	_victory_panel.offset_right = 260.0
	_victory_panel.offset_bottom = 115.0
	_victory_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_victory_panel)

	var v_box := VBoxContainer.new()
	v_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v_box.add_theme_constant_override("separation", 10)
	_victory_panel.add_child(v_box)

	var v_title := Label.new()
	v_title.text = "✅ VICTORY — GAIA BIO-EQUILIBRIUM"
	v_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_title.add_theme_font_size_override("font_size", 18)
	v_title.add_theme_color_override("font_color", Color("#00FFA3"))
	v_box.add_child(v_title)

	var v_desc := Label.new()
	v_desc.text = "نجح فصيل GAIA في تشييد البنية الحيوية وتدريب قواته وتحييد دورية ARES."
	v_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v_desc.add_theme_font_size_override("font_size", 13)
	v_box.add_child(v_desc)

	var next_vic_btn := Button.new()
	next_vic_btn.name = "NextStageVictoryButton"
	next_vic_btn.text = "▶ المرحلة 8: رؤية ORACLE"
	next_vic_btn.focus_mode = Control.FOCUS_NONE
	next_vic_btn.custom_minimum_size = Vector2(260.0, 36.0)
	next_vic_btn.pressed.connect(func() -> void:
		_go_scene("res://scenes/battlefield/mission_08_oracles_vision.tscn")
	)
	v_box.add_child(next_vic_btn)

	var back_map_btn := Button.new()
	back_map_btn.name = "BackToMapVictoryButton"
	back_map_btn.text = "🗺️ العودة إلى خريطة القطاعات"
	back_map_btn.focus_mode = Control.FOCUS_NONE
	back_map_btn.custom_minimum_size = Vector2(260.0, 36.0)
	back_map_btn.pressed.connect(func() -> void: FLOW.return_to_sector_map(get_tree()))
	v_box.add_child(back_map_btn)

	HUD_FRAME.style_hud_buttons(root, Color("#00FFA3"))
	_on_status_message("🌿 قطاع GAIA جاهز: ابنِ محطة الطاقة ومصنع الوحدات وأي منشأة توسّع، ثم درّب وحدات GAIA وحيّد دورية ARES.")


func _make_icon_dock_button(btn_name: String, label_text: String, icon_path: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(110.0, 48.0)
	btn.pressed.connect(cb)

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 4.0
	hb.offset_right = -4.0
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 6)
	btn.add_child(hb)

	if ResourceLoader.exists(icon_path):
		var icon := TextureRect.new()
		icon.texture = load(icon_path) as Texture2D
		icon.custom_minimum_size = Vector2(36.0, 36.0)
		icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(icon)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lbl)

	return btn


func _refresh_objectives_ui() -> void:
	if _obj1_lbl != null:
		_obj1_lbl.text = "%s 1. بناء محطة الطاقة الحيوية ومصنع وحدات GAIA" % ("✅" if obj1_core_infra else "⬜")
		_obj1_lbl.add_theme_color_override("font_color", Color("#00FFA3") if obj1_core_infra else Color("#F8FAFC"))
	if _obj2_lbl != null:
		_obj2_lbl.text = "%s 2. بناء منشأة توسّع وتدريب وحدة GAIA" % ("✅" if obj2_expand_and_train else "⬜")
		_obj2_lbl.add_theme_color_override("font_color", Color("#00FFA3") if obj2_expand_and_train else Color("#F8FAFC"))
	if _obj3_lbl != null:
		var n_cnt: int = _count_neutralized_ares()
		_obj3_lbl.text = "%s 3. تحييد دورية ARES (%d/%d)" % ["✅" if obj3_ares_neutralized else "⬜", n_cnt, _ares_units.size()]
		_obj3_lbl.add_theme_color_override("font_color", Color("#00FFA3") if obj3_ares_neutralized else Color("#F8FAFC"))


func _on_mining_shuttle_delivered(amount: int, _cave: Node2D) -> void:
	var alloys_gain: int = amount * 2
	if economy != null:
		economy.call("add_salvage_resources", alloys_gain, 0)
	_on_status_message("⛏️ درون تعدين GAIA سلّم شحنة خامات إلى القلعة: +%d 💎 | +%d 🔩" % [amount, alloys_gain])


func _on_drone_ore_delivered(amount: int, _cave: Node2D) -> void:
	if mining_system != null:
		mining_system.call("add_rare_elements", amount)
	var alloys_gain: int = amount * 2
	if economy != null:
		economy.call("add_salvage_resources", alloys_gain, 0)
	_on_status_message("🛸 درون الصيانة سلّم شحنة خامات إلى القلعة: +%d 💎 | +%d 🔩" % [amount, alloys_gain])


func _on_resources_changed(e_used: int, e_cap: int, alloys_val: int, data_val: int, _core_val: int) -> void:
	if _res_label != null:
		var rare_val: int = int(mining_system.get("rare_elements")) if mining_system != null else 0
		_res_label.text = "⚡ %d/%d | 🔩 %d | 💎 %d | 💾 %d" % [e_used, e_cap, alloys_val, rare_val, data_val]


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
		_notif_btn.text = "🔔 الإشعارات (%d)" % _unread_notifs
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
