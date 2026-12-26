extends SceneTree

## اختبار التحقق الشامل للمحاور الثلاثة:
## 1) زر الخريطة المصغرة الثابت بالزاوية CornerRadarPillButton + ألوان الفصائل الخمسة + ربطها في rts_battlefield.tscn
## 2) إزالة الشخصيات القديمة (ENG-12 / DRN-D11) وتعميم الإنتاج وقائمة النقر المزدوج على الفصائل الخمسة
## 3) المسرح الخماسي الذكي (76x76): استضافة الفصائل الخمسة معًا، بناء منشآت AI واللاعب، الدبلوماسية ومسارات النصر الـ 4

const CATALOG := preload("res://scripts/core/rts_faction_catalog.gd")
const RADAR_SCRIPT := preload("res://scripts/managers/rts_radar_system.gd")
const CONTEXT_MENU_SCRIPT := preload("res://ui/hud/rts_building_context_menu.gd")
const BUILDING_SCRIPT := preload("res://scripts/buildings/rts_building.gd")
const MISSION_01_SCENE_PATH: String = "res://scenes/battlefield/mission_01_system_reboot.tscn"


func _initialize() -> void:
	call_deferred("_run_all")


func _fail(msg: String) -> void:
	push_error("FAIL: " + msg)
	print("FAIL: " + msg)
	quit(1)


func _run_all() -> void:
	if not await _test_axis1_radar_and_battlefield():
		return
	if not await _test_axis2_no_legacy_and_five_factions_menu():
		return
	if not await _test_axis3_pentagon_theater_diplomacy_and_victory():
		return

	print("PASS: pentagon_theater_and_production_test (Axis 1 Radar + Axis 2 Production + Axis 3 76x76 Pentagon OK)")
	quit(0)


func _test_axis1_radar_and_battlefield() -> bool:
	var bf_packed: PackedScene = load(MISSION_01_SCENE_PATH) as PackedScene
	if bf_packed == null:
		_fail("Failed to load mission_01_system_reboot.tscn")
		return false
	var bf: Node2D = bf_packed.instantiate() as Node2D
	root.add_child(bf)
	await process_frame
	await process_frame

	var pill: Button = bf.find_child("CornerRadarPillButton", true, false) as Button
	var mm_panel: Control = bf.find_child("TacticalMinimapPanel", true, false) as Control
	var top_btn: Button = bf.find_child("ToggleRadarButton", true, false) as Button
	if pill == null or mm_panel == null or top_btn == null:
		bf.queue_free()
		_fail("Missing CornerRadarPillButton / TacticalMinimapPanel / ToggleRadarButton in mission_01_system_reboot")
		return false
	if not pill.visible or mm_panel.visible:
		bf.queue_free()
		_fail("CornerRadarPillButton must start visible while TacticalMinimapPanel starts collapsed")
		return false
	pill.emit_signal("pressed")
	if not mm_panel.visible:
		bf.queue_free()
		_fail("Clicking CornerRadarPillButton did not open TacticalMinimapPanel")
		return false
	pill.emit_signal("pressed")
	if mm_panel.visible:
		bf.queue_free()
		_fail("Clicking CornerRadarPillButton again did not collapse TacticalMinimapPanel")
		return false

	# التحقق من أن وحدات RTSKineticUnit تحمل Sprite2D بأصول DEUS الأصلية
	var units_layer: Node2D = bf.get("units_layer") as Node2D
	if units_layer == null or units_layer.get_child_count() == 0:
		bf.queue_free()
		_fail("Missing starter units in mission_01_system_reboot")
		return false
	var found_deus_sprite: bool = false
	for u_child: Node in units_layer.get_children():
		var sp: Sprite2D = u_child.get_node_or_null("UnitSprite") as Sprite2D
		if sp == null:
			sp = u_child.find_child("*", true, false) as Sprite2D
		if sp != null and sp.texture != null and sp.texture.resource_path.contains("assets/processed/deus/"):
			found_deus_sprite = true
			break
	if not found_deus_sprite:
		bf.queue_free()
		_fail("Expected at least one unit to render authentic DEUS processed sprite")
		return false

	# التحقق من تميز ألوان الفصائل الخمسة في الرادار
	var seen_colors: Dictionary = {}
	for fid: String in ["deus", "ares", "gaia", "oracle", "prometheus"]:
		var c: Color = RADAR_SCRIPT.get_faction_color(fid)
		seen_colors[c.to_html()] = true
	if seen_colors.size() != 5:
		bf.queue_free()
		_fail("Expected 5 distinct faction radar colors, got %d" % seen_colors.size())
		return false

	bf.queue_free()
	await process_frame
	await process_frame
	return true


