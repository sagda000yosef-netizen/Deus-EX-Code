extends SceneTree

## اختبار شامل للحزمة 1 والحزمة 2:
## - نظام الصعوبة الثلاثي وتأثيره على الموارد وقوة الخصوم والتراجع التكتيكي
## - أمر الهجوم-التحرك Attack-Move [A] وعقل القتال الذكي (AIState.ATTACK_MOVING / RETREATING)
## - قائمة الإيقاف المؤقت ESC وشريط أوامر الفرقة والرادار القابل للطي ومقوّم النجوم
## - تعميم الأنظمة على جميع مراحل الحملة الـ 4 + سيناريوهات الصراع + بروتوكول الخصم

const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const COMBAT_BRAIN := preload("res://scripts/ai/rts_combat_brain.gd")
const COMBAT_UNIT := preload("res://scripts/combat/rts_combat_unit.gd")
const SELECTION_MGR := preload("res://scripts/managers/rts_selection_manager.gd")
const UNIT_BOT_RES := preload("res://data/units/deus_combat_bot.tres")
const UNIT_ARES_RES := preload("res://data/units/ares_assault_bot.tres")


func _init() -> void:
	call_deferred("_run_all")


func _fail(msg: String) -> void:
	DIFFICULTY.set_tier(1, true)
	var st: SceneTree = self
	st.paused = false
	push_error("TEST FAIL: " + msg)
	quit(1)


func _run_all() -> void:
	await process_frame

	if not _test_difficulty_tiers():
		return
	if not await _test_attack_move_and_smart_ai():
		return
	if not await _test_mission01_hud_pause_radar_debrief():
		return
	if not await _test_cross_stage_systems():
		return

	DIFFICULTY.set_tier(1, true)
	print("ALL_BATTLE_POLISH_AND_DEPTH_TESTS_PASSED")
	quit(0)


func _test_difficulty_tiers() -> bool:
	DIFFICULTY.set_tier(0, false)
	if DIFFICULTY.get_enemy_sync_mult() >= 0.9 or DIFFICULTY.is_ai_retreat_enabled():
		_fail("Difficulty tier 0 multipliers/retreat mismatch")
		return false

	DIFFICULTY.set_tier(2, false)
	if DIFFICULTY.get_enemy_sync_mult() <= 1.1 or DIFFICULTY.get_player_resource_mult() >= 1.0 or not DIFFICULTY.is_ai_retreat_enabled():
		_fail("Difficulty tier 2 multipliers/retreat mismatch")
		return false

	DIFFICULTY.set_tier(1, false)
	if absf(DIFFICULTY.get_enemy_sync_mult() - 1.0) > 0.001 or absf(DIFFICULTY.get_player_resource_mult() - 1.0) > 0.001:
		_fail("Difficulty tier 1 (Balanced) not 1.0")
		return false

	return true


