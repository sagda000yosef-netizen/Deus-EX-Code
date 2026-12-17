class_name RTSEconomyBase
extends Node2D

# cspell:disable
## الحزمة الاقتصادية الموحّدة لأي مرحلة RTS في DEUS EX CODE.
## تركّب في نداء واحد: التعدين النادر + البنك والسوق ومركز الأبحاث + شجرة التدرج + شريط الفئات
## + قائمة النقر المزدوج للمنشآت + درون الصيانة + مروحية الإسعاف + رصيد الاعتمادات.
##
## الاستخدام:
##   var eco := RTSEconomyBase.new()
##   add_child(eco)
##   eco.mount({ "iso_map": iso_map, "economy": economy, "building_manager": building_manager,
##               "buildings_layer": buildings_layer, "units_layer": units_layer,
##               "hud_root": root, "top_hbox": top_hbox, "hq_node": hq })

signal status_message(msg: String)
signal credits_changed(credits: int)

const MINING_SCRIPT := preload("res://scripts/economy/rts_mining_system.gd")
const MARKET_RESEARCH_SCRIPT := preload("res://scripts/economy/rts_market_research_system.gd")
const PROGRESSION_SCRIPT := preload("res://scripts/core/rts_progression_tree.gd")
const DOCK_SCRIPT := preload("res://ui/hud/rts_category_dropdown_dock.gd")
const CONTEXT_MENU_SCRIPT := preload("res://ui/hud/rts_building_context_menu.gd")
const MAINT_DRONE_SCRIPT := preload("res://scripts/units/rts_maintenance_drone.gd")
const MEDEVAC_HELI_SCRIPT := preload("res://scripts/units/rts_medevac_helicopter.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")

const BLD_PP_RES := preload("res://data/buildings/deus_power_plant.tres")
const BLD_UF_RES := preload("res://data/buildings/deus_unit_factory.tres")
const BLD_CAVE_RES := preload("res://data/buildings/deus_mining_cave.tres")
const BLD_BANK_RES := preload("res://data/buildings/deus_bank.tres")
const BLD_RESEARCH_RES := preload("res://data/buildings/deus_research_center.tres")
const BLD_MARKET_RES := preload("res://data/buildings/deus_financial_market.tres")
const BLD_TOWER_RES := preload("res://data/buildings/deus_diplomatic_tower.tres")

const UNIT_RECON_RES := preload("res://data/units/deus_recon_drone.tres")
const UNIT_BOT_RES := preload("res://data/units/deus_combat_bot.tres")
const UNIT_TANK_RES := preload("res://data/units/deus_medium_tank.tres")
const UNIT_MAINT_RES := preload("res://data/units/deus_maintenance_drone.tres")
const UNIT_MEDEVAC_RES := preload("res://data/units/deus_medevac_helicopter.tres")

const SPRITE_RECON: String = "res://assets/processed/deus/units/deus_recon_drone.png"
const SPRITE_BOT: String = "res://assets/processed/deus/units/deus_combat_bot.png"
const SPRITE_TANK: String = "res://assets/processed/deus/vehicles/deus_medium_tank.png"
const SPRITE_DEUS_MAINT: String = "res://assets/processed/deus/units/deus_maintenance_drone.png"
const SPRITE_DEUS_MEDEVAC: String = "res://assets/processed/deus/vehicles/deus_medevac_helicopter.png"

const BUILDING_RES_MAP: Dictionary = {
	"deus_power_plant": BLD_PP_RES,
	"deus_unit_factory": BLD_UF_RES,
	"deus_mining_cave": BLD_CAVE_RES,
	"deus_bank": BLD_BANK_RES,
	"deus_research_center": BLD_RESEARCH_RES,
	"deus_financial_market": BLD_MARKET_RES,
	"deus_diplomatic_tower": BLD_TOWER_RES,
}

var iso_map: Node2D = null
var economy: Node = null
var building_manager: Node2D = null
var buildings_layer: Node2D = null
var units_layer: Node2D = null
var hq_node: Node2D = null

var mining_system: Node2D = null
var market_research: Node = null
var progression_tree: Node = null
var category_dock: Control = null
var context_menu: Control = null
var maintenance_drone: Node2D = null
var medevac_helicopter: Node2D = null

var start_credits: int = 900
var spawn_support_drones: bool = true

var _hud_root: Control = null
var _top_hbox: HBoxContainer = null
var _credits_label: Label = null
var _mounted: bool = false


