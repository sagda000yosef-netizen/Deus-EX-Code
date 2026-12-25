extends SceneTree

## اختبار نظام خانات الحفظ (3 خانات) + نوافذ التأكيد + الإعدادات الموسّعة + مؤشر الحفظ التلقائي.
## يستخدم مجلد اختبار معزول `user://test_save_slots` دون لمس حفظ اللاعب الحقيقي.

const SLOTS_MGR := preload("res://core/save_slots_manager.gd")
const SLOTS_PANEL_SCRIPT := preload("res://ui/hud/deus_save_slots_panel.gd")
const CONFIRM_SCRIPT := preload("res://ui/hud/deus_confirm_dialog.gd")
const OPTIONS_SCRIPT := preload("res://ui/hud/deus_options_panel.gd")
const AUTOSAVE_SCRIPT := preload("res://ui/hud/deus_autosave_indicator.gd")

const TEST_DIR: String = "user://test_save_slots"


func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	_cleanup()
	printerr("FAIL: " + msg)
	quit(1)


func _cleanup() -> void:
	for i: int in range(SLOTS_MGR.SLOT_COUNT):
		SLOTS_MGR.delete_slot(i)
	var abs_dir: String = ProjectSettings.globalize_path(TEST_DIR)
	if DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.remove_absolute(abs_dir)
	SLOTS_MGR.custom_slots_dir = ""


