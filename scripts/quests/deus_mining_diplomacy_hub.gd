class_name DeusMiningDiplomacyHub
extends Node2D

## ساحة التعدين والعلاقات الخارجية والسياسية لـ DEUS EX CODE.
## تتيح بناء كهف تعدين العناصر النادرة (مع درون نقل آلي) وبناء برج العلاقات الخارجية والسياسية
## لفتح مجلس الدبلوماسية والتفاوض الحقيقي مع ARES و GAIA و ORACLE و PROMETHEUS.

const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const RTS_CAMERA_SCRIPT := preload("res://scripts/managers/rts_camera.gd")
const SELECTION_MGR_SCRIPT := preload("res://scripts/managers/rts_selection_manager.gd")
const ECONOMY_SCRIPT := preload("res://scripts/economy/rts_economy_manager.gd")
const BUILDING_MGR_SCRIPT := preload("res://scripts/managers/rts_building_manager.gd")
const MINING_SCRIPT := preload("res://scripts/economy/rts_mining_system.gd")
const DIPLOMACY_SCRIPT := preload("res://scripts/managers/rts_diplomacy_manager.gd")
const MARKET_RESEARCH_SCRIPT := preload("res://scripts/economy/rts_market_research_system.gd")
const PROGRESSION_SCRIPT := preload("res://scripts/core/rts_progression_tree.gd")
const DROPDOWN_DOCK_SCRIPT := preload("res://ui/hud/rts_category_dropdown_dock.gd")
const CONTEXT_MENU_SCRIPT := preload("res://ui/hud/rts_building_context_menu.gd")
const HERO_BRIDGE_SCRIPT := preload("res://scripts/managers/rts_hero_stage_bridge.gd")
const REACTIVE_BG_SCRIPT := preload("res://scripts/managers/rts_reactive_backdrop.gd")
const AUDIO_DECK_SCRIPT := preload("res://scripts/managers/rts_audio_deck.gd")
const PROTOCOL_SCRIPT := preload("res://scripts/managers/rts_faction_protocol.gd")
const OFFSCREEN_SCRIPT := preload("res://scripts/managers/rts_offscreen_indicators.gd")
const PAUSE_MENU_SCRIPT := preload("res://ui/hud/rts_pause_menu.gd")
const SQUAD_BAR_SCRIPT := preload("res://ui/hud/rts_squad_command_bar.gd")
const RADAR_SCRIPT := preload("res://scripts/managers/rts_radar_system.gd")
const DEBRIEF_SCRIPT := preload("res://ui/hud/rts_mission_debrief.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const CLASSIC_FRAME := preload("res://ui/hud/rts_classic_hud_frame.gd")
const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")
const MOBILE_OVERLAY_SCRIPT := preload("res://ui/hud/rts_mobile_touch_overlay.gd")

const BLD_CC_RES := preload("res://data/buildings/deus_command_center.tres")
const BLD_PP_RES := preload("res://data/buildings/deus_power_plant.tres")
const BLD_UF_RES := preload("res://data/buildings/deus_unit_factory.tres")
const BLD_CAVE_RES := preload("res://data/buildings/deus_mining_cave.tres")
const BLD_TOWER_RES := preload("res://data/buildings/deus_diplomatic_tower.tres")
const BLD_BANK_RES := preload("res://data/buildings/deus_bank.tres")
const BLD_RESEARCH_RES := preload("res://data/buildings/deus_research_center.tres")
const BLD_MARKET_RES := preload("res://data/buildings/deus_financial_market.tres")

const UNIT_RECON_RES := preload("res://data/units/deus_recon_drone.tres")
const UNIT_BOT_RES := preload("res://data/units/deus_combat_bot.tres")
const UNIT_TANK_RES := preload("res://data/units/deus_medium_tank.tres")
const UNIT_ARES_RES := preload("res://data/units/ares_assault_bot.tres")

const SPRITE_RECON: String = "res://assets/processed/deus/units/deus_recon_drone.png"
const SPRITE_BOT: String = "res://assets/processed/deus/units/deus_combat_bot.png"
const SPRITE_TANK: String = "res://assets/processed/deus/vehicles/deus_medium_tank.png"
const SPRITE_ARES_BOT: String = "res://assets/processed/ares/units/ares_assault_bot.png"
const SPRITE_ARES_MECH: String = "res://assets/processed/ares/units/ares_heavy_mech.png"
const SPRITE_ARES_TANK: String = "res://assets/processed/ares/vehicles/ares_assault_tank.png"
const UNIT_MAINT_RES := preload("res://data/units/deus_maintenance_drone.tres")
const UNIT_MEDEVAC_RES := preload("res://data/units/deus_medevac_helicopter.tres")
const SPRITE_DEUS_MAINT: String = "res://assets/processed/deus/units/deus_maintenance_drone.png"
const SPRITE_DEUS_MEDEVAC: String = "res://assets/processed/deus/vehicles/deus_medevac_helicopter.png"
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")
const MAINT_DRONE_SCRIPT := preload("res://scripts/units/rts_maintenance_drone.gd")
const MEDEVAC_HELI_SCRIPT := preload("res://scripts/units/rts_medevac_helicopter.gd")

var iso_map: Node2D = null
var rts_camera: Camera2D = null
var economy: Node = null
var buildings_layer: Node2D = null
var units_layer: Node2D = null
var building_manager: Node2D = null
var selection_manager: Node2D = null
var mining_system: Node2D = null
var diplomacy_manager: Node = null
var market_research: Node = null
var progression_tree: Node = null
var category_dock: Control = null
var building_context_menu: Control = null
var offscreen_indicators: Control = null
var pause_menu: CanvasLayer = null
var squad_bar: PanelContainer = null
var radar_widget: Control = null
var mission_debrief: Node = null

var has_mining_cave: bool = false
var has_diplomatic_tower: bool = false
var has_bank: bool = false
var has_research_center: bool = false
var has_financial_market: bool = false
var diplomatic_tower_node: Node2D = null

var _hud_layer: CanvasLayer = null
var _res_label: Label = null
var _status_label: Label = null
var _diplomacy_panel: PanelContainer = null
var _diplomacy_btn: Button = null
var _finance_panel: PanelContainer = null
var _market_event_label: Label = null
var _market_prices_label: Label = null
var _countdown_label: Label = null
var _dispatch_box: VBoxContainer = null
var _dispatch_report_label: Label = null
var _dispatch_proposal_label: Label = null
var _faction_labels: Dictionary = {}
var _reinforce_btns: Dictionary = {}

# === سيناريو الدفاع عن المنشآت الحيوية (المرحلة الخامسة) ===
const REQUIRED_CRITICAL_FACILITIES: int = 3
var _critical_buildings: Array[Node2D] = []
var _critical_building_ids: Dictionary = {}
var _waves_triggered: int = 0
var _waves_spawned: int = 0
var _pending_wave_index: int = 0
var _wave_warning_timer: float = 0.0
var _ares_raiders: Array[Node2D] = []
var _maint_drone: Node2D = null
var _medevac_heli: Node2D = null
var _research_center_node: Node2D = null
var _xp_total: int = 0
var _recycled_total: int = 0
var _scenario_won: bool = false

var _defense_panel: PanelContainer = null
var _def_facilities_lbl: Label = null
var _def_wave_lbl: Label = null
var _def_drone_lbl: Label = null
var _def_medevac_lbl: Label = null
var _victory_panel: PanelContainer = null


func _ready() -> void:
	_setup_systems()
	_spawn_starter_base()
	_build_hud()
	_refresh_diplomacy_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_D:
				_toggle_diplomacy_panel()
			elif key.keycode == KEY_B:
				_toggle_finance_panel()


func _setup_systems() -> void:
	iso_map = ISO_MAP_SCRIPT.new() as Node2D
	iso_map.name = "RTSIsoMap"
	iso_map.set("arena_plate_path", "res://assets/environment/terrain/arena_ares_iron_front.png")
	iso_map.set("arena_rim_color", Color("#FB923C"))
	add_child(iso_map)

	economy = ECONOMY_SCRIPT.new()
	economy.name = "RTSEconomyManager"
	add_child(economy)
	economy.call("setup_initial", 220, 820)
	economy.connect("resources_changed", _on_resources_changed)

	buildings_layer = Node2D.new()
	buildings_layer.name = "BuildingsLayer"
	buildings_layer.y_sort_enabled = true
	add_child(buildings_layer)

	units_layer = Node2D.new()
	units_layer.name = "UnitsLayer"
	units_layer.y_sort_enabled = true
	add_child(units_layer)

	mining_system = MINING_SCRIPT.new() as Node2D
	mining_system.name = "RTSMiningSystem"
	mining_system.connect("rare_elements_changed", _on_rare_changed)
	mining_system.connect("shipment_delivered", func(amt: int, _cave: Node2D) -> void:
		if market_research != null:
			market_research.call("on_mining_shipment_delivered", amt)
	)
	add_child(mining_system)

	market_research = MARKET_RESEARCH_SCRIPT.new()
	market_research.name = "RTSMarketResearchSystem"
	market_research.call("bind_refs", economy, mining_system)
	market_research.connect("finance_updated", _on_finance_updated)
	market_research.connect("system_notice", _on_status_message)
	add_child(market_research)

	diplomacy_manager = DIPLOMACY_SCRIPT.new()
	diplomacy_manager.name = "RTSDiplomacyManager"
	diplomacy_manager.connect("relations_changed", _on_relations_changed)
	diplomacy_manager.connect("diplomatic_event_logged", _on_status_message)
	diplomacy_manager.connect("dispatch_ready", _on_dispatch_ready)
	diplomacy_manager.connect("dispatch_resolved", _on_dispatch_resolved)
	diplomacy_manager.connect("reinforcement_dispatched", _on_allied_reinforcement_dispatched)
	add_child(diplomacy_manager)

	building_manager = BUILDING_MGR_SCRIPT.new() as Node2D
	building_manager.name = "RTSBuildingManager"
	building_manager.set("iso_map", iso_map)
	building_manager.set("economy", economy)
	building_manager.set("buildings_layer", buildings_layer)
	building_manager.set("units_layer", units_layer)
	building_manager.connect("building_placed", _on_building_placed)
	building_manager.connect("status_message", _on_status_message)
	add_child(building_manager)
	diplomacy_manager.call("bind_telemetry_sources", economy, mining_system, building_manager)

	progression_tree = PROGRESSION_SCRIPT.new()
	progression_tree.name = "RTSProgressionTree"
	progression_tree.call("bind_systems", building_manager, economy, mining_system, market_research)
	progression_tree.connect("notice_emitted", _on_status_message)
	progression_tree.connect("tree_updated", _on_tree_updated)
	add_child(progression_tree)

	selection_manager = SELECTION_MGR_SCRIPT.new() as Node2D
	selection_manager.name = "RTSSelectionManager"
	selection_manager.set("iso_map", iso_map)
	selection_manager.set("units_container", units_layer)
	add_child(selection_manager)

	rts_camera = RTS_CAMERA_SCRIPT.new() as Camera2D
	rts_camera.name = "RTSCamera"
	add_child(rts_camera)
	var bounds: Rect2 = iso_map.call("get_map_world_bounds")
	rts_camera.call("configure_bounds", bounds, iso_map.call("cell_to_world", Vector2i(6, 6)))


func _spawn_starter_base() -> void:
	var hq: Node2D = building_manager.call("place_building", BLD_CC_RES, Vector2i(4, 4), false)
	if hq != null:
		mining_system.call("set_hq_node", hq)

	# قوة دفاعية ابتدائية متوازنة: 1 دبابة + 1 روبوت قتالي + 1 درون صيانة
	_spawn_deus_unit(UNIT_TANK_RES, SPRITE_TANK, Vector2i(7, 5))
	_spawn_deus_unit(UNIT_BOT_RES, SPRITE_BOT, Vector2i(5, 7))

	_maint_drone = MAINT_DRONE_SCRIPT.new() as Node2D
	_maint_drone.name = "RTSMaintenanceDrone"
	var drone_pos: Vector2 = iso_map.call("cell_to_world", Vector2i(3, 5))
	_maint_drone.position = drone_pos
	_maint_drone.set("home_pos", drone_pos)
	units_layer.add_child(_maint_drone)

	_medevac_heli = MEDEVAC_HELI_SCRIPT.new() as Node2D
	_medevac_heli.name = "RTSMedevacHelicopter"
	var heli_pos: Vector2 = iso_map.call("cell_to_world", Vector2i(2, 6))
	_medevac_heli.position = heli_pos
	_medevac_heli.set("home_pos", heli_pos)
	_medevac_heli.set("hq_node", hq)
	_medevac_heli.connect("unit_recycled", _on_medevac_unit_recycled)
	units_layer.add_child(_medevac_heli)


func _spawn_deus_unit(
	res: Resource,
	sprite_p: String,
	cell: Vector2i,
	c_scale: float = 0.0,
	off_y: float = -10.0
) -> Node2D:
	var unit := COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	unit.set("unit_data", res)
	unit.set("faction_id", "deus")
	unit.set("sprite_path", sprite_p)
	unit.set("sprite_offset_y", off_y)
	if c_scale > 0.0:
		unit.set("custom_sprite_scale", c_scale)
	unit.position = iso_map.call("cell_to_world", cell)
	var brain := COMBAT_BRAIN_SCRIPT.new()
	brain.name = "RTSAvatarBrain"
	unit.add_child(brain)
	units_layer.add_child(unit)
	return unit


func _spawn_ares_raider(cell: Vector2i, max_s: float = 100.0, archetype: String = "bot") -> Node2D:
	var raider := COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	raider.set("faction_id", "ares")
	raider.set("permanent_neutralize_on_zero", true)
	raider.set("native_faces_right", false)
	match archetype:
		"tank":
			raider.set("unit_data", UNIT_TANK_RES)
			raider.set("sprite_path", SPRITE_ARES_TANK)
			raider.set("custom_sprite_scale", 0.175)
			raider.set("sprite_offset_y", -12.0)
		"mech":
			raider.set("unit_data", UNIT_ARES_RES)
			raider.set("sprite_path", SPRITE_ARES_MECH)
			raider.set("custom_sprite_scale", 0.165)
			raider.set("sprite_offset_y", -24.0)
			raider.set("attack_disruption", 26.0)
		_:
			raider.set("unit_data", UNIT_ARES_RES)
			raider.set("sprite_path", SPRITE_ARES_BOT)
			raider.set("custom_sprite_scale", 0.135)
			raider.set("sprite_offset_y", -22.0)
	raider.position = iso_map.call("cell_to_world", cell)
	var brain := COMBAT_BRAIN_SCRIPT.new()
	brain.name = "RTSAvatarBrain"
	brain.set("vision_range", 620.0)
	brain.set("target_buildings", true)
	raider.add_child(brain)
	units_layer.add_child(raider)
	if max_s > 100.0:
		raider.set("max_sync", max_s)
		raider.set("sync_level", max_s)
	_ares_raiders.append(raider)
	return raider


func _schedule_wave(wave_idx: int) -> void:
	if _scenario_won or wave_idx <= _waves_triggered:
		return
	_waves_triggered = wave_idx
	_pending_wave_index = wave_idx
	_wave_warning_timer = 10.0
	_on_status_message("⚠️ تحذير: موجة تعطيل ARES #%d قادمة خلال 10 ثوانٍ لاستهداف المنشآت!" % wave_idx)


func _spawn_wave(wave_idx: int) -> void:
	_waves_spawned = maxi(_waves_spawned, wave_idx)
	match wave_idx:
		1:
			_spawn_ares_raider(Vector2i(18, 6), 100.0, "bot")
			_spawn_ares_raider(Vector2i(18, 9), 100.0, "bot")
		2:
			_spawn_ares_raider(Vector2i(6, 18), 100.0, "bot")
			_spawn_ares_raider(Vector2i(18, 11), 100.0, "bot")
			_spawn_ares_raider(Vector2i(17, 15), 155.0, "mech")
		_:
			_spawn_ares_raider(Vector2i(18, 6), 100.0, "bot")
			_spawn_ares_raider(Vector2i(18, 10), 100.0, "bot")
			_spawn_ares_raider(Vector2i(6, 18), 160.0, "mech")
			_spawn_ares_raider(Vector2i(16, 16), 175.0, "tank")
	_on_status_message("⚔️ بدأت موجة ARES #%d — دافع عن المنشآت واستعن بدرون الصيانة!" % wave_idx)


func _on_building_placed(building: Node2D, building_id: String, _cell: Vector2i) -> void:
	if building.has_signal("building_double_clicked"):
		building.connect("building_double_clicked", _on_building_double_clicked)

	# خصم التكلفة المالية لكل منشأة جديدة تُبنى (باستثناء مركز القيادة الابتدائي)
	if building_id != "deus_command_center" and progression_tree != null and market_research != null:
		var c_cost: int = int(progression_tree.call("get_building_credit_cost", building_id))
		if c_cost > 0:
			market_research.call("spend_credits", c_cost, "بناء " + str(building.call("get_display_name_ar")))

	if building_id == "deus_mining_cave":
		has_mining_cave = true
		mining_system.call("register_mining_cave", building)
		_on_status_message("⛏️ تم تشغيل كهف تعدين العناصر النادرة — انطلقت طائرة النقل الآلية نحو مركز القيادة.")
	elif building_id == "deus_diplomatic_tower":
		has_diplomatic_tower = true
		diplomatic_tower_node = building
		if building.has_signal("alert_badge_clicked"):
			building.connect("alert_badge_clicked", _on_tower_badge_clicked)
		if _diplomacy_btn != null:
			_diplomacy_btn.disabled = false
		if diplomacy_manager != null:
			# تفعيل دورة التقارير كل 3 دقائق (180 ثانية) مع تقرير افتتاحي فوري لمتابعة الحالة
			diplomacy_manager.call("start_periodic_briefings", true)
		_on_status_message("🏛️ تم تفعيل برج الخارجية — ستظهر علامة (?) فوق البرج كل 3 دقائق لمتابعة الاحتياطي والاتفاقيات المقترحة.")
	elif building_id == "deus_bank":
		has_bank = true
		market_research.call("register_building_id", building_id)
		_refresh_finance_ui()
	elif building_id == "deus_research_center":
		has_research_center = true
		_research_center_node = building
		if _medevac_heli != null and is_instance_valid(_medevac_heli):
			_medevac_heli.call("set_research_center", building)
		market_research.call("register_building_id", building_id)
		_refresh_finance_ui()
	elif building_id == "deus_financial_market":
		has_financial_market = true
		market_research.call("register_building_id", building_id)
		_refresh_finance_ui()
	if category_dock != null:
		category_dock.call("refresh_all_menus")

	if building_id in ["deus_mining_cave", "deus_diplomatic_tower", "deus_bank", "deus_research_center"]:
		if not _critical_building_ids.has(building_id):
			_critical_building_ids[building_id] = true
			_critical_buildings.append(building)
			var cnt: int = mini(_critical_buildings.size(), REQUIRED_CRITICAL_FACILITIES)
			if cnt >= 1 and cnt <= 3:
				_schedule_wave(cnt)


func _on_building_double_clicked(building: Node2D) -> void:
	if category_dock != null:
		category_dock.call("close_all_menus")
	if building_context_menu != null:
		building_context_menu.call("open_for_building", building)


func _on_context_bank_action(action_id: String) -> void:
	if market_research == null:
		return
	if action_id == "deposit":
		market_research.call("start_quantum_deposit", 120)
	elif action_id == "loan":
		market_research.call("take_war_credit", 150)


func _on_context_market_action(action_id: String) -> void:
	if market_research == null:
		return
	match action_id:
		"sell_rare": market_research.call("market_sell_rare_pack")
		"sell_alloys": market_research.call("market_sell_alloys_pack")
		"buy_alloys": market_research.call("market_buy_alloys_pack")
		"buy_data": market_research.call("market_buy_data_pack")


func _on_tree_updated() -> void:
	_update_res_text()
	_refresh_finance_ui()
	if category_dock != null:
		category_dock.call("refresh_all_menus")
	if building_context_menu != null:
		building_context_menu.call("refresh_active")


func _on_dock_build_requested(building_id: String) -> void:
	var chk: Dictionary = progression_tree.call("check_building_unlock", building_id)
	if not bool(chk["unlocked"]):
		_on_status_message("🔒 " + str(chk["reason"]))
		return
	var map_res: Dictionary = {
		"deus_power_plant": BLD_PP_RES,
		"deus_unit_factory": BLD_UF_RES,
		"deus_mining_cave": BLD_CAVE_RES,
		"deus_bank": BLD_BANK_RES,
		"deus_research_center": BLD_RESEARCH_RES,
		"deus_financial_market": BLD_MARKET_RES,
		"deus_diplomatic_tower": BLD_TOWER_RES,
	}
	var res: Resource = map_res.get(building_id) as Resource
	if res != null:
		building_manager.call("start_placement", res)


func _on_dock_produce_unit_requested(unit_id: String) -> void:
	var chk: Dictionary = progression_tree.call("check_unit_unlock", unit_id)
	if not bool(chk["unlocked"]):
		_on_status_message("🔒 " + str(chk["reason"]))
		return
	var c_cost: int = int(progression_tree.call("get_unit_credit_cost", unit_id))
	if not bool(market_research.call("can_afford_credits", c_cost)):
		_on_status_message("الرصيد المالي غير كافٍ (%d$)." % c_cost)
		return

	if unit_id in ["deus_civilian_engineer", "deus_civilian_drone", "deus_maintenance_drone", "deus_medevac_helicopter"]:
		var factory: Node2D = building_manager.call("get_first_factory") as Node2D if building_manager != null else null
		if factory == null and unit_id in ["deus_maintenance_drone", "deus_medevac_helicopter"]:
			_on_status_message("🏭 يجب بناء مصنع الوحدات أولاً! القلعة لا تنتج الوحدات.")
			return
		var is_maint: bool = (unit_id == "deus_civilian_engineer" or unit_id == "deus_maintenance_drone")
		var a_cost: int = 40 if is_maint else 50
		if not bool(economy.call("spend_alloys", a_cost)):
			_on_status_message("المعادن غير كافية لإنتاج وحدة الدعم (%d 🔩)." % a_cost)
			return
		market_research.call("spend_credits", c_cost, "إنتاج وحدة دعم DEUS: " + unit_id)
		var u: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
		u.name = "%s_%d" % [unit_id, units_layer.get_child_count() + 1]
		u.set("unit_data", UNIT_MAINT_RES if is_maint else UNIT_MEDEVAC_RES)
		u.set("faction_id", "deus")
		u.set("sprite_path", SPRITE_DEUS_MAINT if is_maint else SPRITE_DEUS_MEDEVAC)
		var spawn_pos: Vector2 = iso_map.call("cell_to_world", Vector2i(5, 5))
		if factory != null and is_instance_valid(factory):
			spawn_pos = factory.call("get_spawn_world_pos")
			if iso_map != null:
				spawn_pos = iso_map.call("clamp_world_position", spawn_pos)
		else:
			spawn_pos += Vector2(randf_range(-40.0, 40.0), randf_range(-20.0, 35.0))
		u.position = spawn_pos
		var br: Node = COMBAT_BRAIN_SCRIPT.new()
		br.name = "RTSAvatarBrain"
		u.add_child(br)
		units_layer.add_child(u)
		if is_maint and mining_system != null:
			mining_system.call("set_yield_multiplier", float(mining_system.get("yield_multiplier")) + 0.10)
			_on_status_message("🛠️ تم إنتاج درون هندسة وتعدين DEUS (+10%% كفاءة تعدين | -" + str(c_cost) + "$).")
		else:
			_on_status_message("🚁 تم إنتاج مروحية إسناد وصيانة DEUS (-" + str(c_cost) + "$).")
	else:
		var spawned: Node2D = null
		match unit_id:
			"deus_recon_drone":
				spawned = building_manager.call("produce_unit", UNIT_RECON_RES, SPRITE_RECON)
			"deus_combat_bot":
				spawned = building_manager.call("produce_unit", UNIT_BOT_RES, SPRITE_BOT)
			"deus_medium_tank":
				spawned = building_manager.call("produce_unit", UNIT_TANK_RES, SPRITE_TANK)
		if spawned != null:
			market_research.call("spend_credits", c_cost, "إنتاج وحدة قتالية: " + unit_id)

	if category_dock != null:
		category_dock.call("refresh_all_menus")


func _on_dock_skill_requested(skill_id: String) -> void:
	progression_tree.call("research_skill", skill_id)


func _on_dock_upgrade_requested(building_id: String) -> void:
	progression_tree.call("upgrade_building", building_id)


func _toggle_finance_panel() -> void:
	if _finance_panel != null:
		_finance_panel.visible = not _finance_panel.visible
		if _finance_panel.visible:
			_refresh_finance_ui()


func _on_finance_updated(_credits: int, _event_ar: String) -> void:
	_update_res_text()
	_refresh_finance_ui()


func _refresh_finance_ui() -> void:
	if market_research == null:
		return
	if _market_event_label != null:
		_market_event_label.text = "📰 " + str(market_research.get("current_market_event_ar"))
	if _market_prices_label != null:
		_market_prices_label.text = "الأسعار: 50 معدن=%d$ | 20 DATA=%d$ | 10 نادر=%d$" % [
			int(market_research.get("alloy_price")),
			int(market_research.get("data_price")),
			int(market_research.get("rare_price")),
		]


func _process(delta: float) -> void:
	if _countdown_label != null and diplomacy_manager != null and has_diplomatic_tower:
		if bool(diplomacy_manager.call("has_pending_dispatch")):
			_countdown_label.text = "❓ يوجد تقرير احتياطي ومقترح اتفاقية جاهز للمراجعة!"
		else:
			var rem: int = ceili(float(diplomacy_manager.call("get_seconds_until_next_dispatch")))
			var mins: int = floori(float(rem) / 60.0)
			var secs: int = rem % 60
			_countdown_label.text = "⏱️ التقرير الدوري القادم (?): %02d:%02d" % [mins, secs]
	if _wave_warning_timer > 0.0:
		_wave_warning_timer = maxf(0.0, _wave_warning_timer - delta)
		if _wave_warning_timer <= 0.0 and _pending_wave_index > _waves_spawned:
			_spawn_wave(_pending_wave_index)
	if _diplomacy_panel != null and _diplomacy_panel.visible:
		_refresh_diplomacy_ui()
	_refresh_defense_hud()
	_check_stage5_victory()


func _on_tower_badge_clicked(_b: Node2D) -> void:
	if _diplomacy_panel != null:
		_diplomacy_panel.visible = true
		_refresh_diplomacy_ui()


func _on_dispatch_ready(dispatch: Dictionary) -> void:
	if diplomatic_tower_node != null and is_instance_valid(diplomatic_tower_node):
		diplomatic_tower_node.call("set_alert_badge", true, "?", Color("#FDE047"))
	if _diplomacy_btn != null:
		_diplomacy_btn.text = "❓ مجلس الدبلوماسية [تقرير جديد]"
	if _dispatch_box != null:
		_dispatch_box.visible = true
	if _dispatch_report_label != null:
		_dispatch_report_label.text = str(dispatch.get("buildings_report_ar", ""))
	if _dispatch_proposal_label != null:
		var prop: Dictionary = dispatch.get("proposal", {}) as Dictionary
		_dispatch_proposal_label.text = "📜 %s\n%s" % [str(prop.get("title_ar", "")), str(prop.get("details_ar", ""))]


func _on_dispatch_resolved(_accepted: bool, msg: String) -> void:
	if diplomatic_tower_node != null and is_instance_valid(diplomatic_tower_node):
		diplomatic_tower_node.call("set_alert_badge", false)
	if _diplomacy_btn != null:
		_diplomacy_btn.text = "🏛️ مجلس الدبلوماسية [D]"
	if _dispatch_box != null:
		_dispatch_box.visible = false
	_on_status_message(msg)
	_refresh_diplomacy_ui()
	_update_res_text()


func _toggle_diplomacy_panel() -> void:
	if not has_diplomatic_tower:
		_on_status_message("ابنِ برج العلاقات الخارجية والسياسية أولاً لفتح مجلس الدبلوماسية!")
		return
	if _diplomacy_panel != null:
		_diplomacy_panel.visible = not _diplomacy_panel.visible


func _apply_mobile_hud_polish(hud_root: Control, top_bar: Control) -> void:
	if not is_inside_tree():
		return
	PLATFORM.apply_hud_mobile_readability(hud_root, top_bar)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "MiningDiplomacyHUD"
	_hud_layer.layer = 16
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)
	CLASSIC_FRAME.mount_outer_frame(root, Color("#C8A45D"))

	var style := CLASSIC_FRAME.make_classic_panel_style(Color("#C8A45D"), 0.92, false)

	# الشريط العلوي
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 10.0
	top.offset_top = 6.0
	top.offset_right = -10.0
	top.offset_bottom = 44.0
	top.add_theme_stylebox_override("panel", style)
	root.add_child(top)

	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	top.add_child(th)

	var title := Label.new()
	title.text = "DEUS EX CODE — التعدين النادر والعلاقات الخارجية والسياسية"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color("#00D4FF"))
	th.add_child(title)

	_res_label = Label.new()
	_res_label.add_theme_font_size_override("font_size", 12)
	th.add_child(_res_label)
	_update_res_text()

	var back_btn := Button.new()
	back_btn.text = "◀ المرحلة 3"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.pressed.connect(func() -> void:
		var tree: SceneTree = get_tree()
		if tree != null and ResourceLoader.exists("res://scenes/battlefield/mission_05_unknown_code.tscn"):
			tree.change_scene_to_file("res://scenes/battlefield/mission_05_unknown_code.tscn")
	)
	th.add_child(back_btn)
	FLOW.make_map_button(th)

	var next_s4_btn := Button.new()
	next_s4_btn.name = "NextStage04Button"
	next_s4_btn.text = "🌿 المرحلة 5 ▶"
	next_s4_btn.focus_mode = Control.FOCUS_NONE
	next_s4_btn.pressed.connect(func() -> void:
		FLOW.open_gaia_mission(get_tree())
	)
	th.add_child(next_s4_btn)

	var hero_bridge: Node = HERO_BRIDGE_SCRIPT.new()
	hero_bridge.name = "RTSHeroStageBridge"
	add_child(hero_bridge)
	var hero_ref: Node2D = hero_bridge.call("mount", iso_map, units_layer, rts_camera, Vector2i(5, 6), th)

	var bg_layer: CanvasLayer = REACTIVE_BG_SCRIPT.new() as CanvasLayer
	bg_layer.name = "RTSReactiveBackdrop"
	bg_layer.set("default_bg_id", "ares_iron_front")
	add_child(bg_layer)
	bg_layer.call("bind_targets", rts_camera, hero_ref)

	var protocol: Node2D = PROTOCOL_SCRIPT.new() as Node2D
	protocol.name = "RTSFactionProtocol"
	add_child(protocol)
	protocol.call("configure", "deus", units_layer, buildings_layer, null, rts_camera)
	protocol.call("mount_ui", th, root)

	var audio_deck: Node = AUDIO_DECK_SCRIPT.new()
	audio_deck.name = "RTSAudioDeck"
	add_child(audio_deck)
	audio_deck.call("mount_ui", th, root)
	audio_deck.call("bind_stage_signals", building_manager, selection_manager, progression_tree, hero_ref)

	offscreen_indicators = OFFSCREEN_SCRIPT.new() as Control
	offscreen_indicators.name = "RTSOffscreenIndicators"
	root.add_child(offscreen_indicators)
	offscreen_indicators.call("configure", rts_camera, units_layer, buildings_layer, "deus")
	offscreen_indicators.call("set_auto_track_enemies", "ares", "موجة ARES", Color("#EF4444"), "⚔")

	radar_widget = RADAR_SCRIPT.mount_collapsible_radar(
		root, th, iso_map, units_layer, buildings_layer, rts_camera, selection_manager, null, "bottom_right", 48.0, false
	)

	squad_bar = SQUAD_BAR_SCRIPT.new() as PanelContainer
	root.add_child(squad_bar)
	squad_bar.call("bind_selection_manager", selection_manager, -52.0)

	pause_menu = PAUSE_MENU_SCRIPT.new() as CanvasLayer
	add_child(pause_menu)
	pause_menu.call("mount", th, building_manager, "المرحلة 3: التعدين والعلاقات")

	PLATFORM.apply_window_ui_scale(get_tree())
	var mobile_overlay: CanvasLayer = MOBILE_OVERLAY_SCRIPT.new() as CanvasLayer
	add_child(mobile_overlay)
	mobile_overlay.call("mount", {
		"camera": rts_camera,
		"selection_manager": selection_manager,
		"building_manager": building_manager,
		"hero_node": hero_ref,
	})
	call_deferred("_apply_mobile_hud_polish", root, th.get_parent() as Control)

	mission_debrief = DEBRIEF_SCRIPT.new()
	mission_debrief.name = "RTSMissionDebrief"
	add_child(mission_debrief)
	mission_debrief.call("configure", "stage_03_economy_diplomacy", units_layer, 360.0)

	# قائمة الصور المصغّرة والترقية عند النقر المزدوج على أي منشأة
	building_context_menu = CONTEXT_MENU_SCRIPT.new() as Control
	building_context_menu.name = "RTSBuildingContextMenu"
	building_context_menu.set("progression_tree", progression_tree)
	building_context_menu.set("market_research", market_research)
	building_context_menu.set("mining_system", mining_system)
	building_context_menu.connect("produce_unit_requested", _on_dock_produce_unit_requested)
	building_context_menu.connect("build_building_requested", _on_dock_build_requested)
	building_context_menu.connect("skill_research_requested", _on_dock_skill_requested)
	building_context_menu.connect("building_upgrade_requested", _on_dock_upgrade_requested)
	building_context_menu.connect("bank_action_requested", _on_context_bank_action)
	building_context_menu.connect("market_action_requested", _on_context_market_action)
	building_context_menu.connect("open_diplomacy_requested", _toggle_diplomacy_panel)
	root.add_child(building_context_menu)

	# لوحة مجلس العلاقات الخارجية والسياسية (تُفتح بعد بناء البرج أو النقر على علامة ?)
	_diplomacy_panel = PanelContainer.new()
	_diplomacy_panel.name = "DiplomacyCouncilPanel"
	_diplomacy_panel.visible = false
	_diplomacy_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_diplomacy_panel.offset_left = -385.0
	_diplomacy_panel.offset_top = 52.0
	_diplomacy_panel.offset_right = -10.0
	_diplomacy_panel.offset_bottom = 610.0
	_diplomacy_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_diplomacy_panel)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	_diplomacy_panel.add_child(dv)

	var dt := Label.new()
	dt.text = "🏛️ مجلس العلاقات الخارجية والسياسية (2189)"
	dt.add_theme_font_size_override("font_size", 13)
	dt.add_theme_color_override("font_color", Color("#38BDF8"))
	dv.add_child(dt)

	var timer_row := HBoxContainer.new()
	timer_row.add_theme_constant_override("separation", 6)
	dv.add_child(timer_row)

	_countdown_label = Label.new()
	_countdown_label.text = "⏱️ التقرير الدوري القادم (?): 03:00"
	_countdown_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_countdown_label.add_theme_font_size_override("font_size", 10)
	_countdown_label.add_theme_color_override("font_color", Color("#FDE047"))
	timer_row.add_child(_countdown_label)

	var now_btn := Button.new()
	now_btn.text = "🔔 تحديث الآن"
	now_btn.focus_mode = Control.FOCUS_NONE
	now_btn.pressed.connect(func() -> void:
		if diplomacy_manager != null and has_diplomatic_tower:
			diplomacy_manager.call("trigger_dispatch_now")
	)
	timer_row.add_child(now_btn)

	# صندوق التقرير المدمج (احتياطي العناصر والمباني + الاتفاقية المقترحة من الدول/الفصائل)
	_dispatch_box = VBoxContainer.new()
	_dispatch_box.name = "DispatchBox"
	_dispatch_box.visible = false
	_dispatch_box.add_theme_constant_override("separation", 4)
	dv.add_child(_dispatch_box)

	_dispatch_report_label = Label.new()
	_dispatch_report_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dispatch_report_label.add_theme_font_size_override("font_size", 10)
	_dispatch_report_label.add_theme_color_override("font_color", Color("#00FFA3"))
	_dispatch_box.add_child(_dispatch_report_label)

	_dispatch_proposal_label = Label.new()
	_dispatch_proposal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dispatch_proposal_label.add_theme_font_size_override("font_size", 11)
	_dispatch_proposal_label.add_theme_color_override("font_color", Color("#F8FAFC"))
	_dispatch_box.add_child(_dispatch_proposal_label)

	var decide_row := HBoxContainer.new()
	decide_row.add_theme_constant_override("separation", 8)
	_dispatch_box.add_child(decide_row)

	var acc_btn := Button.new()
	acc_btn.text = "✅ قبول الاتفاقية"
	acc_btn.focus_mode = Control.FOCUS_NONE
	acc_btn.pressed.connect(func() -> void:
		var res: Dictionary = diplomacy_manager.call("resolve_pending_dispatch", true)
		if not bool(res.get("ok")):
			_on_status_message(str(res.get("msg", "")))
	)
	decide_row.add_child(acc_btn)

	var dec_btn := Button.new()
	dec_btn.text = "❌ رفض المقترح"
	dec_btn.focus_mode = Control.FOCUS_NONE
	dec_btn.pressed.connect(func() -> void:
		diplomacy_manager.call("resolve_pending_dispatch", false)
	)
	decide_row.add_child(dec_btn)

	dv.add_child(HSeparator.new())

	for fid: String in ["oracle", "gaia", "ares", "prometheus"]:
		var fl := Label.new()
		fl.add_theme_font_size_override("font_size", 11)
		dv.add_child(fl)
		_faction_labels[fid] = fl

	var actions: Array[Dictionary] = [
		{"id": "oracle_data_accord", "label": "🔮 اتفاقية بيانات ORACLE (15 نادر -> +40 DATA)"},
		{"id": "gaia_eco_pact", "label": "🌿 ميثاق GAIA البيئي (80 معدن -> +35% تعدين)"},
		{"id": "ares_ceasefire", "label": "⚔️ هدنة تكتيكية مع ARES (100 معدن -> +35 علاقة)"},
		{"id": "prometheus_tech_exchange", "label": "🔥 تبادل تقني PROMETHEUS (20 نادر -> +150 معدن +30 DATA)"},
	]
	for act: Dictionary in actions:
		var ab := Button.new()
		ab.text = str(act["label"])
		ab.focus_mode = Control.FOCUS_NONE
		var aid: String = str(act["id"])
		ab.pressed.connect(func() -> void:
			var res: Dictionary = diplomacy_manager.call("execute_action", aid, economy, mining_system)
			_on_status_message(str(res.get("msg", "")))
			_refresh_diplomacy_ui()
			_update_res_text()
		)
		dv.add_child(ab)

	dv.add_child(HSeparator.new())

	var rein_hdr := Label.new()
	rein_hdr.text = "🤝 تعزيزات الفصائل الحليفة"
	rein_hdr.add_theme_font_size_override("font_size", 12)
	rein_hdr.add_theme_color_override("font_color", Color("#00FFA3"))
	dv.add_child(rein_hdr)

	var rein_specs: Array[Dictionary] = [
		{"id": "oracle", "title": "🔮 استدعاء فرقة ليزر ORACLE"},
		{"id": "gaia", "title": "🌿 استدعاء درع GAIA + صيانة"},
		{"id": "prometheus", "title": "🔥 استدعاء فرقة اقتحام PROMETHEUS"},
	]
	for rs: Dictionary in rein_specs:
		var rb := Button.new()
		rb.text = str(rs["title"])
		rb.focus_mode = Control.FOCUS_NONE
		var fid: String = str(rs["id"])
		rb.set_meta("base_title", str(rs["title"]))
		rb.pressed.connect(func() -> void:
			var res: Dictionary = diplomacy_manager.call("request_allied_reinforcement", fid)
			_on_status_message(str(res.get("msg", "")))
			_refresh_diplomacy_ui()
		)
		dv.add_child(rb)
		_reinforce_btns[fid] = rb

	# شريط الأيقونات المنسدلة المستقلة لكل فئة (المنشآت | وسائل القتال | الترقيات والأبحاث | الإشعارات)
	category_dock = DROPDOWN_DOCK_SCRIPT.new() as Control
	category_dock.name = "RTSCategoryDropdownDock"
	category_dock.set("progression_tree", progression_tree)
	category_dock.connect("build_requested", _on_dock_build_requested)
	category_dock.connect("produce_unit_requested", _on_dock_produce_unit_requested)
	category_dock.connect("skill_research_requested", _on_dock_skill_requested)
	category_dock.connect("building_upgrade_requested", _on_dock_upgrade_requested)
	root.add_child(category_dock)
	category_dock.call("refresh_all_menus")
	category_dock.call("push_notification", "ابدأ بشجرة التدرج: ابنِ محطة الطاقة (Tier 1) لفتح كهف التعدين ومصنع الوحدات.")

	# لوحة سيناريو الدفاع عن المنشآت ودور درون الصيانة (أعلى اليسار تحت الشريط العلوي)
	_defense_panel = PanelContainer.new()
	_defense_panel.name = "DefenseScenarioPanel"
	_defense_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_defense_panel.offset_left = 10.0
	_defense_panel.offset_top = 52.0
	_defense_panel.offset_right = 355.0
	_defense_panel.offset_bottom = 180.0
	_defense_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_defense_panel)

	var def_v := VBoxContainer.new()
	def_v.add_theme_constant_override("separation", 4)
	_defense_panel.add_child(def_v)

	var def_title := Label.new()
	def_title.text = "🛡️ درع البناء — الدفاع عن المنشآت"
	def_title.add_theme_font_size_override("font_size", 12)
	def_title.add_theme_color_override("font_color", Color("#00D4FF"))
	def_v.add_child(def_title)

	_def_facilities_lbl = Label.new()
	_def_facilities_lbl.add_theme_font_size_override("font_size", 11)
	def_v.add_child(_def_facilities_lbl)

	_def_wave_lbl = Label.new()
	_def_wave_lbl.add_theme_font_size_override("font_size", 11)
	def_v.add_child(_def_wave_lbl)

	_def_drone_lbl = Label.new()
	_def_drone_lbl.add_theme_font_size_override("font_size", 11)
	_def_drone_lbl.add_theme_color_override("font_color", Color("#00FFA3"))
	def_v.add_child(_def_drone_lbl)

	_def_medevac_lbl = Label.new()
	_def_medevac_lbl.add_theme_font_size_override("font_size", 11)
	_def_medevac_lbl.add_theme_color_override("font_color", Color("#38BDF8"))
	def_v.add_child(_def_medevac_lbl)

	# لوحة النصر عند إكمال المنشآت الحيوية الثلاث وصد الموجات
	_victory_panel = PanelContainer.new()
	_victory_panel.name = "Stage5VictoryPanel"
	_victory_panel.visible = false
	_victory_panel.set_anchors_preset(Control.PRESET_CENTER)
	_victory_panel.offset_left = -220.0
	_victory_panel.offset_top = -95.0
	_victory_panel.offset_right = 220.0
	_victory_panel.offset_bottom = 95.0
	_victory_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_victory_panel)

	var vic_v := VBoxContainer.new()
	vic_v.alignment = BoxContainer.ALIGNMENT_CENTER
	vic_v.add_theme_constant_override("separation", 10)
	_victory_panel.add_child(vic_v)

	var vic_t := Label.new()
	vic_t.text = "✅ اكتملت المنشآت الحيوية وانتصر الدفاع!"
	vic_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vic_t.add_theme_font_size_override("font_size", 16)
	vic_t.add_theme_color_override("font_color", Color("#00FFA3"))
	vic_v.add_child(vic_t)

	var vic_sub := Label.new()
	vic_sub.text = "تزامنت الشبكة بنجاح وصمدت أمام موجات ARES."
	vic_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vic_sub.add_theme_font_size_override("font_size", 12)
	vic_v.add_child(vic_sub)

	var vic_btns := HBoxContainer.new()
	vic_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	vic_btns.add_theme_constant_override("separation", 12)
	vic_v.add_child(vic_btns)

	var vic_next := Button.new()
	vic_next.text = "🌿 المرحلة 7 — التوازن الحيوي"
	vic_next.focus_mode = Control.FOCUS_NONE
	vic_next.pressed.connect(func() -> void:
		FLOW.open_gaia_mission(get_tree())
	)
	vic_btns.add_child(vic_next)

	var vic_map := Button.new()
	vic_map.text = "🗺️ خريطة القطاعات"
	vic_map.focus_mode = Control.FOCUS_NONE
	vic_map.pressed.connect(func() -> void:
		FLOW.return_to_sector_map(get_tree())
	)
	vic_btns.add_child(vic_map)

	CLASSIC_FRAME.style_hud_buttons(root, Color("#C8A45D"))
	_refresh_defense_hud()


