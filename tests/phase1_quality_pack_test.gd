extends SceneTree

## اختبار حزمة المرحلة 1:
## 1) تفعيل المزايا الست في شجرة التقدم داخل اللعب (البطل + الاقتصاد + تكلفة الوحدات)
## 2) ضرر القذائف الانفجاري لجميع الفصائل الخمسة دون إصابة الحلفاء
## 3) توليد Texture مخبأة لضباب الحرب في الرادار
## 4) تخطيط القائمة الرئيسية بعمودين وملاءمة الارتفاع لـ 648px.

const SAVE_MGR := preload("res://core/local_save_manager.gd")
const PROGRESSION := preload("res://ui/hud/deus_progression_panel.gd")
const HERO_SCRIPT := preload("res://scripts/units/rts_hero_commander.gd")
const ECO_SCRIPT := preload("res://scripts/economy/rts_economy_manager.gd")
const BLD_MGR_SCRIPT := preload("res://scripts/managers/rts_building_manager.gd")
const UNIT_DATA_SCRIPT := preload("res://scripts/core/rts_unit_data.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const FOG_SCRIPT := preload("res://scripts/managers/rts_fog_of_war.gd")
const RADAR_SCRIPT := preload("res://scripts/managers/rts_radar_system.gd")
const MENU_SCENE := preload("res://scenes/main_menu/deus_main_menu.tscn")

var _backup_data: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run_test")


func _restore_save() -> void:
	SAVE_MGR.save_game_data(_backup_data)
	PROGRESSION.invalidate_cache()


func _fail(msg: String) -> void:
	_restore_save()
	push_error(msg)
	print("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	_backup_data = SAVE_MGR.load_game_data().duplicate(true)

	# 1) تفعيل جميع المزايا الست عبر الحفظ وإعادة التحقق من الكاش
	var test_data: Dictionary = _backup_data.duplicate(true)
	test_data["progression_unlocks"] = {
		"hero_hp_20": true,
		"hero_speed_15": true,
		"hero_cooldown_20": true,
		"start_resources": true,
		"unit_cost_10": true,
		"hero_standby_fast": true,
	}
	SAVE_MGR.save_game_data(test_data)
	PROGRESSION.invalidate_cache()

	for pid: String in ["hero_hp_20", "hero_speed_15", "hero_cooldown_20", "start_resources", "unit_cost_10", "hero_standby_fast"]:
		if not PROGRESSION.is_perk_unlocked(pid):
			_fail("Perk not reported unlocked after cache reload: %s" % pid)
			return

	# أ) البطل القائد
	var hero: Node2D = HERO_SCRIPT.new() as Node2D
	root.add_child(hero)
	await process_frame
	if not is_equal_approx(float(hero.get("max_sync")), 120.0):
		_fail("hero_hp_20 did not raise max_sync to 120, got %s" % str(hero.get("max_sync")))
		return
	if not is_equal_approx(float(hero.get("base_move_speed")), 230.0 * 1.15):
		_fail("hero_speed_15 did not boost base_move_speed by 15%%, got %s" % str(hero.get("base_move_speed")))
		return
	if not is_equal_approx(float(hero.get("attack_cooldown")), 0.42 * 0.80):
		_fail("hero_cooldown_20 did not reduce attack_cooldown by 20%%, got %s" % str(hero.get("attack_cooldown")))
		return
	if not is_equal_approx(float(hero.get("standby_duration")), 3.0):
		_fail("hero_standby_fast did not shorten standby_duration to 3.0, got %s" % str(hero.get("standby_duration")))
		return
	hero.queue_free()

	# ب) الاقتصاد + خصم الوحدات
	var eco: Node = ECO_SCRIPT.new()
	root.add_child(eco)
	eco.call("setup_initial", 100, 300)
	if int(eco.get("energy_capacity")) != 300 or int(eco.call("get_alloys_int")) != 450:
		_fail("start_resources perk did not add +200 energy and +150 alloys")
		return

	var iso_map: Node2D = ISO_MAP_SCRIPT.new() as Node2D
	root.add_child(iso_map)
	var units_layer := Node2D.new()
	root.add_child(units_layer)
	var bld_mgr: Node2D = BLD_MGR_SCRIPT.new() as Node2D
	bld_mgr.set("iso_map", iso_map)
	bld_mgr.set("economy", eco)
	bld_mgr.set("units_layer", units_layer)
	root.add_child(bld_mgr)
	await process_frame

	var dummy_factory := DummyFactory.new()
	dummy_factory.position = iso_map.call("cell_to_world", Vector2i(5, 5))
	root.add_child(dummy_factory)
	(bld_mgr.get("_placed_buildings") as Array).append(dummy_factory)

	var u_data: Resource = UNIT_DATA_SCRIPT.new()
	u_data.set("unit_id", "test_unit")
	u_data.set("display_name_ar", "وحدة اختبار")
	u_data.set("alloy_cost", 100)
	u_data.set("energy_upkeep", 0)
	var spawned: Node2D = bld_mgr.call("produce_unit", u_data) as Node2D
	if spawned == null:
		_fail("produce_unit returned null with dummy factory")
		return
	if int(eco.call("get_alloys_int")) != 360:
		_fail("unit_cost_10 perk expected remaining alloys 360 (450 - 90), got %d" % int(eco.call("get_alloys_int")))
		return

	# 2) ضرر القذائف الانفجاري متعدد الفصائل
	var oracle_u := DummyCombatTarget.new("oracle", Vector2(200.0, 200.0))
	var gaia_u := DummyCombatTarget.new("gaia", Vector2(220.0, 200.0))
	var ally_u := DummyCombatTarget.new("deus", Vector2(210.0, 200.0))
	root.add_child(oracle_u)
	root.add_child(gaia_u)
	root.add_child(ally_u)

	var shell := COMBAT_UNIT_SCRIPT.TankShellFX.new()
	shell.owner_faction = "deus"
	shell.target_node = oracle_u
	shell.disruption = 30.0
	shell.splash_radius = 60.0
	shell.global_position = Vector2(200.0, 200.0)
	root.add_child(shell)
	shell._detonate()

	if not is_equal_approx(oracle_u.damage_taken, 30.0):
		_fail("TankShellFX must deal full disruption to oracle target, got %s" % str(oracle_u.damage_taken))
		return
	if not is_equal_approx(gaia_u.damage_taken, 13.5):
		_fail("TankShellFX must deal 45%% splash disruption to nearby gaia unit, got %s" % str(gaia_u.damage_taken))
		return
	if ally_u.damage_taken > 0.0:
		_fail("TankShellFX must not damage friendly deus unit")
		return

	# 3) الرادار يستخدم ImageTexture مخبأة لضباب الحرب
	var fog: Node2D = FOG_SCRIPT.new() as Node2D
	fog.call("initialize", iso_map)
	root.add_child(fog)
	var radar: Control = RADAR_SCRIPT.new() as Control
	radar.set("iso_map", iso_map)
	radar.set("fog_of_war", fog)
	radar.set("units_layer", units_layer)
	root.add_child(radar)
	radar.call("_refresh_fog_texture", iso_map.get("map_size"))
	var fog_tex: Variant = radar.get("_fog_tex")
	if not (fog_tex is ImageTexture):
		_fail("RTSRadarSystem must cache fog in an ImageTexture")
		return
	var map_sz: Vector2i = iso_map.get("map_size")
	if (fog_tex as ImageTexture).get_size() != Vector2(map_sz):
		_fail("Cached radar fog texture size mismatch")
		return

	# 4) القائمة الرئيسية بعمودين وتناسب 648px
	var menu: Node = MENU_SCENE.instantiate()
	root.add_child(menu)
	await process_frame
	var btns_box: Control = menu.find_child("MenuButtons", true, false) as Control
	var summary_card: Control = menu.find_child("CampaignSummaryCard", true, false) as Control
	if btns_box == null or summary_card == null:
		_fail("DeusMainMenu must build both MenuButtons and CampaignSummaryCard")
		return
	var min_h: float = btns_box.get_combined_minimum_size().y
	if min_h > 460.0:
		_fail("DeusMainMenu MenuButtons minimum height (%s) risks clipping at 648px" % str(min_h))
		return

	menu.queue_free()
	radar.queue_free()
	fog.queue_free()
	shell.queue_free()
	oracle_u.queue_free()
	gaia_u.queue_free()
	ally_u.queue_free()
	dummy_factory.queue_free()
	bld_mgr.queue_free()
	units_layer.queue_free()
	iso_map.queue_free()
	eco.queue_free()

	_restore_save()
	print("PASS: Phase 1 quality pack verified (6 perks active, multi-faction splash, radar fog texture, 2-column main menu).")
	quit(0)


class DummyFactory:
	extends Node2D

	func can_produce_units() -> bool:
		return true

	func get_spawn_world_pos() -> Vector2:
		return global_position + Vector2(24.0, 24.0)


class DummyCombatTarget:
	extends Node2D

	var faction_id: String = "oracle"
	var is_in_standby: bool = false
	var damage_taken: float = 0.0

	func _init(fid: String, pos: Vector2) -> void:
		faction_id = fid
		global_position = pos
		add_to_group("faction_" + fid)

	func apply_sync_disruption(amount: float) -> void:
		damage_taken += amount