func _test_axis2_no_legacy_and_five_factions_menu() -> bool:
	# 1) فحص الكتالوج لجميع الفصائل الـ 5 (8 مباني + 5+ وحدات لكل فصيل)
	for fid: String in CATALOG.get_faction_ids():
		for bkey: String in CATALOG.get_all_building_keys():
			var b_res: Resource = CATALOG.load_building_data(fid, bkey)
			if b_res == null or not ResourceLoader.exists(str(b_res.get("sprite_path"))):
				_fail("Missing building resource or sprite for %s.%s" % [fid, bkey])
				return false
		var specs: Array[Dictionary] = CATALOG.get_unit_specs(fid)
		if specs.size() < 5:
			_fail("Expected >=5 unit specs for %s, got %d" % [fid, specs.size()])
			return false

	# 2) إنتاج الوحدات من مركز القيادة في mission_05 دون أي مظهر Cyberforge
	var m_packed: PackedScene = load("res://scenes/battlefield/mission_05_unknown_code.tscn") as PackedScene
	var m: Node2D = m_packed.instantiate() as Node2D
	root.add_child(m)
	await process_frame
	await process_frame

	var eco_base: Node2D = m.get("economy_base") as Node2D
	var bm_m: Node2D = m.get("building_manager") as Node2D
	var dock: Control = eco_base.get("category_dock") as Control
	var eco: Node = m.get("economy") as Node
	var mkt: Node = eco_base.get("market_research") as Node
	var units_lyr: Node2D = m.get("units_layer") as Node2D
	eco.set("alloys", 5000.0)
	mkt.set("credits", 5000.0)

	var pp_res: Resource = CATALOG.load_building_data("deus", "power_plant")
	for c_try: Vector2i in [Vector2i(6, 6), Vector2i(8, 6), Vector2i(10, 6), Vector2i(6, 8)]:
		if bool(bm_m.call("can_place_at", pp_res, c_try)):
			bm_m.call("place_building", pp_res, c_try, false)
			break

	dock.emit_signal("produce_unit_requested", "deus_civilian_engineer")
	dock.emit_signal("produce_unit_requested", "deus_civilian_drone")
	await process_frame

	var found_deus_proc: int = 0
	for ch: Node in units_lyr.get_children():
		var sp_p: Variant = ch.get("sprite_path")
		if sp_p != null:
			var p_str: String = str(sp_p)
			if p_str.contains("cyberforge") or p_str.contains("ENG-12") or p_str.contains("DRN-D11"):
				m.queue_free()
				_fail("Legacy Cyberforge asset still spawned: " + p_str)
				return false
			if ch.name.begins_with("deus_civilian_") and p_str.contains("assets/processed/deus/"):
				found_deus_proc += 1
	if found_deus_proc < 2:
		m.queue_free()
		_fail("Expected produced command center units to use authentic DEUS processed sprites")
		return false

	m.queue_free()
	await process_frame

	# 3) اختبار قائمة النقر المزدوج الديناميكية لكل الفصائل الخمسة
	var ctx: Control = CONTEXT_MENU_SCRIPT.new() as Control
	root.add_child(ctx)
	await process_frame

	var probes: Array[Array] = [
		["deus", "hq"],
		["ares", "unit_factory"],
		["gaia", "hq"],
		["oracle", "unit_factory"],
		["prometheus", "hq"],
	]
	for pr: Array in probes:
		var fid: String = str(pr[0])
		var bkey: String = str(pr[1])
		var b_res: Resource = CATALOG.load_building_data(fid, bkey)
		var b_node: StaticBody2D = BUILDING_SCRIPT.new() as StaticBody2D
		b_node.set("building_data", b_res)
		b_node.set("faction_id", fid)
		root.add_child(b_node)
		ctx.call("open_for_building", b_node)
		await process_frame
		var cards_grid: Container = ctx.get("_cards_grid") as Container
		if cards_grid == null or cards_grid.get_child_count() < 2:
			ctx.queue_free()
			b_node.queue_free()
			_fail("RTSBuildingContextMenu failed to populate cards for %s.%s" % [fid, bkey])
			return false
		ctx.call("close_menu")
		b_node.queue_free()
		await process_frame

	ctx.queue_free()
	await process_frame
	return true