func _test_attack_move_and_smart_ai() -> bool:
	DIFFICULTY.set_tier(1, false)
	var host := Node2D.new()
	root.add_child(host)

	var units_layer := Node2D.new()
	host.add_child(units_layer)

	var ally: CharacterBody2D = COMBAT_UNIT.new() as CharacterBody2D
	ally.set("unit_data", UNIT_BOT_RES)
	ally.set("faction_id", "deus")
	ally.position = Vector2(100.0, 100.0)
	var ally_brain := COMBAT_BRAIN.new()
	ally_brain.name = "RTSAvatarBrain"
	ally.add_child(ally_brain)
	units_layer.add_child(ally)

	var enemy: CharacterBody2D = COMBAT_UNIT.new() as CharacterBody2D
	enemy.set("unit_data", UNIT_ARES_RES)
	enemy.set("faction_id", "ares")
	enemy.set("permanent_neutralize_on_zero", true)
	enemy.position = Vector2(560.0, 100.0)
	var enemy_brain := COMBAT_BRAIN.new()
	enemy_brain.name = "RTSAvatarBrain"
	enemy.add_child(enemy_brain)
	units_layer.add_child(enemy)

	var sel := SELECTION_MGR.new() as Node2D
	sel.set("units_container", units_layer)
	host.add_child(sel)
	await process_frame

	var pick: Array[Node2D] = [ally]
	sel.call("select_units", pick)
	sel.call("set_attack_move_mode", true)
	if not bool(sel.get("attack_move_mode")):
		_fail("set_attack_move_mode(true) failed")
		return false

	var issued: int = int(sel.call("issue_attack_move_to", Vector2(900.0, 100.0)))
	if issued != 1 or bool(sel.get("attack_move_mode")):
		_fail("issue_attack_move_to failed or left mode active")
		return false
	if int(ally_brain.get("current_state")) != COMBAT_BRAIN.AIState.ATTACK_MOVING:
		_fail("Expected ally brain AIState.ATTACK_MOVING, got %d" % int(ally_brain.get("current_state")))
		return false

	# تقريب العدو ضمن مجال الرؤية => يدخل ENGAGING ثم يعود لـ ATTACK_MOVING بعد تحييد العدو
	enemy.position = Vector2(240.0, 100.0)
	for _i: int in range(18):
		await physics_frame
	if int(ally_brain.get("current_state")) != COMBAT_BRAIN.AIState.ENGAGING:
		_fail("Expected ATTACK_MOVING unit to engage spotted enemy, state=%d" % int(ally_brain.get("current_state")))
		return false

	enemy.call("apply_sync_disruption", 9999.0)
	for _j: int in range(4):
		await physics_frame
	if int(ally_brain.get("current_state")) != COMBAT_BRAIN.AIState.ATTACK_MOVING:
		_fail("Expected unit to resume ATTACK_MOVING after enemy standby, state=%d" % int(ally_brain.get("current_state")))
		return false

	# تفعيل التراجع التكتيكي عند انخفاض تزامن وحدة عدو ثانية إلى 20%
	var enemy2: CharacterBody2D = COMBAT_UNIT.new() as CharacterBody2D
	enemy2.set("unit_data", UNIT_ARES_RES)
	enemy2.set("faction_id", "ares")
	enemy2.position = Vector2(260.0, 140.0)
	var enemy2_brain := COMBAT_BRAIN.new()
	enemy2_brain.name = "RTSAvatarBrain"
	enemy2.add_child(enemy2_brain)
	units_layer.add_child(enemy2)
	await process_frame

	enemy2_brain.call("issue_attack_order", ally)
	enemy2.call("apply_sync_disruption", float(enemy2.get("max_sync")) * 0.80)
	for _k: int in range(4):
		await physics_frame
	if int(enemy2_brain.get("current_state")) != COMBAT_BRAIN.AIState.RETREATING:
		_fail("Expected low-sync AI enemy to enter AIState.RETREATING, got %d" % int(enemy2_brain.get("current_state")))
		return false

	host.queue_free()
	await process_frame
	return true


