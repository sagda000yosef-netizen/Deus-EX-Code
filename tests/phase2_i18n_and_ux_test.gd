extends SceneTree

## اختبار المرحلة 2:
## 1) التحقق من نظام اللغة الموحّد RTSLanguage (الاشتراك/إلغاء الاشتراك + اتجاه RTL/LTR).
## 2) التحقق من ثنائية اللغة في RTSDifficulty و RTSCampaignFlow.
## 3) التحقق من واجهات الحملة واللعب (SectorMapScreen, Options, Achievements, Progression, PauseMenu, SquadBar, Debrief).
## 4) التحقق من تحسين RTSFogOfWar (تحديث النسيج عند التغيير الفعلي فقط).

const LANG := preload("res://scripts/core/rts_language.gd")
const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const FOG_SCRIPT := preload("res://scripts/managers/rts_fog_of_war.gd")
const PAUSE_SCRIPT := preload("res://ui/hud/rts_pause_menu.gd")
const SQUAD_SCRIPT := preload("res://ui/hud/rts_squad_command_bar.gd")
const OPTIONS_SCRIPT := preload("res://ui/hud/deus_options_panel.gd")
const ACH_PANEL_SCRIPT := preload("res://ui/hud/deus_achievements_panel.gd")
const PROG_PANEL_SCRIPT := preload("res://ui/hud/deus_progression_panel.gd")
const DEBRIEF_SCRIPT := preload("res://ui/hud/rts_mission_debrief.gd")

var _orig_lang: String = "en"
var _listener_hits: int = 0


func _initialize() -> void:
	_orig_lang = LANG.get_lang()
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	LANG.set_lang(_orig_lang, false)
	push_error("FAIL: " + msg)
	print("FAIL: " + msg)
	quit(1)


func _on_lang_cb() -> void:
	_listener_hits += 1


