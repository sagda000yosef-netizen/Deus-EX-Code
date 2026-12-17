extends SceneTree

## اختبار شامل للتوجيه التفاعلي (أول 90 ثانية) ومؤشرات حافة الشاشة للأهداف والهجمات.

const INDICATORS_SCRIPT := preload("res://scripts/managers/rts_offscreen_indicators.gd")
const CAMERA_SCRIPT := preload("res://scripts/managers/rts_camera.gd")
const BLD_PP_RES := preload("res://data/buildings/deus_power_plant.tres")
const BLD_UF_RES := preload("res://data/buildings/deus_unit_factory.tres")
const UNIT_RECON_RES := preload("res://data/units/deus_recon_drone.tres")
const SPRITE_RECON: String = "res://assets/processed/deus/units/deus_recon_drone.png"


func _init() -> void:
	call_deferred("_run_all")


func _fail(msg: String) -> void:
	push_error("TEST FAIL: " + msg)
	quit(1)


func _run_all() -> void:
	await process_frame

	if not await _test_offscreen_indicators_math():
		return
	if not await _test_mission01_onboarding_flow():
		return
	if not await _test_mission01_skip():
		return
	if not await _test_cross_stage_indicators():
		return

	print("ALL_ONBOARDING_AND_INDICATORS_TESTS_PASSED")
	quit(0)


func _test_offscreen_indicators_math() -> bool:
	var host := Node2D.new()
	root.add_child(host)

	var cam := CAMERA_SCRIPT.new() as Camera2D
	host.add_child(cam)
	cam.configure_bounds(Rect2(-2000.0, -2000.0, 6000.0, 6000.0), Vector2(0.0, -180.0))
	cam.global_position = Vector2.ZERO
	cam.zoom = Vector2.ONE

	var hud := CanvasLayer.new()
	host.add_child(hud)
	var ui_root := Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(ui_root)

	var ind := INDICATORS_SCRIPT.new() as Control
	ui_root.add_child(ind)
	ind.configure(cam, null, null, "deus")

	# هدف داخل الشاشة (0,0) وآخر خارجها (2400, 1200)
	ind.set_objective_marker("on_screen_obj", Vector2(20.0, 20.0), "قريب", Color("#00FFA3"), "★", 1)
	ind.set_objective_marker("far_obj", Vector2(2400.0, 1200.0), "هدف بعيد", Color("#FBBF24"), "⚔", 2)
	await process_frame

	if ind.get_offscreen_count() != 1:
		_fail("Expected exactly 1 offscreen indicator, got %d" % ind.get_offscreen_count())
		return false

	var list: Array[Dictionary] = ind.get_offscreen_indicators()
	var far_item: Dictionary = list[0]
	var ep: Vector2 = far_item["edge_pos"] as Vector2
	var vp: Vector2 = ind.get_viewport_rect().size
	if ep.x < 53.0 or ep.x > vp.x - 53.0 or ep.y < 71.0 or ep.y > vp.y - 71.0:
		_fail("Edge position out of clamped viewport padding: %s for vp=%s" % [str(ep), str(vp)])
		return false

	# تفعيل هجومين متجاورين (< 180px) يجب أن يُدمجا في إنذار هجوم واحد
	ind.trigger_attack_alert(Vector2(-1900.0, -900.0), "هجوم!")
	ind.trigger_attack_alert(Vector2(-1820.0, -860.0), "هجوم!")
	if ind.get_offscreen_count() != 2:
		_fail("Expected 2 offscreen indicators after clustered attack alert, got %d" % ind.get_offscreen_count())
		return false

	# النقر / التوجيه نحو المؤشر البعيد ينقل الكاميرا ويجعله داخل الشاشة
	if not ind.focus_indicator_by_id("far_obj"):
		_fail("focus_indicator_by_id('far_obj') returned false")
		return false
	await process_frame

	var remaining_far: bool = false
	for item: Dictionary in ind.get_offscreen_indicators():
		if str(item.get("id", "")) == "far_obj":
			remaining_far = true
	if remaining_far:
		_fail("far_obj remained offscreen after focus_indicator_by_id()")
		return false

	host.queue_free()
	await process_frame
	return true


func _load_mission01_scene() -> PackedScene:
	return load("res://scenes/battlefield/mission_01_system_reboot.tscn") as PackedScene