func _active_raiders_count() -> int:
	var cnt: int = 0
	for r: Node2D in _ares_raiders:
		if r != null and is_instance_valid(r) and not bool(r.get("is_in_standby")):
			cnt += 1
	return cnt


func _lowest_critical_readiness_pct() -> int:
	if _critical_buildings.is_empty():
		return 100
	var lowest: int = 100
	for b: Node2D in _critical_buildings:
		if b != null and is_instance_valid(b) and b.has_method("get_readiness_pct"):
			lowest = mini(lowest, int(b.call("get_readiness_pct")))
	return lowest


func _refresh_defense_hud() -> void:
	var built_cnt: int = mini(_critical_buildings.size(), REQUIRED_CRITICAL_FACILITIES)
	if _def_facilities_lbl != null:
		var min_pct: int = _lowest_critical_readiness_pct()
		_def_facilities_lbl.text = "المنشآت الحيوية: %d / %d  (أدنى جاهزية: %d%%)" % [built_cnt, REQUIRED_CRITICAL_FACILITIES, min_pct]
	if _def_wave_lbl != null:
		var active_r: int = _active_raiders_count()
		if _scenario_won:
			_def_wave_lbl.text = "الحالة: ✅ تم صد جميع الموجات"
		elif _wave_warning_timer > 0.0:
			_def_wave_lbl.text = "⚠️ موجة #%d خلال %d ث..." % [_pending_wave_index, ceili(_wave_warning_timer)]
		elif active_r > 0:
			_def_wave_lbl.text = "⚔️ مهاجمون نشطون: %d (موجة %d/3)" % [active_r, _waves_spawned]
		else:
			_def_wave_lbl.text = "الموجات المصدودة: %d / 3" % _waves_spawned
	if _def_drone_lbl != null:
		if _maint_drone != null and is_instance_valid(_maint_drone) and _maint_drone.has_method("get_status_text_ar"):
			_def_drone_lbl.text = "درون الصيانة: " + str(_maint_drone.call("get_status_text_ar"))
		else:
			_def_drone_lbl.text = "درون الصيانة: غير نشط"
	if _def_medevac_lbl != null:
		var heli_ok: bool = _medevac_heli != null and is_instance_valid(_medevac_heli) and _medevac_heli.has_method("get_status_text_ar")
		var heli_st: String = str(_medevac_heli.call("get_status_text_ar")) if heli_ok else "غير نشطة"
		_def_medevac_lbl.text = "مروحية الإسعاف: %s | ⭐ XP: %d | ♻️ %d" % [heli_st, _xp_total, _recycled_total]