func mount(cfg: Dictionary) -> bool:
	if _mounted:
		return true
	iso_map = cfg.get("iso_map") as Node2D
	economy = cfg.get("economy") as Node
	building_manager = cfg.get("building_manager") as Node2D
	buildings_layer = cfg.get("buildings_layer") as Node2D
	units_layer = cfg.get("units_layer") as Node2D
	hq_node = cfg.get("hq_node") as Node2D
	_hud_root = cfg.get("hud_root") as Control
	_top_hbox = cfg.get("top_hbox") as HBoxContainer
	if cfg.has("start_credits"):
		start_credits = int(cfg["start_credits"])
	if cfg.has("spawn_support_drones"):
		spawn_support_drones = bool(cfg["spawn_support_drones"])

	if iso_map == null or economy == null or building_manager == null or units_layer == null:
		push_warning("RTSEconomyBase: mount() requires iso_map, economy, building_manager and units_layer")
		return false

	_mounted = true
	_setup_mining_and_finance()
	_setup_progression()
	_setup_category_dock()
	_setup_context_menu()
	if spawn_support_drones:
		_spawn_support_drones()
	_build_credits_label()
	_refresh_credits_label()
	return true


# === التعدين والمالية ===

func _setup_mining_and_finance() -> void:
	mining_system = MINING_SCRIPT.new() as Node2D
	mining_system.name = "RTSMiningSystem"
	add_child(mining_system)
	if hq_node != null:
		mining_system.call("set_hq_node", hq_node)
	mining_system.connect("rare_elements_changed", func(_t: int, _l: int) -> void: pass )
	mining_system.connect("shipment_delivered", _on_shipment_delivered)

	market_research = MARKET_RESEARCH_SCRIPT.new()
	market_research.name = "RTSMarketResearchSystem"
	market_research.call("bind_refs", economy, mining_system)
	market_research.set("credits", float(start_credits))
	market_research.connect("finance_updated", _on_finance_updated)
	market_research.connect("system_notice", _on_notice)
	add_child(market_research)


func _on_shipment_delivered(amount: int, _cave: Node2D) -> void:
	if market_research != null:
		market_research.call("on_mining_shipment_delivered", amount)


func _on_finance_updated(credits: int, _event_ar: String) -> void:
	_refresh_credits_label()
	credits_changed.emit(credits)


func _on_notice(msg: String) -> void:
	status_message.emit(msg)


# === شجرة التدرج ===

func _setup_progression() -> void:
	progression_tree = PROGRESSION_SCRIPT.new()
	progression_tree.name = "RTSProgressionTree"
	progression_tree.call("bind_systems", building_manager, economy, mining_system, market_research)
	progression_tree.connect("notice_emitted", _on_notice)
	progression_tree.connect("tree_updated", _on_tree_updated)
	add_child(progression_tree)


func _on_tree_updated() -> void:
	if category_dock != null:
		category_dock.call("refresh_all_menus")
	if context_menu != null:
		context_menu.call("refresh_active")
	_refresh_credits_label()


# === شريط الفئات (المنشآت | القتال | الترقيات | الإشعارات) ===

func _setup_category_dock() -> void:
	if _hud_root == null:
		return
	category_dock = DOCK_SCRIPT.new() as Control
	category_dock.name = "RTSCategoryDropdownDock"
	category_dock.set("progression_tree", progression_tree)
	category_dock.connect("build_requested", _on_build_requested)
	category_dock.connect("produce_unit_requested", _on_produce_unit_requested)
	category_dock.connect("skill_research_requested", _on_skill_research_requested)
	category_dock.connect("building_upgrade_requested", _on_building_upgrade_requested)
	_hud_root.add_child(category_dock)
	category_dock.call("refresh_all_menus")
	category_dock.call("push_notification", "ابنِ محطة الطاقة أولاً لفتح شجرة المنشآت والاقتصاد.")


func _on_build_requested(building_id: String) -> void:
	var res: Resource = BUILDING_RES_MAP.get(building_id) as Resource
	if res == null:
		status_message.emit("منشأة غير معروفة: " + building_id)
		return
	var chk: Dictionary = progression_tree.call("check_building_unlock", building_id)
	if not bool(chk.get("unlocked", false)):
		status_message.emit("🔒 " + str(chk.get("reason", "")))
		return
	var c_cost: int = int(progression_tree.call("get_building_credit_cost", building_id))
	if c_cost > 0 and not bool(market_research.call("can_afford_credits", c_cost)):
		status_message.emit("الرصيد المالي غير كافٍ (%d$)." % c_cost)
		return
	building_manager.call("start_placement", res)


