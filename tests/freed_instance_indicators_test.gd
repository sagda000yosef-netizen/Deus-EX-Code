extends SceneTree

# cspell:disable
## اختبار انحدار: مراجع محرَّرة (freed instances) في مؤشرات حافة الشاشة والمجموعات والاختيار.
## يُعيد إنتاج الخطأ:
##   "Left operand of 'is' is a previously freed instance"
## الذي كان يظهر عند تدمير وحدة ما زالت مسجَّلة كهدف أو ضمن مجموعة أو محدَّدة.

const INDICATORS := preload("res://scripts/managers/rts_offscreen_indicators.gd")
const SELECTION_MGR := preload("res://scripts/managers/rts_selection_manager.gd")
const COMBAT_UNIT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN := preload("res://scripts/ai/rts_combat_brain.gd")
const UNIT_BOT_RES := preload("res://data/units/deus_combat_bot.tres")
const UNIT_ARES_RES := preload("res://data/units/ares_assault_bot.tres")


func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	push_error("FAIL: " + msg)
	print("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	var host := Node2D.new()
	root.add_child(host)

	var units_layer := Node2D.new()
	host.add_child(units_layer)

	var cam := Camera2D.new()
	cam.zoom = Vector2(1.0, 1.0)
	host.add_child(cam)

	# 1) هدف مؤشر (objective marker) لمرجع سيُحرَّر
	var doomed: CharacterBody2D = COMBAT_UNIT.new() as CharacterBody2D
	doomed.set("unit_data", UNIT_ARES_RES)
	doomed.set("faction_id", "ares")
	doomed.position = Vector2(4000.0, 4000.0)
	var doomed_brain := COMBAT_BRAIN.new()
	doomed_brain.name = "RTSAvatarBrain"
	doomed.add_child(doomed_brain)
	units_layer.add_child(doomed)

	# 2) مجموعة عقد لمرجع سيُحرَّر
	var doomed_group: CharacterBody2D = COMBAT_UNIT.new() as CharacterBody2D
	doomed_group.set("unit_data", UNIT_ARES_RES)
	doomed_group.set("faction_id", "ares")
	doomed_group.position = Vector2(5000.0, 5000.0)
	units_layer.add_child(doomed_group)

	# 3) وحدة محدَّدة لمرجع سيُحرَّر (مجموعة تحكم)
	var doomed_selected: CharacterBody2D = COMBAT_UNIT.new() as CharacterBody2D
	doomed_selected.set("unit_data", UNIT_BOT_RES)
	doomed_selected.set("faction_id", "deus")
	doomed_selected.position = Vector2(120.0, 120.0)
	units_layer.add_child(doomed_selected)

	var sel := SELECTION_MGR.new() as Node2D
	sel.set("units_container", units_layer)
	host.add_child(sel)

	var ind: Control = INDICATORS.new()
	host.add_child(ind)

	await process_frame

	ind.call("configure", cam, units_layer, null, "deus")
	ind.call("set_objective_marker", "doomed_objective", doomed, "هدف محرَّر", Color("#EF4444"), "⚠", 1)
	ind.call("track_node_group", "doomed_group", [doomed_group], "مجموعة محرَّرة", Color("#FB923C"), "⚔", 2)
	ind.call("set_auto_track_enemies", "ares", "أعداء", Color("#EF4444"), "⚔")

	var pick: Array[Node2D] = [doomed_selected]
	sel.call("select_units", pick)
	sel.call("assign_control_group", 1)

	# حذف فوري للعقد (freed instances) مع بقاء مراجعها في المؤشرات/المجموعات
	doomed.free()
	doomed_group.free()
	doomed_selected.free()
	await process_frame

	# الأسطر التالية كانت ترمي خطأ المراجع المحرَّرة قبل الإصلاح
	ind.call("refresh_now")
	ind.call("trigger_attack_alert", Vector2(900.0, 900.0), "هجوم!")
	ind.call("refresh_now")
	ind.call("focus_indicator_by_id", "doomed_objective")
	ind.call("focus_indicator_by_id", "doomed_group")
	await process_frame

	sel.call("select_control_group", 1)
	sel.call("issue_move_to", Vector2(300.0, 300.0))

	# هدف Vec2 عادي يجب أن يظل صالحًا
	var vec_res: Dictionary = ind.call("_resolve_target_world_pos", Vector2(10.0, 20.0)) as Dictionary
	if not bool(vec_res.get("valid", false)):
		_fail("Vector2 target must remain valid")
		return

	# مرجع محرَّر يجب أن يعود غير صالح بلا خطأ
	var dead_res: Dictionary = ind.call("_resolve_target_world_pos", doomed) as Dictionary
	var dead_res2: Dictionary = ind.call("_resolve_target_world_pos", null) as Dictionary
	if bool(dead_res.get("valid", true)) or bool(dead_res2.get("valid", true)):
		_fail("freed/null targets must resolve as invalid")
		return

	# مجموعة تحوي مراجع محرَّرة يجب أن تعطي centroid غير صالح
	var centroid: Dictionary = ind.call("_compute_group_centroid", [doomed, doomed_group]) as Dictionary
	if bool(centroid.get("valid", true)):
		_fail("freed group members must not produce a centroid")
		return

	# 4) اختبار انحدار RTSCombatBrain و RTSCombatUnit عند تحرير target_enemy أثناء الاشتباك أو الثبات
	var attacker: CharacterBody2D = COMBAT_UNIT.new() as CharacterBody2D
	attacker.set("unit_data", UNIT_BOT_RES)
	attacker.set("faction_id", "deus")
	attacker.position = Vector2(200.0, 200.0)
	var attacker_brain := COMBAT_BRAIN.new()
	attacker_brain.name = "RTSCombatBrain"
	attacker.add_child(attacker_brain)
	units_layer.add_child(attacker)

	var victim: CharacterBody2D = COMBAT_UNIT.new() as CharacterBody2D
	victim.set("unit_data", UNIT_ARES_RES)
	victim.set("faction_id", "ares")
	victim.position = Vector2(260.0, 200.0)
	units_layer.add_child(victim)
	await physics_frame

	attacker_brain.call("issue_attack_order", victim)
	# تحرير الهدف مباشرةً مع بقاء المرجع داخل target_enemy
	victim.free()
	await physics_frame
	await physics_frame

	if not bool(attacker_brain.call("_is_target_invalid", victim)):
		_fail("RTSCombatBrain._is_target_invalid must return true for a freed target")
		return
	attacker_brain.call("issue_attack_order", victim)
	attacker_brain.call("_maybe_start_tactical_retreat", victim)
	attacker.call("fire_pulse_at", victim)

	var victim2: CharacterBody2D = COMBAT_UNIT.new() as CharacterBody2D
	victim2.set("unit_data", UNIT_ARES_RES)
	victim2.set("faction_id", "ares")
	victim2.position = Vector2(260.0, 200.0)
	units_layer.add_child(victim2)
	await physics_frame
	attacker_brain.set("target_enemy", victim2)
	attacker_brain.set("current_state", COMBAT_BRAIN.AIState.HOLD)
	victim2.free()
	await physics_frame

	host.queue_free()
	await process_frame
	print("PASS: freed instances are safely ignored by indicators, groups, combat brain, and combat unit.")
	quit(0)