func _on_medevac_unit_recycled(tech_name_ar: String, xp_gained: int, alloys_gained: int, data_gained: int, delivered_to_lab: bool) -> void:
	_xp_total += xp_gained
	_recycled_total += 1
	if economy != null and economy.has_method("add_salvage_resources"):
		economy.call("add_salvage_resources", alloys_gained, data_gained)

	var unlocked_new_tech: String = ""
	if delivered_to_lab and market_research != null:
		var techs_dict: Dictionary = market_research.get("unlocked_techs") as Dictionary
		for tk: Variant in techs_dict.keys():
			if not bool(techs_dict[tk]):
				techs_dict[tk] = true
				unlocked_new_tech = str(tk)
				market_research.emit_signal("research_unlocked", unlocked_new_tech, tech_name_ar)
				break
		if unlocked_new_tech.is_empty():
			market_research.call("add_credits", 40, "عائد تحليل تقني متقدم")

	_update_res_text()
	_refresh_finance_ui()
	_refresh_defense_hud()
	if delivered_to_lab:
		_on_status_message("🚁♻️ تم تدوير وحدة عدو في مركز الأبحاث: +%d XP | +%d معدن | +%d DATA | اكتشاف: %s" % [xp_gained, alloys_gained, data_gained, tech_name_ar])
	else:
		_on_status_message("🚁♻️ تم نقل وحدة عدو للقيادة: +%d XP | +%d معدن | +%d DATA (ابنِ مركز الأبحاث لاكتشاف التقنيات)" % [xp_gained, alloys_gained, data_gained])


