extends SceneTree

## اختبار المرحلة 1:
## 1) التحقق من الكاش الداخلي (Write-through Cache) في LocalSaveManager وعزل النسخ.
## 2) التحقق من وراثة المهام الست للحملة من RTSMissionBase دون أخطاء أو تسريبات.
## 3) التحقق من تفكيك بيانات المقدمة (DeusIntroData) وتطابقها مع DeusIntroScreen.PANELS.

const SAVE_MGR := preload("res://core/local_save_manager.gd")
const MISSION_BASE := preload("res://scripts/quests/rts_mission_base.gd")
const INTRO_DATA := preload("res://scenes/intro/deus_intro_data.gd")
const INTRO_SCREEN_SCRIPT := preload("res://scenes/intro/deus_intro_screen.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	push_error("FAIL: " + msg)
	print("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	# === 1) LocalSaveManager write-through cache ===
	var backup: Dictionary = SAVE_MGR.load_game_data()
	SAVE_MGR.invalidate_cache()
	SAVE_MGR.reset_disk_reads_count()

	for _i: int in range(5):
		var loaded: Dictionary = SAVE_MGR.load_game_data()
		if loaded.is_empty():
			_fail("load_game_data returned empty dictionary")
			return

	if SAVE_MGR.get_disk_reads_count() != 1:
		_fail("Expected exactly 1 disk read across 5 cached loads, got %d" % SAVE_MGR.get_disk_reads_count())
		return

	# عزل النسخ (تعديل النسخة المُعادة لا يلوّث الكاش)
	var mutated: Dictionary = SAVE_MGR.load_game_data()
	mutated["_test_mutation"] = true
	var clean_again: Dictionary = SAVE_MGR.load_game_data()
	if clean_again.has("_test_mutation"):
		_fail("Mutating returned dictionary must not pollute LocalSaveManager cache")
		return

	# Write-through عند الحفظ
	var updated: Dictionary = clean_again.duplicate(true)
	updated["_phase1_cache_probe"] = "ok"
	if not SAVE_MGR.save_game_data(updated):
		_fail("save_game_data failed during cache write-through test")
		return
	var after_save: Dictionary = SAVE_MGR.load_game_data()
	if str(after_save.get("_phase1_cache_probe", "")) != "ok":
		_fail("Cache was not updated on save_game_data")
		return
	if SAVE_MGR.get_disk_reads_count() != 1:
		_fail("Disk read count should stay 1 after save write-through, got %d" % SAVE_MGR.get_disk_reads_count())
		return

	# استعادة الحالة الأصلية
	SAVE_MGR.save_game_data(backup)

	# === 2) RTSMissionBase inheritance across all 6 campaign missions ===
	var mission_scenes: Array[String] = [
		"res://scenes/battlefield/mission_01_system_reboot.tscn",
		"res://scenes/battlefield/mission_02_lost_signal.tscn",
		"res://scenes/battlefield/mission_03_first_contact.tscn",
		"res://scenes/battlefield/mission_04_core_factory.tscn",
		"res://scenes/battlefield/mission_05_unknown_code.tscn",
		"res://scenes/battlefield/mission_gaia_equilibrium.tscn",
	]
	for path: String in mission_scenes:
		if not ResourceLoader.exists(path):
			_fail("Missing mission scene: " + path)
			return
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			_fail("Failed to load mission scene: " + path)
			return
		var inst: Node = packed.instantiate()
		if not is_instance_of(inst, MISSION_BASE):
			inst.free()
			_fail("Mission scene %s must extend RTSMissionBase" % path)
			return
		root.add_child(inst)
		await process_frame
		inst.queue_free()
		await process_frame

	# === 3) Intro modular data wiring ===
	if INTRO_SCREEN_SCRIPT.PANELS.size() != 7 or INTRO_SCREEN_SCRIPT.PANELS != INTRO_DATA.PANELS:
		_fail("DeusIntroScreen.PANELS must match DeusIntroData.PANELS (7 panels)")
		return

	print("PASS: LocalSaveManager cache, all 6 RTSMissionBase missions, and intro data modules verified.")
	quit(0)
