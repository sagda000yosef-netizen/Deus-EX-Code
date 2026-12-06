extends SceneTree

## اختبار المرحلة الخامسة (Phase 5): الجاهزية للإطلاق والأداء والتكامل الشامل
## 1) التحقق من إعدادات التصدير export_presets.cfg واستبعاد الأصول الخام (>118 MB) وأدوات التطوير.
## 2) اختبار الإجهاد والأداء لمعركة حية من 44 وحدة (ORACLE ضد PROMETHEUS) بجميع أنواع الدرونات والوحدات.
## 3) اختبار مسار اللاعب الكامل من ملف حفظ جديد (القائمة الرئيسية -> المقدمة -> خريطة الـ 14 مرحلة -> RPG/نهايات -> Skirmish).

const REGISTRY := preload("res://scripts/core/rts_conflict_registry.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const SAVE_MGR := preload("res://core/local_save_manager.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	printerr("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	# 1) فحص إعدادات التصدير
	if not FileAccess.file_exists("res://export_presets.cfg"):
		_fail("Missing export_presets.cfg")
		return
	var preset_txt: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	for excluded: String in ["assets/originals/*", "tests/*", "tools/*", "docs/*", "addons/*"]:
		if not preset_txt.contains(excluded):
			_fail("export_presets.cfg missing exclude filter: %s" % excluded)
			return
	if not preset_txt.contains("DeusExCode.exe"):
		_fail("export_presets.cfg missing Windows Desktop export_path")
		return

	# 2) اختبار الإجهاد 44 وحدة (22 ORACLE ضد 22 PROMETHEUS)
	var sc_packed: PackedScene = load("res://scenes/battlefield/scenario_01_prophecy_forest.tscn") as PackedScene
	if sc_packed == null:
		_fail("Failed to load scenario_01_prophecy_forest.tscn")
		return
	var sc: Node = sc_packed.instantiate()
	root.add_child(sc)
	await process_frame

	sc.call("set_factions", "oracle", "prometheus")
	await process_frame

	var iso_map: Node2D = sc.get("iso_map") as Node2D
	var oracle_roster: Array = (REGISTRY.get_faction("oracle").get("roster", []) as Array)
	var prom_roster: Array = (REGISTRY.get_faction("prometheus").get("roster", []) as Array)
	if oracle_roster.size() < 5 or prom_roster.size() < 5:
		_fail("Expected >=5 units in ORACLE & PROMETHEUS rosters for stress battle")
		sc.queue_free()
		return

	for i: int in range(19):
		var c_p := Vector2i(4 + (i % 5), 14 + floori(float(i) / 5.0))
		var c_r := Vector2i(14 + (i % 5), 5 + floori(float(i) / 5.0))
		sc.call("_spawn_faction_unit", "oracle", "deus", oracle_roster[i % oracle_roster.size()], c_p, "StressOracle_%d" % i)
		sc.call("_spawn_faction_unit", "prometheus", "ares", prom_roster[i % prom_roster.size()], c_r, "StressProm_%d" % i)

	var p_group: Array[Node] = get_nodes_in_group("faction_deus")
	var r_group: Array[Node] = get_nodes_in_group("faction_ares")
	var active_combat_units: int = 0
	var units_layer: Node2D = sc.get("units_layer") as Node2D
	if units_layer != null:
		for ch: Node in units_layer.get_children():
			if ch.get("sync_level") != null and ch.has_method("apply_sync_disruption"):
				active_combat_units += 1

	if active_combat_units < 40:
		_fail("Stress benchmark expected >= 40 combat units, got %d (deus=%d ares=%d)" % [active_combat_units, p_group.size(), r_group.size()])
		sc.queue_free()
		return

	var cyber: Node2D = sc.get("cyber_warfare") as Node2D
	if cyber != null:
		cyber.call("cast_ability", "deep_scan", iso_map.call("cell_to_world", Vector2i(12, 12)))
	var ai_cmd: Node = sc.get("commander_ai") as Node
	if ai_cmd != null and ai_cmd.has_method("step_ai"):
		ai_cmd.call("step_ai", 0.5)

	var t0: int = Time.get_ticks_usec()
	var frames_bench: int = 40
	for _f: int in range(frames_bench):
		await physics_frame
		await process_frame
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var avg_ms: float = elapsed_ms / float(frames_bench)
	print("BENCHMARK: %d combat units x %d frames = %.2f ms total (%.2f ms/frame)" % [active_combat_units, frames_bench, elapsed_ms, avg_ms])
	if avg_ms > 120.0:
		_fail("Headless stress frame budget exceeded: %.2f ms/frame" % avg_ms)
		sc.queue_free()
		return

	sc.queue_free()
	await process_frame
	await process_frame

	# 3) اختبار End-to-End من حفظ جديد نظيف
	var cs: Node = root.get_node_or_null("CampaignState")
	if cs == null:
		_fail("CampaignState autoload missing")
		return
	cs.call("reset_progress")
	SAVE_MGR.reset_intro_seen()
	FLOW.reset_intro_session()

	for flow_scene_path: String in [
		FLOW.MAIN_MENU_SCENE,
		FLOW.INTRO_SCENE,
		FLOW.SECTOR_MAP_SCENE,
		FLOW.CONFLICT_HUB_SCENE,
	]:
		var fp: PackedScene = load(flow_scene_path) as PackedScene
		if fp == null:
			_fail("E2E failed to load: %s" % flow_scene_path)
			return
		var inst: Node = fp.instantiate()
		root.add_child(inst)
		await process_frame
		inst.queue_free()
		await process_frame

	if FLOW.get_stage_count() != 14:
		_fail("E2E expected 14 campaign stages, got %d" % FLOW.get_stage_count())
		return

	for s: Dictionary in FLOW.STAGES:
		cs.call("complete_stage", str(s["id"]))
	cs.call("upgrade_commander_track", "military_command")
	cs.call("upgrade_commander_track", "cyber_intelligence")
	cs.call("record_moral_choice", "dec_last_decision", "final_council")
	var end_res: Dictionary = cs.call("evaluate_campaign_ending", true) as Dictionary
	if str(end_res.get("id", "")) != "machine_council":
		_fail("E2E ending mismatch: expected machine_council, got %s" % str(end_res.get("id", "")))
		return

	# تنظيف ملف الحفظ بعد الاختبار
	cs.call("reset_progress")
	SAVE_MGR.reset_intro_seen()
	FLOW.reset_intro_session()
	await process_frame

	print("PASS: phase5_perf_and_e2e_test (export preset, %d-unit %.2fms/f stress, 14-stage E2E OK)" % [active_combat_units, avg_ms])
	quit(0)