func _on_produce_unit_requested(unit_id: String) -> void:
	var chk: Dictionary = progression_tree.call("check_unit_unlock", unit_id)
	if not bool(chk.get("unlocked", false)):
		status_message.emit("🔒 " + str(chk.get("reason", "")))
		return
	var c_cost: int = int(progression_tree.call("get_unit_credit_cost", unit_id))
	if not bool(market_research.call("can_afford_credits", c_cost)):
		status_message.emit("الرصيد المالي غير كافٍ (%d$)." % c_cost)
		return

	# الوحدات القتالية ووحدات الدعم تُنتَج عبر مصنع الوحدات (مع الإبقاء على fallback للطلبات المدنية القديمة إذا لم يُبنَ المصنع بعد)
	if unit_id in ["deus_civilian_engineer", "deus_civilian_drone", "deus_maintenance_drone", "deus_medevac_helicopter"]:
		var factory: Node2D = building_manager.call("get_first_factory") as Node2D if building_manager != null else null
		if factory == null and unit_id in ["deus_maintenance_drone", "deus_medevac_helicopter"]:
			status_message.emit("🏭 يجب بناء مصنع الوحدات أولاً! القلعة لا تنتج الوحدات.")
			return
		var is_maint: bool = (unit_id == "deus_civilian_engineer" or unit_id == "deus_maintenance_drone")
		var a_cost: int = 40 if is_maint else 50
		if not bool(economy.call("spend_alloys", a_cost)):
			status_message.emit("المعادن غير كافية لإنتاج وحدة الدعم (%d 🔩)." % a_cost)
			return
		market_research.call("spend_credits", c_cost, "إنتاج وحدة دعم DEUS: " + unit_id)
		var u: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
		u.name = "%s_%d" % [unit_id, units_layer.get_child_count() + 1]
		u.set("unit_data", UNIT_MAINT_RES if is_maint else UNIT_MEDEVAC_RES)
		u.set("faction_id", "deus")
		u.set("sprite_path", SPRITE_DEUS_MAINT if is_maint else SPRITE_DEUS_MEDEVAC)
		var spawn: Vector2 = iso_map.call("cell_to_world", Vector2i(5, 5)) if iso_map != null else Vector2.ZERO
		if factory != null and is_instance_valid(factory):
			spawn = factory.call("get_spawn_world_pos")
			if iso_map != null:
				spawn = iso_map.call("clamp_world_position", spawn)
		elif hq_node != null and is_instance_valid(hq_node):
			spawn = hq_node.global_position + Vector2(randf_range(-40.0, 40.0), randf_range(-20.0, 35.0))
		u.position = spawn
		var br: Node = COMBAT_BRAIN_SCRIPT.new()
		br.name = "RTSAvatarBrain"
		u.add_child(br)
		units_layer.add_child(u)
		if is_maint and mining_system != null:
			mining_system.call("set_yield_multiplier", float(mining_system.get("yield_multiplier")) + 0.10)
			status_message.emit("🛠️ تم إنتاج درون هندسة وتعدين DEUS (+10%% كفاءة تعدين | -" + str(c_cost) + "$).")
		else:
			status_message.emit("🚁 تم إنتاج مروحية إسناد وصيانة DEUS (-" + str(c_cost) + "$).")
		_on_tree_updated()
		return

	# الوحدات القتالية عبر مصنع الوحدات
	var spawned: Node2D = null
	match unit_id:
		"deus_recon_drone":
			spawned = building_manager.call("produce_unit", UNIT_RECON_RES, SPRITE_RECON) as Node2D
		"deus_combat_bot":
			spawned = building_manager.call("produce_unit", UNIT_BOT_RES, SPRITE_BOT) as Node2D
		"deus_medium_tank":
			spawned = building_manager.call("produce_unit", UNIT_TANK_RES, SPRITE_TANK) as Node2D
	if spawned != null:
		market_research.call("spend_credits", c_cost, "إنتاج وحدة قتالية: " + unit_id)
	if category_dock != null:
		category_dock.call("refresh_all_menus")


func _on_skill_research_requested(skill_id: String) -> void:
	progression_tree.call("research_skill", skill_id)


func _on_building_upgrade_requested(building_id: String) -> void:
	progression_tree.call("upgrade_building", building_id)


# === قائمة النقر المزدوج على المنشآت ===

func _setup_context_menu() -> void:
	if _hud_root == null:
		return
	context_menu = CONTEXT_MENU_SCRIPT.new() as Control
	context_menu.name = "RTSBuildingContextMenu"
	context_menu.set("progression_tree", progression_tree)
	context_menu.set("market_research", market_research)
	context_menu.set("mining_system", mining_system)
	context_menu.connect("produce_unit_requested", _on_produce_unit_requested)
	context_menu.connect("build_building_requested", _on_build_requested)
	context_menu.connect("skill_research_requested", _on_skill_research_requested)
	context_menu.connect("building_upgrade_requested", _on_building_upgrade_requested)
	context_menu.connect("bank_action_requested", _on_bank_action)
	context_menu.connect("market_action_requested", _on_market_action)
	context_menu.connect("open_diplomacy_requested", func() -> void:
		status_message.emit("برج العلاقات متاح — افتح لوحة الدبلوماسية من خريطة القطاعات.")
	)
	_hud_root.add_child(context_menu)