func _check_stage5_victory() -> void:
	if _scenario_won:
		return
	if _critical_buildings.size() < REQUIRED_CRITICAL_FACILITIES:
		return
	if _waves_spawned < REQUIRED_CRITICAL_FACILITIES or _wave_warning_timer > 0.0:
		return
	if _active_raiders_count() > 0:
		return
	if _lowest_critical_readiness_pct() < 50:
		return

	_scenario_won = true
	if mission_debrief != null:
		mission_debrief.call("attach_to_victory_panel", _victory_panel)
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null and cs.has_method("complete_stage"):
		cs.call("complete_stage", "stage_03_economy_diplomacy")
	if _victory_panel != null:
		_victory_panel.visible = true
	_on_status_message("🏆 نصر تكتيكي: اكتملت المنشآت الثلاث وصمدت الشبكة أمام موجات ARES!")


func _is_cell_occupied_by_unit(cell: Vector2i) -> bool:
	if iso_map == null or units_layer == null:
		return false
	for child: Node in units_layer.get_children():
		if child is Node2D and is_instance_valid(child):
			var c: Vector2i = iso_map.call("world_to_cell", (child as Node2D).global_position)
			if c == cell:
				return true
	return false


func _find_walkable_cell_near(origin: Vector2i, used: Array[Vector2i]) -> Vector2i:
	for radius: int in range(0, 7):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var c := Vector2i(origin.x + dx, origin.y + dy)
				if used.has(c):
					continue
				if iso_map != null and bool(iso_map.call("is_cell_walkable", c)) and not _is_cell_occupied_by_unit(c):
					return c
	return origin + Vector2i(3, 3)