func _run_test() -> void:
	# === 1) RTSLanguage direction & listeners ===
	var cb := Callable(self, "_on_lang_cb")
	LANG.subscribe(cb)
	LANG.set_lang("en", false)
	if LANG.get_layout_direction() != Control.LAYOUT_DIRECTION_LTR:
		_fail("Expected LTR for English")
		return
	LANG.set_lang("ar", false)
	if LANG.get_layout_direction() != Control.LAYOUT_DIRECTION_RTL:
		_fail("Expected RTL for Arabic")
		return
	if _listener_hits != 2:
		_fail("Expected 2 language listener hits, got %d" % _listener_hits)
		return
	LANG.unsubscribe(cb)
	LANG.set_lang("en", false)
	if _listener_hits != 2:
		_fail("Unsubscribed listener should not fire")
		return

	# === 2) RTSDifficulty & RTSCampaignFlow ===
	LANG.set_lang("en", false)
	if DIFFICULTY.get_label(1) != "Balanced":
		_fail("Expected Balanced in EN, got: " + DIFFICULTY.get_label(1))
		return
	if FLOW.get_stage_title(FLOW.STAGES[0]) != "Stage 1 — SYSTEM REBOOT":
		_fail("Expected EN stage title, got: " + FLOW.get_stage_title(FLOW.STAGES[0]))
		return
	LANG.set_lang("ar", false)
	if DIFFICULTY.get_label(1) != "متوازن":
		_fail("Expected متوازن in AR, got: " + DIFFICULTY.get_label(1))
		return
	if FLOW.get_stage_title(FLOW.STAGES[0]).find("المرحلة 1") == -1:
		_fail("Expected AR stage title, got: " + FLOW.get_stage_title(FLOW.STAGES[0]))
		return

	# === 3) Bilingual HUD & Campaign Panels + RTL/LTR ===
	LANG.set_lang("en", false)
	var pause: CanvasLayer = PAUSE_SCRIPT.new() as CanvasLayer
	root.add_child(pause)
	pause.call("mount", null, null, "Stage 1")
	var resume_btn: Button = pause.find_child("ResumeButton", true, false) as Button
	if resume_btn == null or resume_btn.text != "▶ Resume Battle":
		_fail("PauseMenu ResumeButton expected EN text, got: " + (resume_btn.text if resume_btn != null else "null"))
		return
	LANG.set_lang("ar", false)
	pause.call("open_pause")
	var overlay: Control = pause.get_node_or_null("PauseOverlay") as Control
	if overlay == null or overlay.layout_direction != Control.LAYOUT_DIRECTION_RTL or resume_btn.text != "▶ استئناف المعركة":
		_fail("PauseMenu did not switch to Arabic RTL on open_pause")
		return
	pause.call("close_pause")
	pause.queue_free()

	LANG.set_lang("en", false)
	var squad: PanelContainer = SQUAD_SCRIPT.new() as PanelContainer
	root.add_child(squad)
	var count_lbl: Label = squad.find_child("SquadCountLabel", true, false) as Label
	if count_lbl == null or count_lbl.text != "Squad (0)" or squad.layout_direction == Control.LAYOUT_DIRECTION_RTL:
		_fail("SquadBar expected EN text")
		return
	LANG.set_lang("ar", false)
	if count_lbl.text != "الفرقة (0)" or squad.layout_direction != Control.LAYOUT_DIRECTION_RTL:
		_fail("SquadBar did not live-update to Arabic RTL via RTSLanguage listener")
		return
	squad.queue_free()

	var opt: PanelContainer = OPTIONS_SCRIPT.new() as PanelContainer
	root.add_child(opt)
	LANG.set_lang("en", false)
	opt.call("open_panel")
	var opt_diff_btn: Button = opt.find_child("DifficultyBtn_1", true, false) as Button
	if opt_diff_btn == null or opt_diff_btn.text != "Balanced" or opt.layout_direction != Control.LAYOUT_DIRECTION_LTR:
		_fail("OptionsPanel expected EN LTR")
		return
	var opt_lang_btn: Button = opt.find_child("OptionsLanguageButton", true, false) as Button
	if opt_lang_btn == null:
		_fail("OptionsPanel missing OptionsLanguageButton")
		return
	LANG.set_lang("ar", false)
	opt.call("open_panel")
	if opt_diff_btn.text != "متوازن" or opt.layout_direction != Control.LAYOUT_DIRECTION_RTL:
		_fail("OptionsPanel did not update to AR RTL")
		return
	opt.queue_free()

	var ach_panel: PanelContainer = ACH_PANEL_SCRIPT.new() as PanelContainer
	root.add_child(ach_panel)
	LANG.set_lang("en", false)
	ach_panel.call("open_panel")
	if ach_panel.layout_direction != Control.LAYOUT_DIRECTION_LTR:
		_fail("AchievementsPanel expected LTR in EN")
		return
	LANG.set_lang("ar", false)
	ach_panel.call("open_panel")
	if ach_panel.layout_direction != Control.LAYOUT_DIRECTION_RTL:
		_fail("AchievementsPanel expected RTL in AR")
		return
	ach_panel.queue_free()

	var prog_panel: PanelContainer = PROG_PANEL_SCRIPT.new() as PanelContainer
	root.add_child(prog_panel)
	LANG.set_lang("en", false)
	prog_panel.call("open_panel")
	if prog_panel.layout_direction != Control.LAYOUT_DIRECTION_LTR:
		_fail("ProgressionPanel expected LTR in EN")
		return
	LANG.set_lang("ar", false)
	prog_panel.call("open_panel")
	if prog_panel.layout_direction != Control.LAYOUT_DIRECTION_RTL:
		_fail("ProgressionPanel expected RTL in AR")
		return
	prog_panel.queue_free()

	var debrief: Node = DEBRIEF_SCRIPT.new()
	root.add_child(debrief)
	LANG.set_lang("en", false)
	var vp := PanelContainer.new()
	var vb := VBoxContainer.new()
	vp.add_child(vb)
	root.add_child(vp)
	debrief.call("configure", "", null, 240.0)
	debrief.call("attach_to_victory_panel", vp, 60.0)
	var stars_lbl: Label = vp.find_child("DebriefStarsLabel", true, false) as Label
	if stars_lbl == null or not stars_lbl.text.begins_with("Performance Rating:"):
		_fail("DebriefStarsLabel expected EN text")
		return
	vp.queue_free()
	debrief.queue_free()

	# SectorMapScreen bilingual & RTL/LTR
	FLOW.mark_intro_shown_this_session()
	LANG.set_lang("en", false)
	var sm_packed: PackedScene = load("res://scenes/campaign/sector_map_screen.tscn") as PackedScene
	var sm: Node = sm_packed.instantiate()
	root.add_child(sm)
	await process_frame
	var sm_root: Control = sm.get_node_or_null("SectorMapUI/Root") as Control
	var sm_prog: Label = sm.find_child("ProgressLabel", true, false) as Label
	var sm_lang_btn: Button = sm.find_child("LanguageToggleButton", true, false) as Button
	if sm_root == null or sm_prog == null or sm_lang_btn == null:
		_fail("SectorMapScreen missing expected UI nodes")
		return
	if sm_root.layout_direction != Control.LAYOUT_DIRECTION_LTR or not sm_prog.text.begins_with("Progress:"):
		_fail("SectorMapScreen expected EN LTR, got: " + sm_prog.text)
		return
	LANG.set_lang("ar", false)
	sm.call("_refresh")
	if sm_root.layout_direction != Control.LAYOUT_DIRECTION_RTL or not sm_prog.text.begins_with("التقدم:"):
		_fail("SectorMapScreen did not switch to AR RTL, got: " + sm_prog.text)
		return
	sm.queue_free()

	# === 4) RTSFogOfWar dirty-flag texture upload optimization ===
	var iso: Node2D = ISO_MAP_SCRIPT.new() as Node2D
	root.add_child(iso)
	var fog: Node2D = FOG_SCRIPT.new() as Node2D
	root.add_child(fog)
	fog.call("initialize", iso)
	if int(fog.call("get_texture_updates_count")) != 1:
		_fail("Expected 1 texture update after FogOfWar.initialize")
		return
	var sources_a: Array[Dictionary] = [{"cell": Vector2i(5, 5), "radius": 4}]
	for _k: int in range(5):
		fog.call("refresh_visibility", sources_a)
	if int(fog.call("get_texture_updates_count")) != 2:
		_fail("Expected exactly 2 texture updates after 5 identical refreshes, got %d" % int(fog.call("get_texture_updates_count")))
		return
	var sources_b: Array[Dictionary] = [{"cell": Vector2i(10, 10), "radius": 4}]
	fog.call("refresh_visibility", sources_b)
	if int(fog.call("get_texture_updates_count")) != 3:
		_fail("Expected 3rd texture update after vision source moved")
		return
	fog.queue_free()
	iso.queue_free()
	await process_frame

	LANG.set_lang(_orig_lang, false)
	print("PASS: Phase 2 bilingual AR/EN i18n, RTL/LTR layout, and FogOfWar dirty-flag optimization verified.")
	quit(0)
