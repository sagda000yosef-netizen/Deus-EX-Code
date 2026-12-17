extends SceneTree

## اختبار مهمة GAIA Bio-Equilibrium:
## - التحقق من المشهد والبطل وقاعدة GAIA وجميع الوحدات الأولية (أمامي + خلفي)
## - التحقق من وجود أزرار بناء الـ7 مبانٍ وإنتاج الـ6 وحدات
## - بناء جميع مباني GAIA الثمانية على خلايا صالحة وإنتاج جميع الوحدات الست
## - تحييد دورية ARES وإتمام الأهداف الثلاثة.


func _initialize() -> void:
	call_deferred("_run_test")


func _find_placeable_cell(bm: Node2D, b_res: Resource) -> Vector2i:
	for y: int in range(2, 22):
		for x: int in range(2, 22):
			var c := Vector2i(x, y)
			if bool(bm.call("can_place_at", b_res, c)):
				return c
	return Vector2i(-1, -1)


func _run_test() -> void:
	var scene_path: String = RTSCampaignFlow.GAIA_MISSION_SCENE
	if not ResourceLoader.exists(scene_path):
		_fail("Missing GAIA mission scene: %s" % scene_path)
		return

	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		_fail("Failed to load GAIA mission scene")
		return

	var mission: Node = packed.instantiate()
	root.add_child(mission)
	await process_frame
	await process_frame

	var bm: Node2D = mission.get("building_manager") as Node2D
	var eco: Node = mission.get("economy") as Node
	var units_layer: Node2D = mission.get("units_layer") as Node2D
	var hud_layer: CanvasLayer = mission.get_node_or_null("MissionGaiaHUD") as CanvasLayer
	if bm == null or eco == null or units_layer == null or hud_layer == null:
		_fail("Core GAIA mission systems failed to initialize")
		return

	if not bool(bm.call("has_building", "gaia_hq")):
		_fail("Starter gaia_hq is missing")
		return

	var hq: Node2D = mission.get("_hq_node") as Node2D
	if hq == null or str(hq.get("visual_faction_id")) != "gaia" or str(hq.get("faction_id")) != "deus":
		_fail("Starter gaia_hq has invalid faction alignment or visual_faction_id")
		return

	if units_layer.get_node_or_null("DEUSHeroCommander") == null:
		_fail("DEUSHeroCommander must be mounted in GAIA mission")
		return

	var maint_drone: Node2D = mission.get("_maint_drone") as Node2D
	if maint_drone == null or str(maint_drone.get("front_texture_path")).find("gaia_maintenance_drone.png") == -1:
		_fail("GAIA maintenance drone failed to configure GAIA texture")
		return

	var medevac: Node2D = mission.get("_medevac_heli") as Node2D
	if medevac == null or str(medevac.get("front_texture_path")).find("gaia_medevac_helicopter.png") == -1:
		_fail("GAIA medevac helicopter failed to configure GAIA texture")
		return

	for uname: String in ["GAIA_Trooper_01", "GAIA_Champion_01", "GAIA_Recon_01", "GAIA_Vehicle_01"]:
		var u: Node = units_layer.get_node_or_null(uname)
		if u == null:
			_fail("Missing starter GAIA unit: %s" % uname)
			return
		u.call("_ensure_back_texture")
		if u.get("_front_tex") == null or u.get("_back_tex") == null:
			_fail("Starter GAIA unit missing front/back texture: %s" % uname)
			return

	var ares_units: Array = mission.get("_ares_units")
	if ares_units.size() != 3:
		_fail("Expected 3 ARES patrol enemies, got %d" % ares_units.size())
		return

	var buildable_ids: Array[String] = [
		"gaia_power_plant",
		"gaia_unit_factory",
		"gaia_mining_cave",
		"gaia_research_center",
		"gaia_diplomatic_tower",
		"gaia_bank",
		"gaia_financial_market",
	]
	for bid: String in buildable_ids:
		if hud_layer.find_child("BuildBtn_" + bid, true, false) == null:
			_fail("Missing HUD build button: BuildBtn_%s" % bid)
			return

	var all_unit_ids: Array[String] = [
		"gaia_trooper",
		"gaia_recon_drone",
		"gaia_maintenance_drone",
		"gaia_champion",
		"gaia_vehicle",
		"gaia_medevac_helicopter",
	]
	for uid: String in all_unit_ids:
		if hud_layer.find_child("ProduceBtn_" + uid, true, false) == null:
			_fail("Missing HUD produce button: ProduceBtn_%s" % uid)
			return

	# التحقق من أن القلعة لا تنتج الوحدات قبل بناء مصنع الوحدات
	if mission.call("produce_gaia_unit", "gaia_trooper") != null:
		_fail("Citadel (gaia_hq) must NOT produce units before gaia_unit_factory is built")
		return

	# اختبار بناء جميع مباني GAIA الثمانية (HQ + 7 مبانٍ)
	eco.call("setup_initial", 500, 5000)
	var catalog: Array = mission.call("_get_building_catalog")
	for entry_v: Variant in catalog:
		var entry: Dictionary = entry_v as Dictionary
		var bid: String = str(entry["id"])
		var b_res: Resource = entry["res"] as Resource
		var cell: Vector2i = _find_placeable_cell(bm, b_res)
		if cell == Vector2i(-1, -1):
			_fail("No walkable cell found for %s" % bid)
			return
		var placed: Node2D = bm.call("place_building", b_res, cell, true)
		if placed == null or not bool(bm.call("has_building", bid)):
			_fail("Failed to place GAIA building: %s" % bid)
			return

	# اختبار إنتاج جميع وحدات GAIA الست
	for uid: String in all_unit_ids:
		var spawned: Node2D = mission.call("produce_gaia_unit", uid)
		if spawned == null:
			_fail("Failed to produce GAIA unit: %s" % uid)
			return

	if not bool(mission.get("obj1_core_infra")) or not bool(mission.get("obj2_expand_and_train")):
		_fail("Objectives 1 & 2 should be completed after building infrastructure and training units")
		return

	# اختبار نقل الخامات والمعادن عبر درون التعدين الآلي لـ GAIA + أولوية الصيانة على درون الصيانة
	var mining_sys: Node2D = mission.get("mining_system") as Node2D
	if mining_sys == null:
		_fail("RTSMiningSystem missing in GAIA mission")
		return
	if int(mining_sys.call("get_active_cave_count")) < 1 or int(mining_sys.call("get_shuttle_count")) < 1:
		_fail("GAIA mining cave should register cave and spawn GAIA mining drone shuttle")
		return
	if str(mining_sys.get("shuttle_texture_path")).find("gaia_maintenance_drone.png") == -1:
		_fail("GAIA mining drone shuttle must use native GAIA maintenance drone sprite")
		return
	if not bool(maint_drone.get("enable_ore_hauling")):
		_fail("GAIA maintenance drone must have enable_ore_hauling enabled")
		return
	var cave_node: Node2D = (mining_sys.get("_caves") as Array)[0] as Node2D
	maint_drone.global_position = cave_node.global_position + Vector2(0.0, -18.0)
	await process_frame
	if not bool(maint_drone.get("is_carrying_ore")):
		_fail("GAIA maintenance drone did not pick up ore at gaia_mining_cave")
		return
	var alloys_before: int = int(eco.get("alloys"))
	maint_drone.global_position = hq.global_position + Vector2(0.0, -24.0)
	await process_frame
	if int(mining_sys.get("rare_elements")) <= 0 or int(eco.get("alloys")) <= alloys_before:
		_fail("GAIA maintenance drone delivery did not award rare elements and alloys to citadel")
		return
	# أولوية الصيانة تبقى أعلى: إذا تضررت القلعة يعود للإصلاح فوراً
	hq.call("apply_sync_disruption", 40.0)
	maint_drone.set("_scan_timer", 0.0)
	maint_drone.global_position = hq.global_position + Vector2(-42.0, -14.0)
	await process_frame
	if not bool(maint_drone.get("is_repairing")):
		_fail("GAIA maintenance drone must prioritize repairing damaged buildings over ore hauling")
		return

	# اختبار تحييد دورية ARES وإتمام المهمة
	for e_v: Variant in ares_units:
		var enemy := e_v as Node2D
		enemy.call("apply_sync_disruption", 999.0)
	await process_frame

	if not bool(mission.get("obj3_ares_neutralized")) or not bool(mission.get("is_mission_complete")):
		_fail("Objective 3 / mission completion failed after neutralizing ARES patrol")
		return

	print("PASS: GAIA Equilibrium mission verified (8/8 buildings, 6/6 units, support drones, Hero, and all 3 objectives).")
	quit(0)


func _fail(reason: String) -> void:
	push_error("FAIL: " + reason)
	quit(1)
