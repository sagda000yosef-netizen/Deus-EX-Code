extends SceneTree

## اختبار نظام الإنجازات وشجرة التقدم والخريطة البصرية.

func _initialize() -> void:
	var failures: int = 0
	print("=== Achievements & Progression Test ===")

	# 1) نظام الإنجازات — في وضع --script قد لا تُحمّل الـ Autoloads، فننشئ نسخة مباشرة
	var ach: Node = null
	if root.has_node("Achievements"):
		ach = root.get_node("Achievements")
		print("[PASS] Achievements autoload present")
	else:
		var ach_script: GDScript = load("res://core/achievements_manager.gd")
		ach = ach_script.new()
		root.add_child(ach)
		print("[PASS] Achievements instantiated directly (no autoload in --script mode)")

	# 2) تعريفات الإنجازات
	var total: int = int(ach.call("get_total_count"))
	if total < 10:
		print("FAIL: expected >=10 achievements, got %d" % total)
		failures += 1
	else:
		print("[PASS] %d achievements defined" % total)

	# 3) فتح إنجاز وحفظه
	var before: int = int(ach.call("get_unlocked_count"))
	var newly: bool = bool(ach.call("unlock", "first_steps"))
	if newly and int(ach.call("get_unlocked_count")) == before + 1:
		print("[PASS] unlock() opens new achievement")
	else:
		print("FAIL: unlock did not register")
		failures += 1
	# نداء ثانٍ = لا فتح مكرر
	if bool(ach.call("unlock", "first_steps")):
		print("FAIL: duplicate unlock returned true")
		failures += 1
	else:
		print("[PASS] unlock is idempotent")

	# 4) نقاط المكافأة
	var pts: int = int(ach.call("get_total_reward_points"))
	if pts <= 0:
		print("FAIL: reward points not counted")
		failures += 1
	else:
		print("[PASS] reward points = %d" % pts)

	# 5) عدّادات الجلسة
	ach.call("begin_session")
	ach.call("track_weapon_used", "baton")
	ach.call("track_weapon_used", "rifle")
	ach.call("track_weapon_used", "laser")
	if not bool(ach.call("is_unlocked", "triple_threat")):
		print("FAIL: triple_threat not unlocked after 3 weapons")
		failures += 1
	else:
		print("[PASS] triple_threat unlocked by session tracking")
	ach.call("end_session")

	# 6) واجهة شجرة التقدم: is_perk_unlocked على مزايا محفوظة
	var prog_script: GDScript = load("res://ui/hud/deus_progression_panel.gd")
	var un_before: bool = bool(prog_script.call("is_perk_unlocked", "hero_hp_20"))
	if un_before:
		print("[INFO] hero_hp_20 already owned (from previous run)")
	else:
		print("[PASS] perk locked by default")

	# 7) خريطة القطاعات البصرية تُبنى
	# ملاحظة: في وضع --script قد لا تُحمّل المقدمة، فنجبر شارة الجلسة ثم نُنشئ المشهد
	var flow_script: GDScript = load("res://scripts/core/rts_campaign_flow.gd")
	flow_script.call("mark_intro_shown_this_session")
	var map_scene: PackedScene = load("res://scenes/campaign/sector_map_screen.tscn")
	if map_scene == null:
		print("FAIL: sector map scene missing")
		failures += 1
	else:
		var inst: Node = map_scene.instantiate()
		root.add_child(inst)
		# في وضع --script قد لا تُستدعى _ready مع بناء كامل؛ استدعِ البناء يدويًا إن لزم
		if inst.find_child("SectorMapNodes", true, false) == null and inst.has_method("_build_ui"):
			inst.call("_build_ui")
		var nodes: Node = inst.find_child("SectorMapNodes", true, false)
		if nodes == null:
			print("FAIL: SectorMapNodes not built in sector map")
			failures += 1
		else:
			print("[PASS] visual sector map instantiated")
		inst.queue_free()

	# 8) لوحة الإنجازات تُبنى
	var ach_panel_script: GDScript = load("res://ui/hud/deus_achievements_panel.gd")
	var panel: Node = ach_panel_script.new()
	root.add_child(panel)
	panel.call("open_panel")
	if not bool(panel.get("visible")):
		print("FAIL: achievements panel did not open")
		failures += 1
	else:
		print("[PASS] achievements panel opens")
	panel.queue_free()

	# 9) لوحة التقدم تُبنى
	var prog_panel: Node = prog_script.new()
	root.add_child(prog_panel)
	prog_panel.call("open_panel")
	if not bool(prog_panel.get("visible")):
		print("FAIL: progression panel did not open")
		failures += 1
	else:
		print("[PASS] progression panel opens")
	prog_panel.queue_free()

	# 10) إعادة ضبط نظيفة
	ach.call("reset_all")
	print("=== Test Complete: failures = %d ===" % failures)
	quit(1 if failures > 0 else 0)
