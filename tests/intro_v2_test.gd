extends SceneTree

## اختبار مزايا المقدمة السينمائية v2.0:
## - موجة الصدمة والانقطاع اللحظي للإشارة
## - استعراض الأصول الحية (VisualShowcase)
## - نقاط الفصول التفاعلية (ChapterDot_0..6)
## - زر بدء التزامن التفاعلي في اللوحة الختامية (SyncStartButton)

const INTRO_SCENE: String = "res://scenes/intro/deus_intro_screen.tscn"
const SAVE_MGR := preload("res://core/local_save_manager.gd")
const LANG := preload("res://scripts/core/rts_language.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const MENU_SCRIPT := preload("res://scenes/main_menu/deus_main_menu.gd")

var _finished_emitted: bool = false
var _finished_skipped: bool = true


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	LANG.set_lang("en", true)
	FLOW.set_intro_return_target("sector_map")
	push_error("TEST FAIL: " + msg)
	quit(1)


func _run() -> void:
	var orig_seen: bool = SAVE_MGR.was_intro_seen()
	LANG.set_lang("en", true)
	FLOW.reset_intro_session()
	if not MENU_SCRIPT.should_auto_launch_intro():
		_fail("DeusMainMenu.should_auto_launch_intro() must be true at fresh boot")
		return
	FLOW.set_intro_return_target("main_menu")
	if FLOW.consume_intro_return_target() != "main_menu" or FLOW.get_intro_return_target() != "sector_map":
		_fail("consume_intro_return_target() did not return and reset return target cleanly")
		return
	await process_frame

	var packed: PackedScene = load(INTRO_SCENE) as PackedScene
	var live: DeusIntroScreen = packed.instantiate() as DeusIntroScreen
	root.add_child(live)
	await process_frame

	var showcase: HBoxContainer = live.find_child("VisualShowcase", true, false) as HBoxContainer
	var dots_box: HBoxContainer = live.find_child("ChapterDotsBox", true, false) as HBoxContainer
	var sync_btn: Button = live.find_child("SyncStartButton", true, false) as Button
	var lang_btn: Button = live.find_child("LanguageToggleButton", true, false) as Button
	var sheen_node: Control = live.find_child("TitleLightSheen", true, false) as Control
	var rule_fx_node: Control = live.find_child("RuleGlowFx", true, false) as Control
	var fg_embers_node: Control = live.find_child("ForegroundEmbers", true, false) as Control
	if showcase == null or dots_box == null or sync_btn == null or lang_btn == null or sheen_node == null or rule_fx_node == null or fg_embers_node == null:
		_fail("Missing v2.0 intro nodes (VisualShowcase / ChapterDotsBox / SyncStartButton / LanguageToggleButton / TitleLightSheen / RuleGlowFx / ForegroundEmbers)")
		return
	if MENU_SCRIPT.should_auto_launch_intro():
		_fail("DeusMainMenu.should_auto_launch_intro() must turn false after Intro starts")
		return
	if dots_box.get_child_count() != 7:
		_fail("Expected 7 chapter dots, got %d" % dots_box.get_child_count())
		return

	# اختبار التتابع الزمني السينمائي للنصوص (4 نبضات: الوسم -> العنوان + اللمعة -> الخط المتمدد -> تدفق النص)
	var tag_lbl: Label = live.find_child("TagLabel", true, false) as Label
	var title_lbl: Label = live.find_child("TitleLabel", true, false) as Label
	var rule_node: ColorRect = live.find_child("AccentRule", true, false) as ColorRect
	var body_lbl: Label = live.find_child("BodyLabel", true, false) as Label

	live._show_panel(0)
	live.set("_panel_reveal_t", 0.0)
	live.call("_apply_staggered_reveal")
	if title_lbl.modulate.a > 0.01 or rule_node.size.x > 1.0 or body_lbl.visible_ratio > 0.01:
		_fail("At t=0.0s, title/rule/body must still be hidden before their staggered beats")
		return

	live.set("_panel_reveal_t", 0.25)
	live.call("_apply_staggered_reveal")
	if tag_lbl.modulate.a < 0.5 or title_lbl.modulate.a > 0.01 or body_lbl.visible_ratio > 0.01:
		_fail("At t=0.25s, tag must appear first while title and body wait")
		return

	live.set("_panel_reveal_t", 0.65)
	live.call("_apply_staggered_reveal")
	if title_lbl.modulate.a < 0.5 or rule_node.size.x > 1.0 or body_lbl.visible_ratio > 0.01:
		_fail("At t=0.65s, title must reveal while rule and body wait")
		return

	live.set("_panel_reveal_t", 1.05)
	live.call("_apply_staggered_reveal")
	if rule_node.size.x < 80.0 or body_lbl.visible_ratio > 0.01:
		_fail("At t=1.05s, rule must expand from center (got %.1f) before body text reveals" % rule_node.size.x)
		return

	live.set("_panel_reveal_t", 1.80)
	live.call("_apply_staggered_reveal")
	if body_lbl.visible_ratio <= 0.30 or body_lbl.visible_ratio >= 0.99:
		_fail("At t=1.80s, body_lbl visible_ratio must be mid-typewriter (got %.2f)" % body_lbl.visible_ratio)
		return

	live.set("_panel_reveal_t", 2.60)
	live.call("_apply_staggered_reveal")
	if rule_node.size.x < 259.0 or body_lbl.visible_ratio < 0.99:
		_fail("At t=2.60s, rule (%.1f) and body (%.2f) must finish revealing" % [rule_node.size.x, body_lbl.visible_ratio])
		return

	# اختبار اللغة الإنجليزية أولاً ثم التبديل إلى العربية والرجوع للإنجليزية
	if LANG.get_lang() != "en" or title_lbl.text != "In the beginning, there was the Code.":
		_fail("Expected default language English on Intro Panel 0, got lang=%s title=%s" % [LANG.get_lang(), title_lbl.text])
		return
	lang_btn.emit_signal("pressed")
	if LANG.get_lang() != "ar" or title_lbl.text != "في بداية كل شيء، كان الكود.":
		_fail("Clicking LanguageToggleButton did not switch Intro to Arabic, got lang=%s title=%s" % [LANG.get_lang(), title_lbl.text])
		return
	lang_btn.emit_signal("pressed")
	if LANG.get_lang() != "en" or title_lbl.text != "In the beginning, there was the Code.":
		_fail("Clicking LanguageToggleButton a second time did not switch back to English")
		return

	# لوحة 1 (THE FALL) يجب أن تفعّل انقطاع الموجة (_signal_blackout)
	var dot1: Button = dots_box.get_node("ChapterDot_1") as Button
	dot1.emit_signal("pressed")
	await process_frame
	if not bool(live.get("_signal_blackout")):
		_fail("Panel 1 (THE FALL) must activate _signal_blackout")
		return

	# لوحة 2 (THE AWAKENING) توقف الانقطاع وتطلق موجة صدمة واستعراض منشآت/وحدات DEUS
	var dot2: Button = dots_box.get_node("ChapterDot_2") as Button
	dot2.emit_signal("pressed")
	await process_frame
	if bool(live.get("_signal_blackout")):
		_fail("Panel 2 (DEUS awakening) must clear _signal_blackout")
		return
	if float(live.get("_shockwave_timer")) <= 0.0:
		_fail("Panel 2 must trigger expanding shockwave")
		return
	if showcase.get_child_count() < 2:
		_fail("Panel 2 showcase expected multiple DEUS holo cards, got %d" % showcase.get_child_count())
		return

	# لوحة 4 و 5 و 6 (العروش الخمسة وكل الفصائل): تحقق من أن كل البطاقات تحتوي TextureRect حقيقيًا (بما في ذلك ORACLE و PROMETHEUS)
	var dot4: Button = dots_box.get_node("ChapterDot_4") as Button
	dot4.emit_signal("pressed")
	await process_frame
	if showcase.get_child_count() != 3:
		_fail("Panel 4 expected 3 throne cards, got %d" % showcase.get_child_count())
		return
	for ch4: Node in showcase.get_children():
		if ch4.find_child("*", true, false) == null or _count_textures_in(ch4) < 1:
			_fail("Panel 4 card missing TextureRect (ORACLE must have real asset)")
			return

	var dot5: Button = dots_box.get_node("ChapterDot_5") as Button
	dot5.emit_signal("pressed")
	await process_frame
	if showcase.get_child_count() != 3:
		_fail("Panel 5 expected 3 cards, got %d" % showcase.get_child_count())
		return
	for ch5: Node in showcase.get_children():
		if _count_textures_in(ch5) < 1:
			_fail("Panel 5 card missing TextureRect (PROMETHEUS must have real asset)")
			return

	var dot6: Button = dots_box.get_node("ChapterDot_6") as Button
	dot6.emit_signal("pressed")
	await process_frame
	if showcase.get_child_count() != 5:
		_fail("Panel 6 expected 5 faction cards, got %d" % showcase.get_child_count())
		return
	for ch6: Node in showcase.get_children():
		if _count_textures_in(ch6) < 1:
			_fail("Panel 6 all_factions card missing TextureRect")
			return

	# الدخول للوحة الختامية والنقر على زر بدء التزامن (يستغرق headless انتقالاً فورياً؛ نراقب الإشارة قبل تحريره)
	live.connect("intro_finished", func(skipped: bool) -> void:
		_finished_emitted = true
		_finished_skipped = skipped
	)
	live._enter_title_card()
	if not sync_btn.is_visible_in_tree():
		_fail("SyncStartButton not visible on TitleCard")
		return
	sync_btn.emit_signal("pressed")
	if not _finished_emitted or _finished_skipped:
		_fail("SyncStartButton did not emit intro_finished(false)")
		return

	if orig_seen:
		SAVE_MGR.mark_intro_seen()
	else:
		SAVE_MGR.reset_intro_seen()

	print("ALL_INTRO_V2_TESTS_PASSED")
	quit(0)


func _count_textures_in(n: Node) -> int:
	var count: int = 1 if (n is TextureRect and (n as TextureRect).texture != null) else 0
	for c: Node in n.get_children():
		count += _count_textures_in(c)
	return count
