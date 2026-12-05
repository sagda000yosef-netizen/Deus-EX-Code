extends SceneTree

## اختبار يحقن المهام الثلاث الجديدة (FIRST CONTACT / CORE FACTORY / UNKNOWN CODE)
## ويتحقق من إمكانية إكمالها بالكامل وتسجيلها في CampaignState من دون أخطاء تحميل أو استدعاء.

func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	push_error("FAIL: " + msg)
	print("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	var cs: Node = root.get_node_or_null("CampaignState")
	if cs == null:
		_fail("CampaignState missing")
		return
	cs.call("reset_progress")
	cs.call("complete_stage", "mission_01_system_reboot")
	cs.call("complete_stage", "mission_02_lost_signal")

	if not await _test_first_contact():
		return
	if not await _test_core_factory():
		return
	if not await _test_unknown_code():
		return

	# التحقق أن الفصول فُتحت بالترتيب
	if str(cs.call("get_stage_status", "mission_05_unknown_code")) != "completed":
		_fail("mission_05_unknown_code should be completed")
		return
	if str(cs.call("get_stage_status", "stage_03_economy_diplomacy")) != "unlocked":
		_fail("stage_03_economy_diplomacy should be unlocked after Chapter 1")
		return

	cs.call("reset_progress")
	print("PASS: New missions FIRST CONTACT, CORE FACTORY and UNKNOWN CODE run and complete end-to-end.")
	quit(0)


func _test_first_contact() -> bool:
	var packed: PackedScene = load("res://scenes/battlefield/mission_03_first_contact.tscn") as PackedScene
	if packed == null:
		_fail("mission_03 scene missing")
		return false
	var m: Node2D = packed.instantiate() as Node2D
	root.add_child(m)
	await process_frame
	await process_frame

	# إكمال الأهداف عبر الواجهات المتاحة (محطات الاتصال + التشويش + دورية ORACLE)
	for obj_name: String in ["relay_alpha", "relay_beta"]:
		var relay: Node2D = m.get(obj_name) as Node2D
		if relay == null:
			_fail("mission_03 missing " + obj_name)
			m.queue_free()
			return false
		relay.call("force_activate_for_test")

	var jam: Node2D = m.get("signal_jammer") as Node2D
	if jam == null:
		_fail("mission_03 missing @signal_jammer")
		m.queue_free()
		return false
	jam.call("apply_sync_disruption", 9999.0)

	var oracle_units: Array = m.get("_oracle_units") as Array
	for e in oracle_units:
		if e is Node2D and is_instance_valid(e):
			(e as Node2D).call("apply_sync_disruption", 9999.0)

	for _i: int in range(4):
		await process_frame
	await physics_frame
	m.call("_check_mission_victory")
	await process_frame

	if not bool(m.get("is_mission_complete")):
		_fail("mission_03 did not reach is_mission_complete")
		m.queue_free()
		return false
	var cs: Node = root.get_node_or_null("CampaignState")
	if not bool(cs.call("is_stage_completed", "mission_03_first_contact")):
		_fail("mission_03 not recorded as completed in CampaignState")
		m.queue_free()
		return false
	m.queue_free()
	await process_frame
	return true


func _test_core_factory() -> bool:
	var packed: PackedScene = load("res://scenes/battlefield/mission_04_core_factory.tscn") as PackedScene
	if packed == null:
		_fail("mission_04 scene missing")
		return false
	var m: Node2D = packed.instantiate() as Node2D
	root.add_child(m)
	await process_frame
	await process_frame

	# الهدف 1: بناء الإسناد يتحقق مباشرة عبر نداء _on_building_placed
	m.call("_on_building_placed", null, "deus_power_plant", Vector2i.ZERO)
	m.call("_on_building_placed", null, "deus_unit_factory", Vector2i.ZERO)

	var factory: Node2D = m.get("core_factory") as Node2D
	if factory == null:
		_fail("mission_04 missing core_factory")
		m.queue_free()
		return false
	factory.call("force_activate_for_test")

	var jam: Node2D = m.get("signal_jammer") as Node2D
	if jam != null and is_instance_valid(jam):
		jam.call("apply_sync_disruption", 9999.0)
	var oracle_units: Array = m.get("_oracle_units") as Array
	for e in oracle_units:
		if e is Node2D and is_instance_valid(e):
			(e as Node2D).call("apply_sync_disruption", 9999.0)

	var frags: Array = m.get("fragments") as Array
	for f in frags:
		if f is Node2D and is_instance_valid(f):
			(f as Node2D).call("force_collect_for_test")

	for _i: int in range(6):
		await process_frame
	await physics_frame
	m.call("_check_mission_victory")
	await process_frame

	if not bool(m.get("is_mission_complete")):
		_fail("mission_04 did not reach is_mission_complete")
		m.queue_free()
		return false
	var cs: Node = root.get_node_or_null("CampaignState")
	if not bool(cs.call("is_stage_completed", "mission_04_core_factory")):
		_fail("mission_04 not recorded as completed in CampaignState")
		m.queue_free()
		return false
	m.queue_free()
	await process_frame
	return true


func _test_unknown_code() -> bool:
	var packed: PackedScene = load("res://scenes/battlefield/mission_05_unknown_code.tscn") as PackedScene
	if packed == null:
		_fail("mission_05 scene missing")
		return false
	var m: Node2D = packed.instantiate() as Node2D
	root.add_child(m)
	await process_frame
	await process_frame

	# الهدف 2: خط الإمداد
	m.call("_on_building_placed", null, "deus_power_plant", Vector2i.ZERO)
	m.call("_on_building_placed", null, "deus_unit_factory", Vector2i.ZERO)

	# الهدف 3: الأجزاء
	var frags: Array = m.get("fragments") as Array
	for f in frags:
		if f is Node2D and is_instance_valid(f):
			(f as Node2D).call("force_collect_for_test")

	# الهدف 4: التشويش
	var jam: Node2D = m.get("signal_jammer") as Node2D
	if jam != null and is_instance_valid(jam):
		jam.call("apply_sync_disruption", 9999.0)

	# صد موجة ORACLE: التحييد المباشر لكل الأعداء
	var oracle_units: Array = m.get("_oracle_units") as Array
	for e in oracle_units:
		if e is Node2D and is_instance_valid(e):
			(e as Node2D).call("apply_sync_disruption", 9999.0)

	for _i: int in range(6):
		await process_frame
	await physics_frame

	# تخطي مؤقّت الموجة: نفّذ الصد يدويًا
	m.set("wave_spawned", true)
	m.set("wave_warning_timer", 0.0)
	m.set("wave_defeated", true)
	m.set("obj6_oracle_wave_repelled", true)
	m.call("_check_mission_victory")
	await process_frame

	if not bool(m.get("is_mission_complete")):
		_fail("mission_05 did not reach is_mission_complete")
		m.queue_free()
		return false
	var cs: Node = root.get_node_or_null("CampaignState")
	if not bool(cs.call("is_stage_completed", "mission_05_unknown_code")):
		_fail("mission_05 not recorded as completed in CampaignState")
		m.queue_free()
		return false
	m.queue_free()
	await process_frame
	return true
