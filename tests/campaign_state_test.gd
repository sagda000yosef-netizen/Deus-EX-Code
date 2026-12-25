extends SceneTree

## اختبار تقدم الحملة: فتح المراحل، إكمالها، الفصائل، والحفظ/التحميل.
## لا يعتمد على ملف حفظ اللاعب الحقيقي: يوقف الحفظ عبر `_loaded = true` مسبقًا
## ثم يُعيد الضبط.


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var cs: Node = root.get_node_or_null("CampaignState")
	if cs == null:
		_fail("CampaignState autoload is not registered in project.godot")
		return

	cs.call("reset_progress")

	if int(cs.call("get_stage_count")) != 8:
		_fail("Campaign flow must expose 8 logical RTS stages (Ch1: 3 + Ch2: 3 + Ch3: 2)")
		return

	var disabled_ids: Array[String] = [
		"level_01_calibration",
		"level_02_neural_grid",
		"stage_04_deus_ex_arena",
		"mission_03_first_contact",
		"mission_04_core_factory",
		"mission_08_oracles_vision",
		"mission_10_broken_alliance",
		"mission_11_lost_origin",
		"mission_12_prime_code",
	]
	for s: Dictionary in RTSCampaignFlow.STAGES:
		var sid: String = str(s.get("id", ""))
		if sid in disabled_ids:
			_fail("Legacy or archived stage must be disabled from active STAGES: %s" % sid)
			return
		var scene_path: String = str(s.get("scene_path", ""))
		if not ResourceLoader.exists(scene_path):
			_fail("Missing stage scene in campaign flow: %s" % scene_path)
			return

	# الحالة الابتدائية
	if str(cs.call("get_stage_status", "mission_01_system_reboot")) != "unlocked":
		_fail("Mission 01 (SYSTEM REBOOT) must start unlocked")
		return
	if str(cs.call("get_stage_status", "mission_02_lost_signal")) != "locked":
		_fail("Mission 02 (LOST SIGNAL) must start locked")
		return
	if str(cs.call("get_stage_status", "mission_05_unknown_code")) != "locked":
		_fail("Mission 03 (UNKNOWN CODE) must start locked")
		return
	if str(cs.call("get_stage_status", "stage_03_economy_diplomacy")) != "locked":
		_fail("Stage 04 (economy & diplomacy) must start locked")
		return
	if str(cs.call("get_stage_status", "mission_gaia_equilibrium")) != "locked":
		_fail("Stage 05 (GAIA equilibrium) must start locked")
		return
	if str(cs.call("get_stage_status", "mission_09_golden_city")) != "locked":
		_fail("Stage 06 (THE GOLDEN CITY) must start locked")
		return
	if str(cs.call("get_stage_status", "mission_13_gods_at_war")) != "locked":
		_fail("Stage 07 (GODS AT WAR) must start locked")
		return
	if str(cs.call("get_stage_status", "mission_14_last_decision")) != "locked":
		_fail("Stage 08 (THE LAST DECISION) must start locked")
		return
	if not bool(cs.call("is_faction_unlocked", "deus")):
		_fail("DEUS must always be unlocked")
		return
	if bool(cs.call("is_faction_unlocked", "ares")):
		_fail("ARES must start locked")
		return

	# إكمال المرحلة 1 (SYSTEM REBOOT) يفتح المرحلة 2 (LOST SIGNAL) ويسجّل العدّ
	var first_done: bool = bool(cs.call("complete_stage", "mission_01_system_reboot"))
	if not first_done:
		_fail("complete_stage must return true the first time")
		return
	if str(cs.call("get_stage_status", "mission_01_system_reboot")) != "completed":
		_fail("Mission 01 must be completed")
		return
	if str(cs.call("get_stage_status", "mission_02_lost_signal")) != "unlocked":
		_fail("Completing Mission 01 must unlock Mission 02")
		return
	if int(cs.call("get_completed_count")) != 1:
		_fail("Completed count must be 1")
		return
	if str(cs.call("get_stage_status", "stage_03_economy_diplomacy")) != "locked":
		_fail("Stage 04 (economy) must stay locked until Chapter 1 is done")
		return

	# إكمال مكرر لا يُغيّر العدّ (idempotent)
	if bool(cs.call("complete_stage", "mission_01_system_reboot")):
		_fail("complete_stage must be idempotent")
		return
	if int(cs.call("get_completed_count")) != 1:
		_fail("Completed count must stay 1 after a duplicate completion")
		return

	# إكمال mission_02 يفتح mission_05_unknown_code ويفتح ORACLE
	cs.call("complete_stage", "mission_02_lost_signal")
	if str(cs.call("get_stage_status", "mission_05_unknown_code")) != "unlocked":
		_fail("Completing Mission 02 must unlock Mission 03 (UNKNOWN CODE)")
		return
	if not bool(cs.call("is_faction_unlocked", "oracle")):
		_fail("Completing mission 02 must unlock ORACLE")
		return
	if str(cs.call("get_stage_status", "stage_03_economy_diplomacy")) != "locked":
		_fail("Stage 04 (economy) must stay locked until Chapter 1 is done")
		return

	# المرحلة 3 (UNKNOWN CODE) تفتح المرحلة 4 (الاقتصاد) وتفتح ARES و GAIA و PROMETHEUS
	cs.call("complete_stage", "mission_05_unknown_code")
	if not bool(cs.call("is_faction_unlocked", "ares")):
		_fail("Completing mission_05_unknown_code must unlock ARES")
		return
	if not bool(cs.call("is_faction_unlocked", "gaia")) or not bool(cs.call("is_faction_unlocked", "prometheus")):
		_fail("Completing mission 05 must unlock GAIA and PROMETHEUS")
		return
	if str(cs.call("get_stage_status", "stage_03_economy_diplomacy")) != "unlocked":
		_fail("Completing mission 05 must unlock stage_03_economy_diplomacy (economy)")
		return

	# المرحلة 4 (الاقتصاد) تفتح المرحلة 5 (GAIA)
	cs.call("complete_stage", "stage_03_economy_diplomacy")
	if str(cs.call("get_stage_status", "mission_gaia_equilibrium")) != "unlocked":
		_fail("Completing stage_03_economy_diplomacy must unlock mission_gaia_equilibrium")
		return

	# المرحلة 5 (التوازن الحيوي — GAIA) تكتمل وتفتح المرحلة 6 (المدينة الذهبية)
	cs.call("complete_stage", "mission_gaia_equilibrium")
	if not bool(cs.call("is_faction_unlocked", "gaia")) or not bool(cs.call("is_faction_unlocked", "prometheus")):
		_fail("Completing mission_gaia_equilibrium must keep GAIA and PROMETHEUS unlocked")
		return
	if str(cs.call("get_stage_status", "mission_09_golden_city")) != "unlocked":
		_fail("Completing mission_gaia_equilibrium must unlock mission_09_golden_city")
		return

	# إكمال المراحل 6..8 حتى النهاية
	cs.call("complete_stage", "mission_09_golden_city")
	if str(cs.call("get_stage_status", "mission_13_gods_at_war")) != "unlocked":
		_fail("Completing mission_09_golden_city must unlock mission_13_gods_at_war")
		return
	cs.call("complete_stage", "mission_13_gods_at_war")
	if str(cs.call("get_stage_status", "mission_14_last_decision")) != "unlocked":
		_fail("Completing mission_13_gods_at_war must unlock mission_14_last_decision")
		return
	cs.call("complete_stage", "mission_14_last_decision")

	# بعد اكتمال الكل: لا مرحلة مفتوحة غير مكتملة
	var next_stage: Dictionary = cs.call("get_first_unlocked_incomplete_stage") as Dictionary
	if not next_stage.is_empty():
		_fail("All stages completed — no next stage should be returned")
		return
	if int(cs.call("get_completed_count")) != 8:
		_fail("All 8 stages must be recorded as completed")
		return
	if int(cs.get("commander_points")) < 8:
		_fail("Completing 8 stages must grant at least 8 commander points")
		return

	# الحفظ/التحميل: نتحقق أن البيانات أصبحت على القرص
	var save_path: String = "user://deus_ex_code_save.json"
	if not FileAccess.file_exists(save_path):
		_fail("Campaign progress must be persisted to %s" % save_path)
		return
	var raw: String = FileAccess.get_file_as_string(save_path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		_fail("Save file must contain valid JSON")
		return
	var saved_root: Dictionary = parsed as Dictionary
	if not saved_root.has("campaign_state"):
		_fail("Save file must contain a campaign_state section")
		return
	var campaign: Dictionary = saved_root["campaign_state"] as Dictionary
	var stages_saved: Dictionary = campaign.get("completed_stages", {}) as Dictionary
	if not bool(stages_saved.get("mission_01_system_reboot", false)):
		_fail("Saved campaign_state must include mission_01_system_reboot")
		return

	# تنظيف: نعيد ضبط التقدم حتى لا يتأثر تشغيل اللعبة لاحقًا
	cs.call("reset_progress")
	if int(cs.call("get_completed_count")) != 0:
		_fail("reset_progress must clear completed stages")
		return

	print("PASS: campaign state tracks unlocks, factions, idempotency, and persistence.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("FAIL: " + message)
	quit(1)
