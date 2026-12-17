extends SceneTree

## اختبار المرحلة الرابعة (Phase 4):
## 1) نظام RPG القائد (4 مسارات، نقاط المهارة، الحد الأقصى 3، المعاملات، الحفظ)
## 2) القرارات الأخلاقية/السياسية + العلاقات الدبلوماسية + النهايات الخمس (GDD v1.0)
## 3) مهام الحملة 8 إلى 14 (تحميل، تنفيذ الأهداف، اكتمال، وتسجيل في CampaignState)
## 4) لوحات RPG والقرارات + خيارات Skirmish المتقدمة في ConflictScenariosHub

const RPG := preload("res://scripts/core/rts_commander_rpg.gd")
const DECISIONS := preload("res://scripts/core/rts_campaign_decisions.gd")
const REGISTRY := preload("res://scripts/core/rts_conflict_registry.gd")
const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const RPG_PANEL_SCRIPT := preload("res://ui/hud/rts_commander_rpg_panel.gd")
const DECISION_DIALOG_SCRIPT := preload("res://ui/hud/rts_campaign_decision_dialog.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	printerr("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	var cs: Node = root.get_node_or_null("CampaignState")
	if cs == null:
		_fail("CampaignState autoload missing")
		return
	cs.call("reset_progress")

	# 1) فحص RPG القائد
	var zero_mods: Dictionary = cs.call("get_commander_modifiers") as Dictionary
	if not is_equal_approx(float(zero_mods.get("unit_sync_mult", 0.0)), 1.0):
		_fail("Initial unit_sync_mult must be 1.0")
		return
	cs.call("award_commander_xp", 420) # => 2 skill points (level 3)
	if int(cs.call("get_commander_level")) != 3 or int(cs.get("commander_points")) < 2:
		_fail("XP reward must level commander to 3 with >=2 points")
		return
	if not bool(cs.call("upgrade_commander_track", "military_command")):
		_fail("Failed to upgrade military_command")
		return
	if not bool(cs.call("upgrade_commander_track", "cyber_intelligence")):
		_fail("Failed to upgrade cyber_intelligence")
		return
	var upgraded_mods: Dictionary = cs.call("get_commander_modifiers") as Dictionary
	if float(upgraded_mods.get("unit_sync_mult", 1.0)) <= 1.05:
		_fail("military_command must boost unit_sync_mult")
		return
	if float(upgraded_mods.get("cyber_cost_mult", 1.0)) >= 0.95:
		_fail("cyber_intelligence must reduce cyber_cost_mult")
		return

	# الحد الأقصى 3 للمسار
	cs.set("commander_points", 10)
	for _k: int in range(5):
		cs.call("upgrade_commander_track", "adaptive_intelligence")
	var tracks_dict: Dictionary = cs.get("commander_tracks") as Dictionary
	if int(tracks_dict.get("adaptive_intelligence", 0)) != RPG.MAX_LEVEL:
		_fail("Track must clamp at MAX_LEVEL=3")
		return

	# 2) فحص القرارات الدبلوماسية والنهايات الـ 5
	cs.call("record_moral_choice", "dec_unknown_code", "share_with_oracle")
	if int(cs.call("get_faction_standing", "oracle")) <= 25:
		_fail("ORACLE standing must include base delta + adaptive_intelligence diplomacy bonus")
		return

	var e_order: Dictionary = DECISIONS.evaluate_ending({"ares": 40}, {"dec_last_decision": "final_order"})
	var e_council: Dictionary = DECISIONS.evaluate_ending({"ares": 35, "gaia": 35, "oracle": 35, "prometheus": 35}, {"dec_last_decision": "final_council"})
	var e_human: Dictionary = DECISIONS.evaluate_ending({"gaia": 50}, {"dec_last_decision": "final_human_return"})
	var e_sing: Dictionary = DECISIONS.evaluate_ending({"prometheus": 50}, {"dec_last_decision": "final_singularity"})
	var e_creator: Dictionary = DECISIONS.evaluate_ending({"oracle": 50}, {"dec_last_decision": "final_unknown_creator"})
	var endings_ok: bool = (
		str(e_order.get("id")) == "the_perfect_order"
		and str(e_council.get("id")) == "machine_council"
		and str(e_human.get("id")) == "human_return"
		and str(e_sing.get("id")) == "the_singularity"
		and str(e_creator.get("id")) == "the_unknown_creator"
	)
	if not endings_ok:
		_fail("Deterministic evaluation of the 5 GDD endings failed")
		return

	var unlocked_end: Dictionary = cs.call("evaluate_campaign_ending", true) as Dictionary
	var ue_map: Dictionary = cs.get("unlocked_endings") as Dictionary
	if not bool(ue_map.get(str(unlocked_end.get("id", "")), false)):
		_fail("evaluate_campaign_ending(true) must record unlocked ending")
		return

	# 3) فحص واجهات RPG والقرارات + Skirmish Hub
	var rpg_panel: PanelContainer = RPG_PANEL_SCRIPT.new() as PanelContainer
	root.add_child(rpg_panel)
	await process_frame
	rpg_panel.call("open_panel")
	rpg_panel.queue_free()

	var dec_dlg: PanelContainer = DECISION_DIALOG_SCRIPT.new() as PanelContainer
	root.add_child(dec_dlg)
	await process_frame
	dec_dlg.call("open_decision", "dec_last_decision", true)
	dec_dlg.call("open_ending", e_council)
	dec_dlg.queue_free()

	REGISTRY.configure_skirmish_options(2, "blitz", "aggressive")
	var start_res: Dictionary = REGISTRY.get_starting_resources()
	if int(start_res.get("alloys", 0)) != 1000 or DIFFICULTY.get_tier() != 2:
		_fail("Skirmish options must set difficulty=2 and blitz alloys=1000")
		return

	var hub_packed: PackedScene = load("res://scenes/battlefield/conflict_scenarios_hub.tscn") as PackedScene
	if hub_packed == null:
		_fail("conflict_scenarios_hub.tscn failed to load")
		return
	var hub_inst: Node = hub_packed.instantiate()
	root.add_child(hub_inst)
	await process_frame
	if hub_inst.find_child("SkirmishDifficultyOption", true, false) == null:
		_fail("ConflictScenariosHub missing SkirmishDifficultyOption")
		hub_inst.queue_free()
		return
	hub_inst.queue_free()
	await process_frame

	# 4) اختبار المهام الجديدة 08..14 كاملة
	for mid: String in [
		"mission_08_oracles_vision",
		"mission_09_golden_city",
		"mission_10_broken_alliance",
		"mission_11_lost_origin",
		"mission_12_prime_code",
		"mission_13_gods_at_war",
		"mission_14_last_decision",
	]:
		if not await _test_campaign_mission(mid, cs):
			return

	# تنظيف الحالة حتى لا يتأثر ملف حفظ اللاعب
	REGISTRY.configure_skirmish_options(1, "standard", "balanced")
	cs.call("reset_progress")
	await process_frame

	print("PASS: phase4_rpg_campaign_skirmish_test (4 RPG tracks, 5 endings, missions 08-14, skirmish options OK)")
	quit(0)


func _test_campaign_mission(mid: String, cs: Node) -> bool:
	var scene_path: String = "res://scenes/battlefield/%s.tscn" % mid
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		_fail("Failed to load scene: %s" % scene_path)
		return false
	var m: Node2D = packed.instantiate() as Node2D
	root.add_child(m)
	await process_frame
	await process_frame

	m.call("_on_building_placed", null, "deus_power_plant", Vector2i.ZERO)
	m.call("_on_building_placed", null, "deus_unit_factory", Vector2i.ZERO)

	var rel_arr: Array = m.get("relays") as Array
	for r in rel_arr:
		if r is Node2D and is_instance_valid(r):
			(r as Node2D).call("force_activate_for_test")

	var frag_arr: Array = m.get("fragments") as Array
	for f in frag_arr:
		if f is Node2D and is_instance_valid(f):
			(f as Node2D).call("force_collect_for_test")

	var jam: Node2D = m.get("signal_jammer") as Node2D
	if jam != null and is_instance_valid(jam):
		jam.call("apply_sync_disruption", 9999.0)

	var en_arr: Array = m.get("enemy_units") as Array
	for e in en_arr:
		if e is Node2D and is_instance_valid(e):
			(e as Node2D).call("apply_sync_disruption", 9999.0)

	for _i: int in range(4):
		await process_frame
	await physics_frame
	m.call("_check_mission_victory")
	await process_frame

	if not bool(m.get("is_mission_complete")):
		_fail("%s did not reach is_mission_complete" % mid)
		m.queue_free()
		return false
	if not bool(cs.call("is_stage_completed", mid)):
		_fail("%s was not recorded in CampaignState" % mid)
		m.queue_free()
		return false

	m.queue_free()
	await process_frame
	await process_frame
	return true