func _run_test() -> void:
	var cs: Node = root.get_node_or_null("CampaignState")
	if cs == null:
		_fail("CampaignState autoload missing")
		return

	SLOTS_MGR.custom_slots_dir = TEST_DIR
	for i: int in range(SLOTS_MGR.SLOT_COUNT):
		SLOTS_MGR.delete_slot(i)

	# 1) فحص الخانات الفارغة الثلاث
	var empty_all: Array[Dictionary] = SLOTS_MGR.get_all_slots()
	if empty_all.size() != 3:
		_fail("Expected 3 save slots, got %d" % empty_all.size())
		return
	for em: Dictionary in empty_all:
		if bool(em.get("exists", true)):
			_fail("Slot %d should start empty" % int(em.get("slot_index", -1)))
			return

	# 2) حفظ حالة حملة فعلية في الخانة 1 و Auto-Save في الخانة 0
	cs.call("reset_progress")
	cs.call("complete_stage", "mission_01_system_reboot")
	cs.call("complete_stage", "mission_02_lost_signal")
	var save1: Dictionary = SLOTS_MGR.save_to_slot(1, null, "Test Manual 1")
	if not bool(save1.get("ok", false)):
		_fail("save_to_slot(1) failed")
		return
	var meta1: Dictionary = SLOTS_MGR.get_slot_meta(1)
	if not bool(meta1.get("exists", false)) or int(meta1.get("completed_stages", 0)) != 2:
		_fail("Slot 1 metadata mismatch")
		return

	var save0: Dictionary = SLOTS_MGR.save_to_slot(0, null, "Test Auto")
	if not bool(save0.get("ok", false)) or not bool(SLOTS_MGR.get_slot_meta(0).get("is_autosave", false)):
		_fail("Slot 0 autosave failed")
		return

	# 3) إعادة ضبط ثم تحميل الخانة 1 والتأكد من استرجاع التقدم
	cs.call("reset_progress")
	if int(cs.call("get_completed_count")) != 0:
		_fail("reset_progress should yield 0 completed")
		return
	var load1: Dictionary = SLOTS_MGR.load_from_slot(1, self)
	if not bool(load1.get("ok", false)):
		_fail("load_from_slot(1) failed")
		return
	if int(cs.call("get_completed_count")) != 2:
		_fail("Expected 2 completed stages after loading slot 1, got %d" % int(cs.call("get_completed_count")))
		return

	# 4) حذف الخانة 1 والتحقق من إفراغها
	if not SLOTS_MGR.delete_slot(1):
		_fail("delete_slot(1) returned false")
		return
	if bool(SLOTS_MGR.get_slot_meta(1).get("exists", true)):
		_fail("Slot 1 should be empty after delete")
		return

	# 5) فحص واجهة DeusSaveSlotsPanel
	var panel: PanelContainer = SLOTS_PANEL_SCRIPT.new() as PanelContainer
	root.add_child(panel)
	await process_frame
	panel.call("open_panel")
	await process_frame
	for idx: int in range(3):
		if panel.find_child("SaveSlotCard_%d" % idx, true, false) == null:
			_fail("Missing SaveSlotCard_%d" % idx)
			panel.queue_free()
			return
	panel.queue_free()

	# 6) فحص DeusConfirmDialog (تأكيد / إلغاء)
	var dlg: PanelContainer = CONFIRM_SCRIPT.new() as PanelContainer
	root.add_child(dlg)
	await process_frame
	var fired: Array[bool] = [false]
	dlg.call("open_confirm", "delete", "Delete?", "Confirm", "Delete", func() -> void: fired[0] = true)
	if not dlg.visible:
		_fail("Confirm dialog did not become visible")
		dlg.queue_free()
		return
	var accept_btn: Button = dlg.find_child("ConfirmAcceptButton", true, false) as Button
	accept_btn.pressed.emit()
	if not fired[0] or dlg.visible:
		_fail("Confirm dialog accept callback failed")
		dlg.queue_free()
		return
	dlg.call("open_notice", "success", "Saved", "Done")
	if not dlg.visible:
		_fail("Notice dialog did not open")
		dlg.queue_free()
		return
	dlg.call("close_dialog")
	dlg.queue_free()

	# 7) فحص DeusOptionsPanel الموسّع (جودة الرسومات 0..2 + سرعة الكاميرا والزوم)
	var opt: PanelContainer = OPTIONS_SCRIPT.new() as PanelContainer
	root.add_child(opt)
	await process_frame
	opt.call("open_panel")
	await process_frame
	var g2: Button = opt.find_child("GraphicsBtn_2", true, false) as Button
	if g2 == null:
		_fail("Missing GraphicsBtn_2 in DeusOptionsPanel")
		opt.queue_free()
		return
	g2.pressed.emit()
	if OPTIONS_SCRIPT.get_graphics_quality() != 2:
		_fail("Graphics quality should be 2 after clicking High")
		opt.queue_free()
		return
	opt.call("_apply_and_save", "camera_pan_mult", 1.5)
	opt.call("_apply_and_save", "camera_zoom_mult", 1.3)
	if not is_equal_approx(OPTIONS_SCRIPT.get_camera_pan_mult(), 1.5):
		_fail("camera_pan_mult mismatch")
		opt.queue_free()
		return
	if not is_equal_approx(OPTIONS_SCRIPT.get_camera_zoom_mult(), 1.3):
		_fail("camera_zoom_mult mismatch")
		opt.queue_free()
		return
	# استعادة القيم الافتراضية
	opt.call("_apply_and_save", "camera_pan_mult", 1.0)
	opt.call("_apply_and_save", "camera_zoom_mult", 1.0)
	var g1: Button = opt.find_child("GraphicsBtn_1", true, false) as Button
	g1.pressed.emit()
	opt.queue_free()

	# 8) فحص مؤشر الحفظ التلقائي (3 حالات)
	var ind: CanvasLayer = AUTOSAVE_SCRIPT.create(root)
	await process_frame
	for st_name: String in ["saving", "saved", "error"]:
		ind.call("show_state", st_name)
		if str(ind.call("get_current_state")) != st_name:
			_fail("AutoSaveIndicator failed to switch to " + st_name)
			ind.queue_free()
			return
	ind.queue_free()

	cs.call("reset_progress")
	_cleanup()
	await process_frame
	print("PASS: save_slots_and_settings_test (3 slots, confirm dialog, extended settings, autosave indicator OK)")
	quit(0)