func _on_allied_reinforcement_dispatched(faction_id: String, squad_spec: Dictionary) -> void:
	var units_list: Array = squad_spec.get("units", []) as Array
	var tint_val: Color = squad_spec.get("tint", Color.WHITE) as Color
	var used_cells: Array[Vector2i] = []
	var anchor := Vector2i(8, 7)

	for u_var in units_list:
		var u_spec := u_var as Dictionary
		var kind: String = str(u_spec.get("kind", "bot"))
		var res_obj: Resource = UNIT_BOT_RES
		var sprite_p: String = SPRITE_BOT
		if kind == "tank":
			res_obj = UNIT_TANK_RES
			sprite_p = SPRITE_TANK
		elif kind == "recon":
			res_obj = UNIT_RECON_RES
			sprite_p = SPRITE_RECON

		var has_custom_art: bool = false
		var req_sprite: String = str(u_spec.get("sprite_path", ""))
		if not req_sprite.is_empty() and ResourceLoader.exists(req_sprite):
			sprite_p = req_sprite
			has_custom_art = true

		var c_scale: float = float(u_spec.get("scale", 0.0)) if has_custom_art else 0.0
		var off_y: float = float(u_spec.get("off_y", -10.0)) if has_custom_art else -10.0

		var spawn_cell: Vector2i = _find_walkable_cell_near(anchor, used_cells)
		used_cells.append(spawn_cell)

		var u: Node2D = _spawn_deus_unit(res_obj, sprite_p, spawn_cell, c_scale, off_y)
		if u == null:
			continue
		u.set("visual_faction_id", faction_id)
		if u_spec.has("max_sync"):
			var ms: float = float(u_spec["max_sync"])
			u.set("max_sync", ms)
			u.set("sync_level", ms)
		if u_spec.has("attack_range"):
			u.set("attack_range", float(u_spec["attack_range"]))
		if u_spec.has("attack_disruption"):
			u.set("attack_disruption", float(u_spec["attack_disruption"]))
		if u_spec.has("attack_cooldown"):
			u.set("attack_cooldown", float(u_spec["attack_cooldown"]))
		var final_tint: Color = Color.WHITE if has_custom_art else tint_val
		if u.has_method("set_base_tint"):
			u.call("set_base_tint", final_tint)
		else:
			var sp: Sprite2D = u.get("_sprite") as Sprite2D
			if sp != null:
				sp.modulate = final_tint

	var heal_amt: float = float(squad_spec.get("building_heal", 0.0))
	if heal_amt > 0.0:
		for b: Node in get_tree().get_nodes_in_group("rts_buildings"):
			if b != null and is_instance_valid(b) and str(b.get("faction_id")) == "deus" and b.has_method("repair_sync"):
				b.call("repair_sync", heal_amt)

	var deck: Node = get_tree().get_first_node_in_group("rts_audio_deck") if get_tree() != null else null
	if deck != null and deck.has_method("play_sfx_at"):
		deck.call("play_sfx_at", "upgrade", iso_map.call("cell_to_world", anchor))

	_on_status_message("🤝 وصلت تعزيزات حليفة: %s!" % str(squad_spec.get("title_ar", "دعم حليف")))
	_refresh_diplomacy_ui()


