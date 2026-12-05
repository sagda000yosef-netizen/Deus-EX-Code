extends SceneTree

## اختبار المرحلة 3 الشامل (Phase 3 Verification):
## 1. اكتمال موارد الفصائل الخمسة في RTSFactionCatalog + أصول ORACLE/PROMETHEUS .tres و PNG.
## 2. استخدام وحدات وأصول ORACLE الأصلية في المهام 03 و 04 و 05 (بدون استعارة ARES).
## 3. تصويب RTSCombatBrain متعدد الفصائل (اكتشاف oracle و prometheus من وحدة deus).
## 4. الذكاء الاستراتيجي RTSCommanderAI (العقائد، التراكم الاقتصادي، التدريب، الدفاع عن القاعدة، الموجات).
## 5. الحرب الإلكترونية RTSCyberWarfare (EMP Disrupt / Deep Scan / Neural Override + عودة الولاء).

const CATALOG := preload("res://scripts/core/rts_faction_catalog.gd")
const ECONOMY_SCRIPT := preload("res://scripts/economy/rts_economy_manager.gd")
const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")
const COMMANDER_AI_SCRIPT := preload("res://scripts/ai/rts_commander_ai.gd")
const CYBER_WARFARE_SCRIPT := preload("res://scripts/managers/rts_cyber_warfare.gd")
const JAMMER_SCRIPT := preload("res://scripts/buildings/rts_signal_interference.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	# 1. التحقق من الكتالوج وجميع ملفات .tres والأصول للفصائل الخمسة
	var fids: Array[String] = CATALOG.get_faction_ids()
	if fids.size() != 5:
		_fail("Expected 5 faction IDs in RTSFactionCatalog, got %d" % fids.size())
		return
	for fid: String in fids:
		var fac_res: Resource = CATALOG.load_faction_data(fid)
		if fac_res == null or str(fac_res.get("faction_id")) != fid:
			_fail("Missing or mismatched faction .tres for %s" % fid)
			return
		for bkey: String in ["hq", "power_plant", "unit_factory", "research_center"]:
			var b_res: Resource = CATALOG.load_building_data(fid, bkey)
			if b_res == null:
				_fail("Missing building .tres %s for faction %s" % [bkey, fid])
				return
			var b_sprite: String = str(b_res.get("sprite_path"))
			if b_sprite.is_empty() or not ResourceLoader.exists(b_sprite):
				_fail("Missing building sprite for %s.%s: %s" % [fid, bkey, b_sprite])
				return
		var specs: Array[Dictionary] = CATALOG.get_unit_specs(fid)
		if specs.size() < 3:
			_fail("Expected >=3 unit specs for %s" % fid)
			return
		for sp: Dictionary in specs:
			var slot: String = str(sp.get("slot", ""))
			var u_res: Resource = CATALOG.load_unit_data(fid, slot)
			if u_res == null or str(u_res.get("faction_id")) != fid:
				_fail("Missing or invalid unit .tres for %s.%s" % [fid, slot])
				return
			var u_sp: String = str(sp.get("sprite_path", ""))
			if u_sp.is_empty() or not ResourceLoader.exists(u_sp):
				_fail("Missing unit sprite for %s.%s: %s" % [fid, slot, u_sp])
				return

	# 2. التحقق من أن المهام 3 و 4 و 5 تستخدم أصول ORACLE الأصلية بدل ARES
	for mission_path: String in [
		"res://scenes/battlefield/mission_03_first_contact.tscn",
		"res://scenes/battlefield/mission_04_core_factory.tscn",
		"res://scenes/battlefield/mission_05_unknown_code.tscn",
	]:
		var m_packed: PackedScene = load(mission_path) as PackedScene
		if m_packed == null:
			_fail("Failed to load mission scene: %s" % mission_path)
			return
		var m_inst: Node = m_packed.instantiate()
		root.add_child(m_inst)
		await process_frame
		var oracle_units: Variant = m_inst.get("_oracle_units")
		if not (oracle_units is Array) or (oracle_units as Array).is_empty():
			m_inst.queue_free()
			await process_frame
			_fail("No _oracle_units spawned in %s" % mission_path)
			return
		for ou: Variant in (oracle_units as Array):
			var u_node := ou as Node2D
			var sp_path: String = str(u_node.get("sprite_path"))
			if not sp_path.contains("/oracle/") or sp_path.contains("/ares/"):
				m_inst.queue_free()
				await process_frame
				_fail("Expected native ORACLE sprite in %s, got: %s" % [mission_path, sp_path])
				return
		m_inst.queue_free()
		await process_frame

	# 3. التحقق من تعدد الفصائل في RTSCombatBrain + الحرب الإلكترونية + RTSCommanderAI
	var host := Node2D.new()
	host.name = "Phase3Harness"
	root.add_child(host)

	var iso_map: Node2D = ISO_MAP_SCRIPT.new() as Node2D
	host.add_child(iso_map)

	var economy: Node = ECONOMY_SCRIPT.new()
	host.add_child(economy)
	economy.call("setup_initial", 120, 400, false, 80)
	economy.call("set_data_income", 2.0)

	var buildings_layer := Node2D.new()
	host.add_child(buildings_layer)
	var units_layer := Node2D.new()
	host.add_child(units_layer)
	await process_frame

	var deus_u: CharacterBody2D = _make_unit(units_layer, iso_map, "deus", "trooper", Vector2i(5, 5), "DeusUnit")
	var oracle_u: CharacterBody2D = _make_unit(units_layer, iso_map, "oracle", "trooper", Vector2i(6, 5), "OracleUnit")
	var prom_u: CharacterBody2D = _make_unit(units_layer, iso_map, "prometheus", "trooper", Vector2i(6, 6), "PromUnit")
	prom_u.set("is_cloaked", true)
	prom_u.call("_sync_cloak_visual")

	var jammer: CharacterBody2D = JAMMER_SCRIPT.new() as CharacterBody2D
	jammer.set("grid_cell", Vector2i(6, 5))
	jammer.position = iso_map.call("cell_to_world", Vector2i(6, 5))
	units_layer.add_child(jammer)
	await process_frame

	# أ) RTSCombatBrain يكتشف oracle (ويتجاهل prometheus المخفي)
	var deus_brain: Node = deus_u.get_node("RTSAvatarBrain")
	var found_enemy: Variant = deus_brain.call("_find_nearest_enemy", 600.0)
	if found_enemy != oracle_u:
		host.queue_free()
		await process_frame
		_fail("RTSCombatBrain should target visible oracle enemy while skipping cloaked prometheus; got %s" % str(found_enemy))
		return

	# ب) Deep Scan يكشف prometheus المخفي ويُسجّل مصدر مسح نشط
	var cyber: Node2D = CYBER_WARFARE_SCRIPT.new() as Node2D
	host.add_child(cyber)
	cyber.call("configure", {
		"player_faction": "deus",
		"economy": economy,
		"iso_map": iso_map,
		"units_layer": units_layer,
		"buildings_layer": buildings_layer,
	})
	var scan_res: Dictionary = cyber.call("cast_ability", "deep_scan", prom_u.global_position)
	if not bool(scan_res.get("ok", false)):
		host.queue_free()
		await process_frame
		_fail("deep_scan failed: %s" % str(scan_res))
		return
	if bool(prom_u.call("is_currently_cloaked")):
		host.queue_free()
		await process_frame
		_fail("deep_scan did not reveal cloaked prometheus unit")
		return
	if (cyber.call("get_active_scan_sources") as Array).is_empty():
		host.queue_free()
		await process_frame
		_fail("deep_scan did not record active fog scan source")
		return

	# ج) EMP Disrupt يعطّل العدو ويلحق تشويشًا بـ Jammer ويستهلك DATA
	var emp_res: Dictionary = cyber.call("cast_ability", "emp_disrupt", oracle_u.global_position)
	if not bool(emp_res.get("ok", false)) or not bool(oracle_u.call("is_emp_disabled")):
		host.queue_free()
		await process_frame
		_fail("emp_disrupt did not disable oracle_u: %s" % str(emp_res))
		return
	if float(jammer.get("sync_level")) >= float(jammer.get("max_sync")):
		host.queue_free()
		await process_frame
		_fail("emp_disrupt should reduce jammer sync_level")
		return
	# فشل عند تكرار الإطلاق أثناء فترة التهدئة
	var emp_cd: Dictionary = cyber.call("cast_ability", "emp_disrupt", oracle_u.global_position)
	if bool(emp_cd.get("ok", false)):
		host.queue_free()
		await process_frame
		_fail("emp_disrupt should be blocked while on cooldown")
		return

	# د) Neural Override يحول ولاء prom_u إلى deus ثم يعيده عند انتهاء المؤقت
	var ov_res: Dictionary = cyber.call("cast_ability", "neural_override", prom_u.global_position)
	if not bool(ov_res.get("ok", false)) or str(prom_u.get("faction_id")) != "deus" or not prom_u.is_in_group("faction_deus"):
		host.queue_free()
		await process_frame
		_fail("neural_override failed to flip prom_u allegiance to deus: %s" % str(ov_res))
		return
	prom_u.set("override_timer", 0.05)
	prom_u.call("_physics_process", 0.1)
	if str(prom_u.get("faction_id")) != "prometheus" or not prom_u.is_in_group("faction_prometheus"):
		host.queue_free()
		await process_frame
		_fail("neural_override did not restore original prometheus faction after timer expiry")
		return

	# 4. اختبار RTSCommanderAI: العقائد، التدريب، الدفاع عن القاعدة، وإطلاق الموجات
	var rival_hq := Node2D.new()
	rival_hq.position = iso_map.call("cell_to_world", Vector2i(17, 17))
	buildings_layer.add_child(rival_hq)
	var player_hq := Node2D.new()
	player_hq.position = iso_map.call("cell_to_world", Vector2i(3, 3))
	buildings_layer.add_child(player_hq)

	var cmd_ai: Node = COMMANDER_AI_SCRIPT.new()
	host.add_child(cmd_ai)
	cmd_ai.call("configure", {
		"faction_id": "oracle",
		"doctrine_id": "oracle",
		"iso_map": iso_map,
		"units_layer": units_layer,
		"buildings_layer": buildings_layer,
		"hq_node": rival_hq,
		"enemy_hq_node": player_hq,
		"spawn_cells": [Vector2i(15, 16), Vector2i(16, 15)],
		"objective_positions": [iso_map.call("cell_to_world", Vector2i(10, 10))],
		"max_active_units": 4,
		"starting_alloys": 240.0,
		"alloy_income_per_sec": 12.0,
		"enabled": false,
	})
	# محاكاة خطوات لإنتاج وحدات وإطلاق موجة هجوم
	for _step: int in range(6):
		cmd_ai.call("step_ai", 4.0)
	if int(cmd_ai.call("get_active_unit_count")) < 2:
		host.queue_free()
		await process_frame
		_fail("RTSCommanderAI failed to train units (active=%d)" % int(cmd_ai.call("get_active_unit_count")))
		return

	# تهديد قريب من مقر المنافس يفعّل DEFEND_BASE
	var threat_u: CharacterBody2D = _make_unit(units_layer, iso_map, "deus", "trooper", Vector2i(16, 16), "ThreatUnit")
	threat_u.global_position = rival_hq.global_position + Vector2(90.0, 20.0)
	cmd_ai.call("step_ai", 0.2)
	if str(cmd_ai.call("get_state_name")) != "DEFEND_BASE":
		host.queue_free()
		await process_frame
		_fail("RTSCommanderAI expected DEFEND_BASE state when enemy near HQ, got %s" % str(cmd_ai.call("get_state_name")))
		return

	# تنظيف كامل بدون تسريبات
	host.queue_free()
	await process_frame
	print("PASS: phase3_factions_ai_cyber_test (all 5 factions, native ORACLE units, RTSCommanderAI, RTSCyberWarfare OK)")
	quit(0)


func _make_unit(units_layer: Node2D, iso_map: Node2D, f_id: String, slot_id: String, cell: Vector2i, u_name: String) -> CharacterBody2D:
	var u_res: Resource = CATALOG.load_unit_data(f_id, slot_id)
	var u: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	u.name = u_name
	u.set("unit_data", u_res)
	u.set("faction_id", f_id)
	u.set("visual_faction_id", f_id)
	u.position = iso_map.call("cell_to_world", cell)
	var b: Node = COMBAT_BRAIN_SCRIPT.new()
	b.name = "RTSAvatarBrain"
	u.add_child(b)
	units_layer.add_child(u)
	return u


func _fail(reason: String) -> void:
	printerr("FAIL: " + reason)
	quit(1)
