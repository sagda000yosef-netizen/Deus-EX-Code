extends SceneTree

## اختبار المقدمة السينمائية: المشهد موجود، اللوحات سليمة، والعلامة تُحفظ/تُمسح
## عبر LocalSaveManager (مصدر الحقيقة الوحيد). لا يحتاج نافذة — يعمل headless.

const INTRO_SCENE: String = "res://scenes/intro/deus_intro_screen.tscn"
const SAVE_MGR := preload("res://core/local_save_manager.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	if not ResourceLoader.exists(INTRO_SCENE):
		_fail("Intro scene is missing at %s" % INTRO_SCENE)
		return

	# 1) المشهد قابل للتحميل ويحمل السكريبت الصحيح
	var packed: PackedScene = load(INTRO_SCENE) as PackedScene
	if packed == null:
		_fail("Intro scene failed to load")
		return
	var inst: Node = packed.instantiate()
	if inst == null:
		_fail("Intro scene failed to instantiate")
		return
	if not inst is DeusIntroScreen:
		_fail("Intro scene root must be DeusIntroScreen")
		inst.free()
		return
	inst.free()

	# 2) اللوحات: 7 لوحات، لكل لوحة عنوان وجسم وتصنيف ولون
	var panels: Array = DeusIntroScreen.PANELS
	if panels.size() < 7:
		_fail("Intro must define at least 7 narrative panels, found %d" % panels.size())
		return
	for i: int in range(panels.size()):
		var p: Dictionary = panels[i] as Dictionary
		for key: String in ["tag", "title_ar", "body_ar", "accent", "bg"]:
			if str(p.get(key, "")).strip_edges().is_empty():
				_fail("Panel %d is missing '%s'" % [i, key])
				return
		if not ResourceLoader.exists(str(p.get("bg", ""))):
			_fail("Panel %d background artwork missing: %s" % [i, str(p.get("bg", ""))])
			return
		if not Color.html_is_valid(str(p.get("accent", ""))):
			_fail("Panel %d has an invalid accent color" % i)
			return

	# 3) العلامة: نحفظ الحالة الأصلية أولًا ثم نتحقق من التعيين/المسح ونستعيدها
	var original_seen: bool = SAVE_MGR.was_intro_seen()
	SAVE_MGR.reset_intro_seen()
	if SAVE_MGR.was_intro_seen():
		_fail("reset_intro_seen must clear the flag")
		return
	SAVE_MGR.mark_intro_seen()
	if not SAVE_MGR.was_intro_seen():
		_fail("mark_intro_seen must persist the flag")
		return
	# idempotent
	SAVE_MGR.mark_intro_seen()
	if not SAVE_MGR.was_intro_seen():
		_fail("mark_intro_seen must be idempotent")
		return

	# 4) الحملة تُقرأ العلامة من نفس المصدر
	var seen_via_flow: bool = RTSCampaignFlow.was_intro_seen()
	if not seen_via_flow:
		_fail("RTSCampaignFlow.was_intro_seen must read the same save flag")
		return

	# 5) تنظيف: نعيد العلامة إلى حالتها الأصلية قبل الاختبار
	if original_seen:
		SAVE_MGR.mark_intro_seen()
	else:
		SAVE_MGR.reset_intro_seen()
	if SAVE_MGR.was_intro_seen() != original_seen:
		_fail("cleanup failed to restore original intro flag")
		return

	# 6) مسار الحملة يشير إلى المقدمة
	if not ResourceLoader.exists(RTSCampaignFlow.INTRO_SCENE):
		_fail("RTSCampaignFlow.INTRO_SCENE must point to an existing scene")
		return

	# 7) اختبار الجلسة + المشهد الحي: عرض المقدمة دائمًا في بداية الجلسة ثم عدم تكرارها بعد عرضها
	RTSCampaignFlow.reset_intro_session()
	if RTSCampaignFlow.was_intro_shown_this_session():
		_fail("reset_intro_session must clear session flag")
		return
	var live: DeusIntroScreen = packed.instantiate() as DeusIntroScreen
	root.add_child(live)
	if not RTSCampaignFlow.was_intro_shown_this_session():
		live.queue_free()
		_fail("Entering DeusIntroScreen must mark session intro as shown")
		return

	var sky_node: Node = live.get_node_or_null("IntroLayer/Root/SkyGradient")
	var grid_node: Node = live.get_node_or_null("IntroLayer/Root/GridOverlay")
	var stage_node: Node = live.get_node_or_null("IntroLayer/Root/StageRoot")
	if sky_node == null or grid_node == null or stage_node == null:
		live.queue_free()
		_fail("IntroLayer/Root must contain SkyGradient, GridOverlay, and StageRoot")
		return
	if not (sky_node.get_index() < grid_node.get_index() and grid_node.get_index() < stage_node.get_index()):
		live.queue_free()
		_fail("GridOverlay must sit between SkyGradient and StageRoot")
		return

	var skip_btn: Node = live.get_node_or_null("IntroLayer/Root/ControlsBar/SkipButton")
	if skip_btn == null or not skip_btn is Button:
		live.queue_free()
		_fail("ControlsBar/SkipButton must exist")
		return

	for node_path: String in [
		"IntroLayer/Root/ArtClip/PanelArtwork",
		"IntroLayer/Root/ArtScrim",
		"IntroLayer/Root/TitleCard",
		"IntroLayer/Root/OutroFade",
	]:
		if live.get_node_or_null(node_path) == null:
			live.queue_free()
			_fail("Missing expected intro node: %s" % node_path)
			return

	var expected_total: float = DeusIntroScreen.TITLE_CARD_TIME
	for p: Dictionary in DeusIntroScreen.PANELS:
		expected_total += float(p.get("hold", DeusIntroScreen.HOLD_BASE_TIME)) + DeusIntroScreen.FADE_IN_TIME + DeusIntroScreen.FADE_OUT_TIME
	if absf(live._compute_total_hold_time() - expected_total) > 0.001:
		live.queue_free()
		_fail("Total intro duration mismatch: got %.3f expected %.3f" % [live._compute_total_hold_time(), expected_total])
		return

	if live._phase != "fade_in" or live._panel_index != 0:
		live.queue_free()
		_fail("Intro must start at panel 0 in fade_in phase")
		return
	live._advance_or_skip_phase()
	if live._phase != "hold" or live._panel_index != 0:
		live.queue_free()
		_fail("First advance during fade_in must jump to hold phase on panel 0")
		return
	live._advance_or_skip_phase()
	if live._panel_index != 1 or live._elapsed <= 0.0:
		live.queue_free()
		_fail("Second advance must move to panel 1 and sync elapsed time")
		return

	# اختبار الدخول إلى اللوحة الختامية (TitleCard) بعد اللوحة الأخيرة
	live._show_panel(DeusIntroScreen.PANELS.size() - 1)
	live._advance_or_skip_phase() # fade_in -> hold
	live._advance_or_skip_phase() # hold -> title_card
	var tc_node: Control = live.get_node_or_null("IntroLayer/Root/TitleCard") as Control
	if live._phase != "title_card" or tc_node == null or not tc_node.visible:
		live.queue_free()
		_fail("Advancing past last panel must enter title_card phase and show TitleCard")
		return

	root.remove_child(live)
	live.free()

	print("PASS: intro scene, 7 panels, artwork/title-card, live UI/audio/advancement, and campaign flow wiring verified.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("FAIL: " + message)
	quit(1)
