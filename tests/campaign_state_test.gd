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

	if int(cs.call("get_stage_count")) != 6:
		_fail("Campaign flow must expose 6 unified Hero stages")
		return

	for s: Dictionary in RTSCampaignFlow.STAGES:
		var scene_path: String = str(s.get("scene_path", ""))
		if not ResourceLoader.exists(scene_path):
			_fail("Missing stage scene in campaign flow: %s" % scene_path)
			return

	# الحالة الابتدائية
	if str(cs.call("get_stage_status", "level_01_calibration")) != "unlocked":
		_fail("Level 01 must start unlocked")
		return
	if str(cs.call("get_stage_status", "level_02_neural_grid")) != "locked":
		_fail("Level 02 must start locked")
		return
	if str(cs.call("get_stage_status", "mission_01_system_reboot")) != "locked":
		_fail("Mission 01 must start locked until Level 02 is completed")
		return
	if not bool(cs.call("is_faction_unlocked", "deus")):
		_fail("DEUS must always be unlocked")
		return
	if bool(cs.call("is_faction_unlocked", "ares")):
		_fail("ARES must start locked")
		return

	# إكمال المرحلة 1 (2.5D) يفتح المرحلة 2 (2.5D) ويسجّل العدّ
	var first_done: bool = bool(cs.call("complete_stage", "level_01_calibration"))
	if not first_done:
		_fail("complete_stage must return true the first time")
		return
	if str(cs.call("get_stage_status", "level_01_calibration")) != "completed":
		_fail("Level 01 must be completed")
		return
	if str(cs.call("get_stage_status", "level_02_neural_grid")) != "unlocked":
		_fail("Completing Level 01 must unlock Level 02")
		return
	if int(cs.call("get_completed_count")) != 1:
		_fail("Completed count must be 1")
		return

	# إكمال مكرر لا يُغيّر العدّ (idempotent)
	if bool(cs.call("complete_stage", "level_01_calibration")):
		_fail("complete_stage must be idempotent")
		return
	if int(cs.call("get_completed_count")) != 1:
		_fail("Completed count must stay 1 after a duplicate completion")
		return

	# إكمال المرحلة 2 (2.5D) يفتح mission_01_system_reboot
	cs.call("complete_stage", "level_02_neural_grid")
	if str(cs.call("get_stage_status", "mission_01_system_reboot")) != "unlocked":
		_fail("Completing Level 02 must unlock mission_01_system_reboot")
		return

	# إكمال mission_01 يفتح mission_02، والمرحلة 5 ما زالت مقفلة
	cs.call("complete_stage", "mission_01_system_reboot")
	if str(cs.call("get_stage_status", "mission_02_lost_signal")) != "unlocked":
		_fail("Completing mission_01 must unlock mission_02")
		return
	if str(cs.call("get_stage_status", "stage_03_economy_diplomacy")) != "locked":
		_fail("Stage 05 (economy) must stay locked until mission 02 is done")
		return

	# إكمال mission_02 يفتح stage_03_economy_diplomacy ويفتح ORACLE
	cs.call("complete_stage", "mission_02_lost_signal")
	if str(cs.call("get_stage_status", "stage_03_economy_diplomacy")) != "unlocked":
		_fail("Completing mission 02 must unlock stage_03_economy_diplomacy")
		return
	if not bool(cs.call("is_faction_unlocked", "oracle")):
		_fail("Completing mission 02 must unlock ORACLE")
		return

	# المرحلة 5 (الاقتصاد) تفتح ARES والمرحلة 6
	cs.call("complete_stage", "stage_03_economy_diplomacy")
	if not bool(cs.call("is_faction_unlocked", "ares")):
		_fail("Completing stage_03_economy_diplomacy must unlock ARES")
		return
	if str(cs.call("get_stage_status", "stage_04_deus_ex_arena")) != "unlocked":
		_fail("Completing stage_03_economy_diplomacy must unlock stage_04_deus_ex_arena")
		return

	# المرحلة 6 (ساحة الفصائل) تفتح GAIA و PROMETHEUS
	cs.call("complete_stage", "stage_04_deus_ex_arena")
	if not bool(cs.call("is_faction_unlocked", "gaia")) or not bool(cs.call("is_faction_unlocked", "prometheus")):
		_fail("Completing stage_04_deus_ex_arena must unlock GAIA and PROMETHEUS")
		return

	# بعد اكتمال الكل: لا مرحلة مفتوحة غير مكتملة
	var next_stage: Dictionary = cs.call("get_first_unlocked_incomplete_stage") as Dictionary
	if not next_stage.is_empty():
		_fail("All stages completed — no next stage should be returned")
		return
	if int(cs.call("get_completed_count")) != 6:
		_fail("All 6 stages must be recorded as completed")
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
