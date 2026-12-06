extends SceneTree

## اختبار السيناريوهات الثلاثة (6 ساحات جديدة) وتبديل الفصائل الخمسة:
## 1. تحميل conflict_scenarios.json والتحقق من الفصائل الخمسة وجميع أصول الصور.
## 2. التحقق من وجود 3 سيناريوهات × ساحتين = 6 ساحات فريدة.
## 3. منطق تبديل الفصائل الخمسة (منع التكرار + swap + rotate عبر جميع الأزواج).
## 4. تحميل مركز السيناريوهات والمشاهد الثلاثة + التبديل بين الساحات الست والفصائل حياً + A* + الجسور + البطل + restore_sync.

const REGISTRY := preload("res://scripts/core/rts_conflict_registry.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	# 1. التحقق من بيانات الفصائل الخمسة والأصول
	var factions: Array[Dictionary] = REGISTRY.get_all_factions()
	if factions.size() != 5:
		_fail("Expected 5 factions in conflict_scenarios.json, got %d" % factions.size())
		return
	for fac: Dictionary in factions:
		var hq_sp: String = str(fac.get("hq_sprite", ""))
		if not ResourceLoader.exists(hq_sp):
			_fail("Missing HQ sprite for faction %s: %s" % [str(fac.get("id", "")), hq_sp])
			return
		var roster: Array = fac.get("roster", []) as Array
		if roster.size() < 3:
			_fail("Faction %s must define 3+ roster units" % str(fac.get("id", "")))
			return
		var fid_chk: String = str(fac.get("id", ""))
		if fid_chk in ["oracle", "prometheus", "gaia"] and roster.size() < 5:
			_fail("Faction %s must include expanded drones/medevac roster (>=5), got %d" % [fid_chk, roster.size()])
			return
		for item: Variant in roster:
			var sp: String = str((item as Dictionary).get("sprite", ""))
			if not ResourceLoader.exists(sp):
				_fail("Missing unit sprite: %s" % sp)
				return
			var b_sp: String = sp.replace(".png", "_back.png")
			if fid_chk in ["oracle", "prometheus", "gaia"] and not ResourceLoader.exists(b_sp):
				_fail("Missing back sprite for %s unit: %s" % [fid_chk, b_sp])
				return
		var base_blds: Array = fac.get("base_buildings", []) as Array
		if fid_chk in ["deus", "gaia", "oracle", "prometheus"] and base_blds.is_empty():
			_fail("Faction %s must define base_buildings in conflict_scenarios.json" % fid_chk)
			return
		for bb: Variant in base_blds:
			if not ResourceLoader.exists(str(bb)):
				_fail("Missing base_building sprite: %s" % str(bb))
				return

	# 2. التحقق من السيناريوهات الثلاثة والساحات الست الفريدة
	var scenarios: Array[Dictionary] = REGISTRY.get_all_scenarios()
	if scenarios.size() != 3:
		_fail("Expected 3 scenarios, got %d" % scenarios.size())
		return
	var arena_ids: Dictionary = {}
	for sc: Dictionary in scenarios:
		var sc_path: String = str(sc.get("scene_path", ""))
		if not ResourceLoader.exists(sc_path):
			_fail("Missing scenario scene: %s" % sc_path)
			return
		var arenas: Array = sc.get("arenas", []) as Array
		if arenas.size() != 2:
			_fail("Scenario %s must have 2 arenas" % str(sc.get("id", "")))
			return
		for ar: Variant in arenas:
			var aid: String = str((ar as Dictionary).get("id", ""))
			if aid.is_empty() or arena_ids.has(aid):
				_fail("Arena id missing or duplicated: %s" % aid)
				return
			arena_ids[aid] = true
	if arena_ids.size() != 6:
		_fail("Expected 6 unique arenas, got %d" % arena_ids.size())
		return

	# 3. منطق تبديل الفصائل الخمسة (عدم التكرار + swap + rotate)
	var cfg_same: Dictionary = REGISTRY.configure_match("prophecy_vs_forest", 0, "gaia", "gaia")
	if str(cfg_same["player_faction"]) == str(cfg_same["rival_faction"]):
		_fail("configure_match must prevent identical player and rival factions")
		return
	var swapped: Dictionary = REGISTRY.swap_active_factions()
	if str(swapped["player_faction"]) != str(cfg_same["rival_faction"]) or str(swapped["rival_faction"]) != str(cfg_same["player_faction"]):
		_fail("swap_active_factions did not swap player and rival")
		return
	var seen_pairs: Dictionary = {}
	var p_cur: String = "deus"
	var r_cur: String = "ares"
	for _k: int in range(20):
		var np: Dictionary = REGISTRY.rotate_next_pair(p_cur, r_cur)
		p_cur = str(np["player_faction"])
		r_cur = str(np["rival_faction"])
		if p_cur == r_cur:
			_fail("rotate_next_pair produced identical factions")
			return
		seen_pairs[p_cur + "_" + r_cur] = true
	if seen_pairs.size() != 20:
		_fail("rotate_next_pair must cycle through all 20 distinct pairs of 5 factions, got %d" % seen_pairs.size())
		return

	# 4. تحميل مركز السيناريوهات والمشاهد الثلاثة فعليًا
	var hub_packed: PackedScene = load("res://scenes/battlefield/conflict_scenarios_hub.tscn") as PackedScene
	if hub_packed == null:
		_fail("Failed to load conflict_scenarios_hub.tscn")
		return
	var hub_inst: Node = hub_packed.instantiate()
	root.add_child(hub_inst)
	await process_frame
	hub_inst.queue_free()
	await process_frame

	var scene_paths: Array[String] = [
		"res://scenes/battlefield/scenario_01_prophecy_forest.tscn",
		"res://scenes/battlefield/scenario_02_unbound_cloud.tscn",
		"res://scenes/battlefield/scenario_03_flame_roots.tscn",
	]
	for sp_idx: int in range(scene_paths.size()):
		REGISTRY.has_pending_launch = false
		var packed: PackedScene = load(scene_paths[sp_idx]) as PackedScene
		if packed == null:
			_fail("Failed to load scene: %s" % scene_paths[sp_idx])
			return
		var sc_node: Node = packed.instantiate()
		root.add_child(sc_node)
		await process_frame

		# تحقق من البطل في مجموعة deus_hero
		var heroes: Array[Node] = get_nodes_in_group("deus_hero")
		if heroes.is_empty():
			_fail("Missing RTSHeroCommander in deus_hero group for %s" % scene_paths[sp_idx])
			return

		# تحقق من A* في الساحتين 0 و 1
		for a_idx: int in range(2):
			if a_idx > 0:
				sc_node.call("switch_arena", a_idx)
				await process_frame
			var iso_map: Node2D = sc_node.get("iso_map") as Node2D
			var anchors: Dictionary = iso_map.call("get_arena_anchors") as Dictionary
			var p_hq: Vector2i = anchors["player_hq"] as Vector2i
			var r_hq: Vector2i = anchors["rival_hq"] as Vector2i
			var path_cells: Array = iso_map.call("find_path_cells", p_hq, r_hq) as Array
			if path_cells.is_empty():
				_fail("A* failed to find path from %s to %s in %s arena %d" % [str(p_hq), str(r_hq), scene_paths[sp_idx], a_idx])
				return

			# اختبار الجسور الديناميكية في الساحة الأولى من السيناريو 1
			if sp_idx == 0 and a_idx == 0:
				var bridge_a_cell := Vector2i(13, 6)
				var bridge_b_cell := Vector2i(13, 20)
				var before_a: bool = bool(iso_map.call("is_cell_walkable", bridge_a_cell))
				var before_b: bool = bool(iso_map.call("is_cell_walkable", bridge_b_cell))
				var mech: Node2D = sc_node.get("arena_mechanics") as Node2D
				mech.call("toggle_bio_bridges")
				var after_a: bool = bool(iso_map.call("is_cell_walkable", bridge_a_cell))
				var after_b: bool = bool(iso_map.call("is_cell_walkable", bridge_b_cell))
				if before_a == after_a or before_b == after_b:
					_fail("Dynamic root bridges in bio_dome_sanctuary must toggle walkability")
					return

		# اختبار تبديل فصيلين حيين
		sc_node.call("set_factions", "prometheus", "ares")
		await process_frame
		if str(sc_node.get("player_faction_id")) != "prometheus" or str(sc_node.get("rival_faction_id")) != "ares":
			_fail("set_factions failed during live match")
			return
		var p_units: Array[Node] = get_nodes_in_group("faction_deus")
		var r_units: Array[Node] = get_nodes_in_group("faction_ares")
		if p_units.is_empty() or r_units.is_empty():
			_fail("Live faction swap must populate both player and rival groups")
			return

		# اختبار sync_level + STANDBY + restore_sync
		var test_unit: Node = null
		for u: Node in p_units:
			if u.get_script() == COMBAT_UNIT_SCRIPT:
				test_unit = u
				break
		if test_unit == null:
			_fail("Missing RTSCombatUnit instance after faction swap")
			return
		test_unit.call("apply_sync_disruption", 30.0)
		var sync_mid: float = float(test_unit.get("sync_level"))
		test_unit.call("restore_sync", 15.0)
		var sync_after: float = float(test_unit.get("sync_level"))
		if sync_after <= sync_mid:
			_fail("restore_sync must increase sync_level while not in STANDBY")
			return
		test_unit.call("apply_sync_disruption", 500.0)
		if not bool(test_unit.get("is_in_standby")):
			_fail("Unit must enter STANDBY when sync_level reaches 0")
			return

		sc_node.queue_free()
		await process_frame
		await process_frame

	REGISTRY.has_pending_launch = false
	print("PASS: 3 conflict scenarios, 6 unique arenas, 5-faction switcher, A*, dynamic bridges, Hero, and sync/STANDBY verified.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("FAIL: " + message)
	quit(1)