func _test_axis3_pentagon_theater_diplomacy_and_victory() -> bool:
	var sc_packed: PackedScene = load("res://scenes/battlefield/scenario_01_prophecy_forest.tscn") as PackedScene
	var sc: Node2D = sc_packed.instantiate() as Node2D
	root.add_child(sc)
	await process_frame
	await process_frame

	var iso_map: Node2D = sc.get("iso_map") as Node2D
	if iso_map == null or (iso_map.get("map_size") as Vector2i) != Vector2i(76, 76):
		sc.queue_free()
		_fail("Expected 76x76 Pentagon Theater map_size")
		return false

	var sectors: Array = iso_map.call("get_pentagon_sectors") as Array
	if sectors.size() != 5:
		sc.queue_free()
		_fail("Expected 5 pentagon sectors, got %d" % sectors.size())
		return false

	var nexus_c: Vector2i = iso_map.call("get_prime_nexus_cell") as Vector2i
	for s_v: Variant in sectors:
		var s: Dictionary = s_v as Dictionary
		var hq_c: Vector2i = s["hq_cell"] as Vector2i
		var path: Array = iso_map.call("find_path_cells", hq_c, nexus_c) as Array
		if path.is_empty():
			sc.queue_free()
			_fail("A* failed from sector %d (%s) to Prime Nexus %s" % [int(s["index"]), str(hq_c), str(nexus_c)])
			return false

	# التحقق من تواجد الفصائل الخمسة معًا في نفس المسرح
	for fid: String in ["deus", "ares", "gaia", "oracle", "prometheus"]:
		if get_nodes_in_group("faction_" + fid).is_empty():
			sc.queue_free()
			_fail("Missing simultaneous presence of faction_" + fid)
			return false

	# التحقق من طي اللوحات الجديدة افتراضيًا عند الإنشاء
	for panel_name: String in ["TheaterBuildDockPanel", "PentagonDiplomacyPanel", "TacticalMinimapPanel", "PlacementHintBanner"]:
		var pn: Control = sc.find_child(panel_name, true, false) as Control
		if pn == null or pn.visible:
			sc.queue_free()
			_fail("%s must exist and start collapsed (visible == false)" % panel_name)
			return false

	# التحقق من ظهور زر الإنشاءات السفلي وفتح لوحة البناء الـ 7 وبدء التموضع
	var bot_build_btn: Button = sc.find_child("BottomBuildDockButton", true, false) as Button
	var build_panel: Control = sc.find_child("TheaterBuildDockPanel", true, false) as Control
	var hint_banner: Control = sc.find_child("PlacementHintBanner", true, false) as Control
	var build_grid: Container = sc.get("_build_dock_grid") as Container
	if bot_build_btn == null or not bot_build_btn.visible:
		sc.queue_free()
		_fail("BottomBuildDockButton must exist and be visible by default")
		return false
	if bot_build_btn.global_position.x + bot_build_btn.size.x > 1152.0 or bot_build_btn.global_position.x < 0.0:
		sc.queue_free()
		_fail("BottomBuildDockButton is outside 1152px viewport bounds: %s + %s" % [str(bot_build_btn.global_position), str(bot_build_btn.size)])
		return false
	if hint_banner == null or hint_banner.visible:
		sc.queue_free()
		_fail("PlacementHintBanner must exist and start collapsed (visible == false)")
		return false
	bot_build_btn.emit_signal("pressed")
	await process_frame
	if not build_panel.visible or build_grid == null or build_grid.get_child_count() != 7:
		sc.queue_free()
		_fail("TheaterBuildDockPanel must open with 7 constructible building buttons, got %d" % (build_grid.get_child_count() if build_grid != null else -1))
		return false
	var first_b_btn: Button = build_grid.get_child(0) as Button
	var bm_chk: Node2D = sc.get("building_manager") as Node2D
	var eco_chk: Node = sc.get("economy") as Node
	eco_chk.set("alloys", 2000.0)
	first_b_btn.emit_signal("pressed")
	await process_frame
	if not bool(bm_chk.call("is_placing")) or not hint_banner.visible:
		sc.queue_free()
		_fail("Clicking a building card in TheaterBuildDockPanel must enter placement mode and show PlacementHintBanner")
		return false
	bm_chk.call("cancel_placement")
	await process_frame
	if bool(bm_chk.call("is_placing")):
		sc.queue_free()
		_fail("cancel_placement did not clear placement mode")
		return false

	# التحقق من فتح الخريطة المصغرة واختبار التبديل والسير
	var sc_pill: Button = sc.find_child("CornerRadarPillButton", true, false) as Button
	var sc_radar: Control = sc.find_child("TacticalMinimapPanel", true, false) as Control
	if sc_pill == null or sc_radar == null:
		sc.queue_free()
		_fail("Missing CornerRadarPillButton or TacticalMinimapPanel in Pentagon scenario")
		return false
	sc_pill.emit_signal("pressed")
	await process_frame
	await process_frame
	if not sc_radar.visible:
		sc.queue_free()
		_fail("Failed to open TacticalMinimapPanel in Pentagon scenario")
		return false

	# التحقق من طي اللوحات الجديدة افتراضيًا عند الإنشاء كان صحيحًا، الآن نتابع فحص AI والنصر
	var dir: Node = sc.get("multi_faction_director") as Node
	dir.call("step_director", 2.0)
	var ai_ids: Array = dir.call("get_ai_faction_ids") as Array
	if ai_ids.size() != 4:
		sc.queue_free()
		_fail("Expected 4 active AI factions in director, got %d" % ai_ids.size())
		return false
	var target_ai: String = str(ai_ids[0])
	var before_cnt: int = int(dir.call("get_built_count", target_ai))
	var built_b: Node2D = dir.call("force_construct_next_facility", target_ai, true) as Node2D
	var after_cnt: int = int(dir.call("get_built_count", target_ai))
	if built_b == null or after_cnt <= before_cnt:
		sc.queue_free()
		_fail("RTSMultiFactionDirector failed to physically construct facility for %s" % target_ai)
		return false

	# التحقق من قدرة اللاعب على البناء ومسار التحالف الدبلوماسي الأعظم
	var bm: Node2D = sc.get("building_manager") as Node2D
	var p_fid: String = str(sc.get("player_faction_id"))
	var tower_res: Resource = CATALOG.load_building_data(p_fid, "diplomatic_tower")
	var s0: Dictionary = sectors[0] as Dictionary
	var slots0: Array = s0["build_slots"] as Array
	var placed_tower: Node2D = bm.call("place_building", tower_res, slots0[2] as Vector2i, false) as Node2D
	if placed_tower == null:
		sc.queue_free()
		_fail("Player failed to build diplomatic_tower on Sovereign Sector 0")
		return false

	var diplo: Node = sc.get("theater_diplomacy") as Node
	var allied_cnt: int = 0
	for other_v: Variant in ai_ids:
		var o_fid: String = str(other_v)
		diplo.call("form_alliance", p_fid, o_fid)
		if bool(diplo.call("are_hostile", p_fid, o_fid)):
			sc.queue_free()
			_fail("Allied faction %s must no longer be hostile to %s" % [o_fid, p_fid])
			return false
		allied_cnt += 1
		if allied_cnt >= 3:
			break

	var win_reason: String = str(sc.call("evaluate_victory_paths"))
	if win_reason.is_empty():
		sc.queue_free()
		_fail("Diplomatic Coalition victory path did not evaluate after 3 alliances + tower")
		return false

	sc.call("switch_arena", 1)
	await process_frame
	sc.call("set_factions", "deus", "ares")
	await process_frame
	if str(sc.get("player_faction_id")) != "deus" or str(sc.get("rival_faction_id")) != "ares":
		sc.queue_free()
		_fail("Failed to switch arena or set factions to deus vs ares")
		return false
	var dir2: Node = sc.get("multi_faction_director") as Node
	dir2.call("step_director", 2.0)

	# التحقق من أن القلعة لا تنتج الوحدات، وأن الإنتاج يتم فقط بعد بناء مصنع الوحدات + درون التعدين لكل فصيل
	var ctx_sc: Control = sc.get("building_context_menu") as Control
	var eco_ctx: Node = sc.get("economy") as Node
	var units_ctx: Node2D = sc.get("units_layer") as Node2D
	if ctx_sc == null or eco_ctx == null or units_ctx == null:
		sc.queue_free()
		_fail("Missing building_context_menu / economy / units_layer in scenario")
		return false
	eco_ctx.set("alloys", 2000.0)
	var before_no_factory: int = units_ctx.get_child_count()
	ctx_sc.emit_signal("produce_unit_requested", "deus_combat_bot")
	await process_frame
	if units_ctx.get_child_count() != before_no_factory:
		sc.queue_free()
		_fail("HQ/Citadel must NOT produce units when unit_factory is missing")
		return false

	var bm_deus: Node2D = sc.get("building_manager") as Node2D
	var deus_uf_res: Resource = CATALOG.load_building_data("deus", "unit_factory")
	var placed_deus_uf: Node2D = null
	var cur_sectors: Array = iso_map.call("get_pentagon_sectors") as Array
	for sl_v: Variant in ((cur_sectors[0] as Dictionary).get("build_slots", []) as Array):
		var c_try: Vector2i = sl_v as Vector2i
		if bool(bm_deus.call("can_place_at", deus_uf_res, c_try)):
			placed_deus_uf = bm_deus.call("place_building", deus_uf_res, c_try, false) as Node2D
			if placed_deus_uf != null:
				break
	if placed_deus_uf == null:
		sc.queue_free()
		_fail("Failed to place deus_unit_factory on Sector 0")
		return false
	var before_ctx_u: int = units_ctx.get_child_count()
	ctx_sc.emit_signal("produce_unit_requested", "deus_combat_bot")
	await process_frame
	if units_ctx.get_child_count() <= before_ctx_u:
		sc.queue_free()
		_fail("Factory production failed for deus_combat_bot")
		return false

	# فحص فصيل GAIA: كهف التعدين يطلق درون التعدين ومصنع الوحدات ينتج الوحدات
	sc.call("set_factions", "gaia", "oracle")
	await process_frame
	eco_ctx.set("alloys", 2000.0)
	var bm_gaia: Node2D = sc.get("building_manager") as Node2D
	var ms_gaia: Node2D = sc.get("mining_system") as Node2D
	var s0_gaia: Dictionary = (iso_map.call("get_pentagon_sectors") as Array)[0] as Dictionary
	var gaia_cave_res: Resource = CATALOG.load_building_data("gaia", "mining_cave")
	var gaia_uf_res: Resource = CATALOG.load_building_data("gaia", "unit_factory")
	for sl_v: Variant in (s0_gaia.get("build_slots", []) as Array):
		var cg: Vector2i = sl_v as Vector2i
		if not bool(bm_gaia.call("has_building", "gaia_mining_cave")) and bool(bm_gaia.call("can_place_at", gaia_cave_res, cg)):
			bm_gaia.call("place_building", gaia_cave_res, cg, false)
		elif not bool(bm_gaia.call("has_building", "gaia_unit_factory")) and bool(bm_gaia.call("can_place_at", gaia_uf_res, cg)):
			bm_gaia.call("place_building", gaia_uf_res, cg, false)
	if ms_gaia == null or int(ms_gaia.call("get_shuttle_count")) < 1:
		sc.queue_free()
		_fail("GAIA must spawn a mining shuttle drone when gaia_mining_cave is placed in conflict scenario")
		return false
	var before_gaia_u: int = units_ctx.get_child_count()
	ctx_sc.emit_signal("produce_unit_requested", "gaia_trooper")
	await process_frame
	if units_ctx.get_child_count() <= before_gaia_u:
		sc.queue_free()
		_fail("GAIA unit_factory production failed for gaia_trooper")
		return false

	sc.call("set_factions", "prometheus", "ares")
	await process_frame
	eco_ctx.set("alloys", 2000.0)
	var bm_prom: Node2D = sc.get("building_manager") as Node2D
	var s0_prom: Dictionary = (iso_map.call("get_pentagon_sectors") as Array)[0] as Dictionary
	var prom_uf_res: Resource = CATALOG.load_building_data("prometheus", "unit_factory")
	for sl_v: Variant in (s0_prom.get("build_slots", []) as Array):
		var cp: Vector2i = sl_v as Vector2i
		if bool(bm_prom.call("can_place_at", prom_uf_res, cp)):
			bm_prom.call("place_building", prom_uf_res, cp, false)
			break
	var before_prom_u: int = units_ctx.get_child_count()
	ctx_sc.emit_signal("produce_unit_requested", "prometheus_trooper")
	await process_frame
	if units_ctx.get_child_count() <= before_prom_u:
		sc.queue_free()
		_fail("Context menu production failed for prometheus_trooper")
		return false
	sc.call("set_factions", "deus", "ares")
	await process_frame
	dir2 = sc.get("multi_faction_director") as Node
	units_ctx = sc.get("units_layer") as Node2D

	# التحقق من أن مروحية الإجلاء لا تسحب مقرات HQ/المباني، ومن أمان الحماية ضد الكائنات المحرّرة
	var units_sc: Node2D = sc.get("units_layer") as Node2D
	var hqs_dict: Dictionary = sc.get("_ai_hq_nodes") as Dictionary
	var ares_hq_v: Variant = hqs_dict.get("ares")
	if is_instance_valid(ares_hq_v) and ares_hq_v is Node2D:
		var ares_hq: Node2D = ares_hq_v as Node2D
		ares_hq.call("apply_sync_disruption", 9999.0)
		var player_heli: Node2D = units_sc.get_node_or_null("Player_MedevacHelicopter") as Node2D
		if player_heli != null:
			var picked_v: Variant = player_heli.call("_find_neutralized_enemy")
			if is_instance_valid(picked_v) and (picked_v == ares_hq or (picked_v as Node).is_in_group("rts_buildings")):
				sc.queue_free()
				_fail("RTSMedevacHelicopter must never extract an HQ/building!")
				return false
		if ares_hq.get_parent() != null:
			ares_hq.get_parent().remove_child(ares_hq)
		ares_hq.free()
		dir2.call("step_director", 0.1)
		sc.call("evaluate_victory_paths")

	sc.queue_free()
	await process_frame
	await process_frame
	return true
