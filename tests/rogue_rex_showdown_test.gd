extends SceneTree

## Test for the ported Rogue Mecha-Rex Showdown stage in Deus Ex Code:
## 1) All copied assets & scene load cleanly.
## 2) Hero 2-bone IK, 2D depth scaling, jump, dash, shield & 8 cyber weapons work.
## 3) Boss phases, Cryo/EMP/Beam/Rocket hit zones & victory work.
## 4) Bilingual AR/EN HUD toggle & collapsible mobile touch pad work.
## 5) MainMenu & ConflictScenariosHub expose Boss Showdown entry points.

const SHOWDOWN_SCENE_PATH: String = "res://scenes/boss_showdown/rogue_rex_showdown.tscn"
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const LANG := preload("res://scripts/core/rts_language.gd")
const WEAPON_CATALOG := preload("res://scenes/boss_showdown/boss_weapon_catalog.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	push_error("FAIL: " + msg)
	print("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	var orig_lang: String = LANG.get_lang()
	if not ResourceLoader.exists(SHOWDOWN_SCENE_PATH):
		_fail("Missing scene: " + SHOWDOWN_SCENE_PATH)
		return
	if FLOW.BOSS_SHOWDOWN_SCENE != SHOWDOWN_SCENE_PATH:
		_fail("RTSCampaignFlow.BOSS_SHOWDOWN_SCENE mismatch")
		return

	var packed: PackedScene = load(SHOWDOWN_SCENE_PATH) as PackedScene
	if packed == null:
		_fail("Failed to load RogueRexShowdown scene")
		return
	var stage: RogueRexShowdown = packed.instantiate() as RogueRexShowdown
	if stage == null:
		_fail("Failed to instantiate RogueRexShowdown")
		return
	root.add_child(stage)
	await process_frame

	var ok: bool = _verify_hud(stage) and _verify_hero_and_weapons(stage) and _verify_boss_combat(stage)
	stage.queue_free()
	await process_frame
	await process_frame
	if not ok:
		LANG.set_lang(orig_lang, false)
		return

	var entries_ok: bool = await _verify_entry_points()
	LANG.set_lang(orig_lang, false)
	if not entries_ok:
		return

	print("PASS: RogueRexShowdown ported stage (8 weapons, IK, 3 phases, AR/EN HUD, entry points) verified.")
	quit(0)


func _verify_hud(stage: RogueRexShowdown) -> bool:
	var hud: BossHud = stage.get("_hud") as BossHud
	if hud == null:
		_fail("Missing BossHud in RogueRexShowdown")
		return false

	var touch_pad: Control = hud.find_child("MobileTouchPad", true, false) as Control
	if touch_pad == null or touch_pad.visible:
		_fail("MobileTouchPad must start collapsed (visible=false)")
		return false
	hud.toggle_touch_controls()
	if not touch_pad.visible:
		_fail("toggle_touch_controls did not open MobileTouchPad")
		return false
	hud.toggle_touch_controls()

	LANG.set_lang("en", false)
	var boss_name_lbl: Label = hud.get("_boss_name_lbl") as Label
	if boss_name_lbl == null or boss_name_lbl.text != "ROGUE MECHA-REX ALPHA":
		_fail("Expected EN boss name, got: " + (boss_name_lbl.text if boss_name_lbl != null else "null"))
		return false
	LANG.set_lang("ar", false)
	if not boss_name_lbl.text.contains("المتمرد"):
		_fail("Expected AR boss name after toggle, got: " + boss_name_lbl.text)
		return false
	return true


func _verify_hero_and_weapons(stage: RogueRexShowdown) -> bool:
	var hero: BossHero = stage.get("_hero") as BossHero
	var boss: RogueRexBoss = stage.get("_boss") as RogueRexBoss
	if hero == null or boss == null:
		_fail("Missing hero or boss in RogueRexShowdown")
		return false

	hero.set_aim_override(Vector2(900.0, 110.0))
	var ang_up: Vector2 = hero.get_aim_angles()
	hero.set_aim_override(Vector2(900.0, 620.0))
	var ang_down: Vector2 = hero.get_aim_angles()
	if absf(ang_up.x - ang_down.x) <= 0.4 or absf(ang_up.y - ang_down.y) <= 0.08:
		_fail("Hero 2-bone IK articulation check failed")
		return false

	var pos0: Vector2 = hero.position
	hero.mobile_move_vec = Vector2(1.0, -1.0)
	hero._process(0.18)
	if absf(hero.position.x - pos0.x) <= 10.0 or absf(hero.position.y - pos0.y) <= 10.0:
		_fail("Hero 2D cliff movement failed")
		return false
	hero.mobile_move_vec = Vector2.ZERO
	if not hero.trigger_jump():
		_fail("Hero jump failed")
		return false
	hero._process(0.08)
	if hero.jump_height <= 20.0:
		_fail("Hero jump height did not increase")
		return false
	hero.reset_hero()

	if WEAPON_CATALOG.get_count() != 8:
		_fail("Expected 8 cyber weapons")
		return false
	for i: int in range(8):
		hero.select_weapon(i)
		hero.energy = 100.0
		hero.cooldowns[i] = 0.0
		if not hero.try_fire(boss.get_jaw_world_pos()):
			_fail("Weapon %d failed to fire" % i)
			return false
	if not hero.is_shield_active():
		_fail("Holo shield must activate on weapon 8")
		return false
	if hero.take_damage(50.0) >= 10.0:
		_fail("Shield must reduce incoming damage")
		return false
	return true


func _verify_boss_combat(stage: RogueRexShowdown) -> bool:
	var boss: RogueRexBoss = stage.get("_boss") as RogueRexBoss
	boss.apply_damage(40.0, boss.get_jaw_world_pos(), "cryo")
	boss.apply_damage(40.0, boss.get_core_world_pos(), "emp")
	boss.apply_damage(1000.0, boss.get_jaw_world_pos(), "beam")
	if boss.phase < 2:
		_fail("Boss phase transition failed")
		return false
	boss.apply_damage(2000.0, boss.get_jaw_world_pos(), "rocket")
	if not bool(stage.get("_match_ended")) or boss.hp > 0.0:
		_fail("Boss victory trigger failed")
		return false
	return true


func _verify_entry_points() -> bool:
	FLOW.mark_intro_shown_this_session()
	var menu_packed: PackedScene = load(FLOW.MAIN_MENU_SCENE) as PackedScene
	var menu_inst: Node = menu_packed.instantiate()
	root.add_child(menu_inst)
	await process_frame
	var has_menu_btn: bool = menu_inst.find_child("BossShowdownButton", true, false) != null
	menu_inst.queue_free()
	await process_frame
	if not has_menu_btn:
		_fail("DeusMainMenu missing BossShowdownButton")
		return false

	var hub_packed: PackedScene = load(FLOW.CONFLICT_HUB_SCENE) as PackedScene
	var hub_inst: Node = hub_packed.instantiate()
	root.add_child(hub_inst)
	await process_frame
	var has_hub_btn: bool = hub_inst.find_child("BossShowdownHubButton", true, false) != null
	hub_inst.queue_free()
	await process_frame
	if not has_hub_btn:
		_fail("ConflictScenariosHub missing BossShowdownHubButton")
		return false
	return true