func _test_mission01_hud_pause_radar_debrief() -> bool:
	var packed: PackedScene = load("res://scenes/battlefield/mission_01_system_reboot.tscn") as PackedScene
	var m1: Node2D = packed.instantiate() as Node2D
	root.add_child(m1)
	await process_frame
	await process_frame

	var pause_menu: CanvasLayer = m1.get("pause_menu") as CanvasLayer
	var squad_bar: PanelContainer = m1.get("squad_bar") as PanelContainer
	var radar: Control = m1.get("radar_widget") as Control
	var debrief: Node = m1.get("mission_debrief") as Node
	if pause_menu == null or squad_bar == null or radar == null or debrief == null:
		_fail("Mission 01 missing pause_menu / squad_bar / radar_widget / mission_debrief")
		return false

	# 1. اختبار قائمة الإيقاف المؤقت ESC
	pause_menu.call("open_pause")
	if not bool(pause_menu.call("is_paused")) or not paused:
		_fail("open_pause() did not pause SceneTree")
		return false
	pause_menu.call("close_pause")
	if bool(pause_menu.call("is_paused")) or paused:
		_fail("close_pause() did not resume SceneTree")
		return false

	# 2. اختبار شريط الفرقة المحددة (يبدأ مطويًا + يفتح بالزر + زر Attack-Move [A])
	var sq_toggle: Button = m1.find_child("SquadToggleButton", true, false) as Button
	var sq_details: Control = m1.find_child("SquadDetailsBox", true, false) as Control
	if sq_toggle == null or sq_details == null or sq_details.visible:
		_fail("SquadDetailsBox must start collapsed behind SquadToggleButton")
		return false
	sq_toggle.emit_signal("pressed")
	if not sq_details.visible:
		_fail("SquadToggleButton did not expand SquadDetailsBox")
		return false
	var atk_btn: Button = m1.find_child("AttackMoveButton", true, false) as Button
	if atk_btn == null:
		_fail("AttackMoveButton missing in SquadCommandBar")
		return false
	atk_btn.emit_signal("pressed")
	var sel_mgr: Node2D = m1.get("selection_manager") as Node2D
	if not bool(sel_mgr.get("attack_move_mode")):
		_fail("Clicking AttackMoveButton did not enable attack_move_mode")
		return false
	sel_mgr.call("set_attack_move_mode", false)

	# 3. اختبار الخريطة المصغرة (تبدأ مطوية ثم تفتح وتغلق بالزر)
	var radar_panel: Control = m1.find_child("TacticalMinimapPanel", true, false) as Control
	var radar_toggle: Button = m1.find_child("ToggleRadarButton", true, false) as Button
	if radar_panel == null or radar_toggle == null or radar_panel.visible:
		_fail("TacticalMinimapPanel must start collapsed behind ToggleRadarButton")
		return false
	radar_toggle.emit_signal("pressed")
	if not radar_panel.visible:
		_fail("ToggleRadarButton did not expand TacticalMinimapPanel")
		return false
	radar_toggle.emit_signal("pressed")
	if radar_panel.visible:
		_fail("ToggleRadarButton did not collapse TacticalMinimapPanel again")
		return false

	# 4. اختبار مقوّم الأداء بعد المهمة (3 نجوم للسرعة والصمود)
	var v_panel: PanelContainer = m1.get("_victory_panel") as PanelContainer
	var summary: Dictionary = debrief.call("attach_to_victory_panel", v_panel, 95.0) as Dictionary
	if int(summary.get("stars", 0)) != 3:
		_fail("Expected 3 stars for fast zero-standby win, got %d" % int(summary.get("stars", 0)))
		return false
	if v_panel.find_child("DebriefSummaryBox", true, false) == null:
		_fail("DebriefSummaryBox not injected into VictoryPanel")
		return false

	m1.queue_free()
	await process_frame
	return true


func _test_cross_stage_systems() -> bool:
	var scenes: Array[String] = [
		"res://scenes/battlefield/mission_02_lost_signal.tscn",
		"res://scenes/battlefield/mission_03_first_contact.tscn",
		"res://scenes/battlefield/mission_04_core_factory.tscn",
		"res://scenes/battlefield/mission_05_unknown_code.tscn",
		"res://scenes/battlefield/deus_mining_diplomacy_hub.tscn",
		"res://scenes/battlefield/mission_gaia_equilibrium.tscn",
		"res://scenes/battlefield/scenario_01_prophecy_forest.tscn",
	]
	for sp: String in scenes:
		var packed: PackedScene = load(sp) as PackedScene
		var inst: Node = packed.instantiate()
		root.add_child(inst)
		await process_frame
		for required_name: String in ["RTSPauseMenu", "RTSRadarSystem", "RTSSquadCommandBar", "RTSMissionDebrief"]:
			if inst.find_child(required_name, true, false) == null:
				_fail("%s missing in stage %s" % [required_name, sp])
				return false
		var mm: Control = inst.find_child("TacticalMinimapPanel", true, false) as Control
		if mm != null and mm.visible:
			_fail("TacticalMinimapPanel must start collapsed in %s" % sp)
			return false
		var collapsible_panels: Array[String] = [
			"ObjectivesPanel", "CyberWarfareBar", "MissionCommandDrawer", "GaiaProductionDock",
			"ArenaInfoBar", "BottomCommandBar", "ScenarioControlsDrawer", "SquadDetailsBox",
		]
		for coll_name: String in collapsible_panels:
			var cn: Control = inst.find_child(coll_name, true, false) as Control
			if cn != null and cn.visible:
				_fail("%s must start collapsed in %s" % [coll_name, sp])
				return false
		if sp.ends_with("scenario_01_prophecy_forest.tscn"):
			var buffed: int = int(inst.call("_trigger_rival_faction_protocol"))
			if buffed <= 0:
				_fail("Expected rival AI faction protocol to buff rival units in conflict scenario")
				return false
		inst.queue_free()
		await process_frame
	return true