func _test_mission01_onboarding_flow() -> bool:
	var packed: PackedScene = _load_mission01_scene()
	if packed == null:
		_fail("Failed to load mission_01_system_reboot.tscn")
		return false
	var m1: Node2D = packed.instantiate() as Node2D
	root.add_child(m1)
	await process_frame
	await process_frame

	var ind: Control = m1.get("offscreen_indicators") as Control
	var ob: Node2D = m1.get("onboarding") as Node2D
	if ind == null or ob == null:
		_fail("Mission 01 missing offscreen_indicators or onboarding")
		return false
	if not bool(ob.call("is_active")) or int(ob.call("get_current_step")) != 0:
		_fail("Mission 01 onboarding did not start active at step 0")
		return false

	var card: Control = m1.find_child("OnboardingCard", true, false) as Control
	if card == null or not card.visible:
		_fail("OnboardingCard missing or hidden at start")
		return false

	# عند تحريك الكاميرا بعيداً عن دورية ARES يظهر مؤشر حافة الشاشة فوراً
	var cam: Camera2D = m1.get("rts_camera") as Camera2D
	if cam != null:
		cam.call("focus_on", Vector2(-320.0, -140.0))
	ind.call("refresh_now")
	await process_frame
	if int(ind.call("get_offscreen_count")) < 1:
		_fail("Expected at least 1 offscreen indicator (ARES patrol) when camera focuses away")
		return false

	# الخطوة 0 -> 1: تحريك الفرقة
	var sel_mgr: Node2D = m1.get("selection_manager") as Node2D
	sel_mgr.emit_signal("move_order_issued", Vector2(400.0, 220.0), 3)
	await process_frame
	if str(ob.call("get_current_step_id")) != "build_power_plant":
		_fail("Expected step 'build_power_plant' after move_order_issued, got: " + str(ob.call("get_current_step_id")))
		return false

	# الخطوة 1 -> 2: بناء محطة الطاقة
	var bldg_mgr: Node2D = m1.get("building_manager") as Node2D
	var pp: Node2D = bldg_mgr.call("place_building", BLD_PP_RES, Vector2i(8, 4), true) as Node2D
	if pp == null:
		_fail("Failed to place Power Plant at (8,4) in Mission 01")
		return false
	await process_frame
	if str(ob.call("get_current_step_id")) != "build_factory_and_produce":
		_fail("Expected step 'build_factory_and_produce', got: " + str(ob.call("get_current_step_id")))
		return false

	# الخطوة 2 -> 3: بناء مصنع الوحدات وإنتاج وحدة
	var uf: Node2D = bldg_mgr.call("place_building", BLD_UF_RES, Vector2i(7, 9), true) as Node2D
	if uf == null:
		_fail("Failed to place Unit Factory at (7,9) in Mission 01")
		return false
	await process_frame
	var produced: Node2D = bldg_mgr.call("produce_unit", UNIT_RECON_RES, SPRITE_RECON) as Node2D
	if produced == null:
		_fail("Failed to produce DEUS Recon unit from Unit Factory")
		return false
	await process_frame
	if str(ob.call("get_current_step_id")) != "activate_protocol":
		_fail("Expected step 'activate_protocol', got: " + str(ob.call("get_current_step_id")))
		return false

	# الخطوة 3 -> 4: تفعيل البروتوكول التكتيكي [F]
	var proto: Node2D = m1.find_child("RTSFactionProtocol", true, false) as Node2D
	if proto == null or not bool(proto.call("activate_protocol")):
		_fail("Failed to activate DEUS FactionProtocol")
		return false
	await process_frame
	if str(ob.call("get_current_step_id")) != "neutralize_ares":
		_fail("Expected step 'neutralize_ares', got: " + str(ob.call("get_current_step_id")))
		return false

	# الخطوة 4 -> إتمام التوجيه: تحييد دورية ARES
	var ares_arr: Array = m1.get("_ares_units") as Array
	for e: Variant in ares_arr:
		if e is Node2D and is_instance_valid(e):
			(e as Node2D).call("apply_sync_disruption", 9999.0)
	await process_frame
	if bool(ob.call("is_active")):
		_fail("Expected onboarding to finish once all ARES patrol units enter standby")
		return false
	if card.visible:
		_fail("Expected OnboardingCard to hide after onboarding completion")
		return false

	m1.queue_free()
	await process_frame
	return true


func _test_mission01_skip() -> bool:
	var packed: PackedScene = _load_mission01_scene()
	var m1: Node2D = packed.instantiate() as Node2D
	root.add_child(m1)
	await process_frame

	var ob: Node2D = m1.get("onboarding") as Node2D
	var card: Control = m1.find_child("OnboardingCard", true, false) as Control
	ob.call("skip_onboarding")
	await process_frame

	if bool(ob.call("is_active")) or card.visible:
		_fail("skip_onboarding() did not deactivate onboarding and hide OnboardingCard")
		return false

	m1.queue_free()
	await process_frame
	return true


func _test_cross_stage_indicators() -> bool:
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
		if packed == null:
			_fail("Failed to load stage: " + sp)
			return false
		var inst: Node = packed.instantiate()
		root.add_child(inst)
		await process_frame
		var ind: Node = inst.find_child("RTSOffscreenIndicators", true, false)
		if ind == null:
			_fail("RTSOffscreenIndicators missing in stage: " + sp)
			return false
		inst.queue_free()
		await process_frame
	return true