func open_building_menu(building: Node2D) -> void:
	if context_menu != null and building != null and is_instance_valid(building):
		context_menu.call("open_for_building", building)


func _on_bank_action(action_id: String) -> void:
	if market_research == null:
		return
	if action_id == "deposit":
		market_research.call("start_quantum_deposit", 120)
	elif action_id == "loan":
		market_research.call("take_war_credit", 150)


func _on_market_action(action_id: String) -> void:
	if market_research == null:
		return
	match action_id:
		"sell_rare": market_research.call("market_sell_rare_pack")
		"sell_alloys": market_research.call("market_sell_alloys_pack")
		"buy_alloys": market_research.call("market_buy_alloys_pack")
		"buy_data": market_research.call("market_buy_data_pack")


# === الدرونات الداعمة ===

func _spawn_support_drones() -> void:
	var home: Vector2 = iso_map.call("cell_to_world", Vector2i(3, 5)) if iso_map != null else Vector2.ZERO

	maintenance_drone = MAINT_DRONE_SCRIPT.new() as Node2D
	maintenance_drone.name = "RTSMaintenanceDrone"
	maintenance_drone.position = home
	maintenance_drone.set("home_pos", home)
	maintenance_drone.set("hq_node", hq_node)
	units_layer.add_child(maintenance_drone)

	medevac_helicopter = MEDEVAC_HELI_SCRIPT.new() as Node2D
	medevac_helicopter.name = "RTSMedevacHelicopter"
	var heli_pos: Vector2 = home + Vector2(-60.0, 40.0)
	medevac_helicopter.position = heli_pos
	medevac_helicopter.set("home_pos", heli_pos)
	medevac_helicopter.set("hq_node", hq_node)
	units_layer.add_child(medevac_helicopter)


# === تسجيل المنشآت الجديدة ===

## تُستدعى من المرحلة عند إكمال بناء أي منشأة (يجب ربطها بإشارة building_placed).
func register_placed_building(building: Node2D, building_id: String) -> void:
	if building == null or not is_instance_valid(building):
		return
	if building.has_signal("building_double_clicked") and context_menu != null:
		if not building.is_connected("building_double_clicked", open_building_menu):
			building.connect("building_double_clicked", open_building_menu)

	if building_id == "deus_mining_cave" and mining_system != null:
		mining_system.call("register_mining_cave", building)
		status_message.emit("⛏️ تم تشغيل كهف التعدين — انطلق درون النقل الآلي نحو مركز القيادة.")
	elif building_id == "deus_command_center" and market_research != null:
		# مركز القيادة يتولى إدارة الخزينة: دخل اعتمادات دوري أساسي
		market_research.set("bank_count", int(market_research.get("bank_count")) + 1)
		if hq_node == null:
			hq_node = building
			if mining_system != null:
				mining_system.call("set_hq_node", building)
		status_message.emit("🏛️ مركز القيادة يدير الخزينة — دخل اعتمادات دوري مفعّل.")
	elif building_id in ["deus_bank", "deus_research_center", "deus_financial_market"] and market_research != null:
		market_research.call("register_building_id", building_id)
		if building_id == "deus_research_center" and medevac_helicopter != null and is_instance_valid(medevac_helicopter):
			medevac_helicopter.call("set_research_center", building)

	if category_dock != null:
		category_dock.call("refresh_all_menus")
	if context_menu != null:
		context_menu.call("refresh_active")
	_refresh_credits_label()


# === رصيد الاعتمادات ===

func _build_credits_label() -> void:
	if _top_hbox == null:
		return
	_credits_label = Label.new()
	_credits_label.name = "EconomyCreditsLabel"
	_credits_label.add_theme_font_size_override("font_size", 12)
	_credits_label.add_theme_color_override("font_color", Color("#FDE047"))
	_top_hbox.add_child(_credits_label)


func _refresh_credits_label() -> void:
	if _credits_label == null or market_research == null:
		return
	var credits: int = int(market_research.call("get_credits_int"))
	var rare: int = int(mining_system.get("rare_elements")) if mining_system != null else 0
	_credits_label.text = "💵 %d$   |   💎 %d" % [credits, rare]


func get_credits() -> int:
	return int(market_research.call("get_credits_int")) if market_research != null else 0


func has_full_economy() -> bool:
	return mining_system != null and market_research != null and progression_tree != null and category_dock != null