func _refresh_diplomacy_ui() -> void:
	if diplomacy_manager == null:
		return
	var names: Dictionary = diplomacy_manager.get("faction_names_ar")
	for fid: String in ["oracle", "gaia", "ares", "prometheus"]:
		var lbl: Label = _faction_labels.get(fid) as Label
		if lbl != null:
			var sc: int = int(diplomacy_manager.call("get_relation", fid))
			var st: String = str(diplomacy_manager.call("get_status_ar", fid))
			lbl.text = "%s: %d [%s]" % [str(names.get(fid, fid)), sc, st]
			lbl.add_theme_color_override("font_color", Color("#00FFA3") if sc >= 20 else (Color("#EF4444") if sc <= -20 else Color("#F8FAFC")))
	for fid_r: String in _reinforce_btns.keys():
		var rb: Button = _reinforce_btns[fid_r] as Button
		if rb == null:
			continue
		var base_t: String = str(rb.get_meta("base_title")) if rb.has_meta("base_title") else str(fid_r)
		var allied: bool = bool(diplomacy_manager.call("is_allied", fid_r))
		var cd: float = float(diplomacy_manager.call("get_reinforcement_cooldown", fid_r))
		if not allied:
			rb.disabled = true
			rb.text = "%s [يتطلب التحالف]" % base_t
		elif cd > 0.0:
			rb.disabled = true
			rb.text = "%s [متاح خلال %d ث]" % [base_t, ceili(cd)]
		else:
			rb.disabled = false
			rb.text = "%s [جاهز ✓]" % base_t


func _update_res_text() -> void:
	if _res_label == null or economy == null:
		return
	var rare_v: int = int(mining_system.get("rare_elements")) if mining_system != null else 0
	var cred_v: int = int(market_research.call("get_credits_int")) if market_research != null else 0
	_res_label.text = "⚡ %d/%d | 🔩 %d | 💾 %d | 💎 %d | 💵 %d$" % [
		int(economy.get("energy_used")),
		int(economy.get("energy_capacity")),
		int(economy.call("get_alloys_int")),
		int(economy.get("data_res")),
		rare_v,
		cred_v
	]


func _on_resources_changed(_eu: int, _ec: int, _al: int, _da: int, _co: int) -> void:
	_update_res_text()


func _on_rare_changed(_total: int, _last: int) -> void:
	_update_res_text()


func _on_relations_changed(_fid: String, _score: int, _status: String) -> void:
	_refresh_diplomacy_ui()


func _on_status_message(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg
	if category_dock != null:
		category_dock.call("push_notification", msg)
