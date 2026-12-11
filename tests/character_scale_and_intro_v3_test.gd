extends SceneTree

## اختبار تنسيق أحجام الشخصيات والمباني عبر الفصائل الخمسة + حدود العمق الديناميكية + المقدمة v3.0.

const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")
const COMBAT_UNIT := preload("res://scripts/combat/rts_combat_unit.gd")
const BUILDING_SCRIPT := preload("res://scripts/buildings/rts_building.gd")
const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const SCENARIO_MAP_SCRIPT := preload("res://scripts/managers/rts_scenario_iso_map.gd")
const INTRO_SCENE: String = "res://scenes/intro/deus_intro_screen.tscn"
const LANG := preload("res://scripts/core/rts_language.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const SAVE_MGR := preload("res://core/local_save_manager.gd")


func _init() -> void:
	call_deferred("_run_all")


func _fail(msg: String) -> void:
	LANG.set_lang("en", true)
	push_error("TEST FAIL: " + msg)
	print("FAIL: " + msg)
	quit(1)


func _run_all() -> void:
	await process_frame
	if not await _test_unit_and_building_scale_harmonization():
		return
	if not await _test_dynamic_stage_depth_bounds():
		return
	if not await _test_intro_v3_character_stage():
		return
	print("ALL_CHARACTER_SCALE_AND_INTRO_V3_TESTS_PASSED")
	quit(0)


func _measure_unit_opaque_height(u: Node2D) -> float:
	var spr: Sprite2D = u.get_node_or_null("UnitSprite") as Sprite2D
	if spr == null or spr.texture == null:
		return -1.0
	var op: Vector2 = DEPTH_PERSP.get_opaque_pixel_size(spr.texture)
	return op.y * absf(spr.scale.y)


func _test_unit_and_building_scale_harmonization() -> bool:
	var host := Node2D.new()
	root.add_child(host)

	var trooper_specs: Array[Dictionary] = [
		{"fid": "deus", "res": "res://data/units/deus_combat_bot.tres", "spr": "res://assets/processed/deus/units/deus_combat_bot.png"},
		{"fid": "ares", "res": "res://data/units/ares_assault_bot.tres", "spr": "res://assets/processed/ares/units/ares_assault_bot.png"},
		{"fid": "gaia", "res": "res://data/units/gaia_trooper.tres", "spr": "res://assets/processed/gaia/units/gaia_trooper.png"},
		{"fid": "oracle", "res": "res://data/units/oracle_trooper.tres", "spr": "res://assets/processed/oracle/units/oracle_trooper.png"},
		{"fid": "prometheus", "res": "res://data/units/prometheus_trooper.tres", "spr": "res://assets/processed/prometheus/units/prometheus_trooper.png"},
	]

	var trooper_heights: Array[float] = []
	var deus_bot: CharacterBody2D = null
	for spec: Dictionary in trooper_specs:
		var u := COMBAT_UNIT.new() as CharacterBody2D
		u.set("unit_data", load(str(spec["res"])))
		u.set("faction_id", str(spec["fid"]))
		u.set("sprite_path", str(spec["spr"]))
		u.position = Vector2(400.0, 1120.0)
		host.add_child(u)
		if str(spec["fid"]) == "deus":
			deus_bot = u

	for _i: int in range(3):
		await physics_frame

	for ch: Node in host.get_children():
		var h: float = _measure_unit_opaque_height(ch as Node2D)
		if h < 64.0 or h > 92.0:
			var spr: Sprite2D = ch.get_node_or_null("UnitSprite") as Sprite2D
			var info: String = "tex=%s sz=%s op=%s scale=%s img_null=%s" % [
				str(spr.texture.resource_path), str(spr.texture.get_size()),
				str(DEPTH_PERSP.get_opaque_rect(spr.texture)), str(spr.scale),
				str(spr.texture.get_image() == null)
			]
			host.queue_free()
			_fail("Trooper %s opaque height out of harmonized range [64..92]: %.2f (%s)" % [ch.name, h, info])
			return false
		trooper_heights.append(h)

	var min_h: float = trooper_heights.min()
	var max_h: float = trooper_heights.max()
	if max_h / maxf(min_h, 1.0) >= 1.18:
		host.queue_free()
		_fail("Trooper height disparity across factions too large: min=%.2f max=%.2f" % [min_h, max_h])
		return false

	# التحقق من ثبات الحجم عند الالتفاف للخلف (_back.png)
	deus_bot.call("_apply_facing_visual", Vector2(1.0, 0.5))
	await physics_frame
	var h_front: float = _measure_unit_opaque_height(deus_bot)
	deus_bot.call("_apply_facing_visual", Vector2(1.0, -0.5))
	await physics_frame
	var h_back: float = _measure_unit_opaque_height(deus_bot)
	if absf(h_front - h_back) / maxf(h_front, 1.0) > 0.05:
		host.queue_free()
		_fail("DEUS bot height popped between front (%.2f) and back (%.2f)" % [h_front, h_back])
		return false

	# فحص أبطال الفصائل (Champions)
	var champ_specs: Array[Dictionary] = [
		{"fid": "ares", "res": "res://data/units/ares_heavy_mech.tres", "spr": "res://assets/processed/ares/units/ares_heavy_mech.png"},
		{"fid": "gaia", "res": "res://data/units/gaia_champion.tres", "spr": "res://assets/processed/gaia/units/gaia_champion.png"},
		{"fid": "oracle", "res": "res://data/units/oracle_champion.tres", "spr": "res://assets/processed/oracle/units/oracle_champion.png"},
		{"fid": "prometheus", "res": "res://data/units/prometheus_champion.tres", "spr": "res://assets/processed/prometheus/units/prometheus_champion.png"},
	]
	var champs: Array[CharacterBody2D] = []
	for cspec: Dictionary in champ_specs:
		var cu := COMBAT_UNIT.new() as CharacterBody2D
		cu.set("unit_data", load(str(cspec["res"])))
		cu.set("faction_id", str(cspec["fid"]))
		cu.set("sprite_path", str(cspec["spr"]))
		cu.position = Vector2(400.0, 1120.0)
		host.add_child(cu)
		champs.append(cu)
	for _j: int in range(3):
		await physics_frame
	for cu: CharacterBody2D in champs:
		var ch_h: float = _measure_unit_opaque_height(cu)
		if ch_h < 78.0 or ch_h > 108.0:
			host.queue_free()
			_fail("Champion opaque height out of range [78..108]: %.2f" % ch_h)
			return false

	# فحص مقرات القيادة والأبراج الدبلوماسية
	var b_specs: Array[Dictionary] = [
		{"res": "res://data/buildings/deus_command_center.tres", "hq": true},
		{"res": "res://data/buildings/ares_hq.tres", "hq": true},
		{"res": "res://data/buildings/oracle_hq.tres", "hq": true},
		{"res": "res://data/buildings/oracle_diplomatic_tower.tres", "hq": false},
	]
	for bspec: Dictionary in b_specs:
		var bld := BUILDING_SCRIPT.new() as Node2D
		bld.set("building_data", load(str(bspec["res"])))
		host.add_child(bld)
		await process_frame
		var bspr: Sprite2D = bld.get_node_or_null("BuildingSprite") as Sprite2D
		if bspr == null or bspr.texture == null:
			host.queue_free()
			_fail("Missing BuildingSprite for %s" % str(bspec["res"]))
			return false
		var bop: Vector2 = DEPTH_PERSP.get_opaque_pixel_size(bspr.texture)
		var rendered_w: float = bop.x * absf(bspr.scale.x)
		var rendered_h: float = bop.y * absf(bspr.scale.y)
		if bool(bspec["hq"]):
			var max_dim: float = maxf(rendered_w, rendered_h)
			if max_dim < 175.0 or max_dim > 285.0:
				host.queue_free()
				_fail("HQ %s max rendered dimension out of [175..285]: %.2f" % [str(bspec["res"]), max_dim])
				return false
		else:
			if rendered_h > 235.0:
				host.queue_free()
				_fail("Tower %s height inflated beyond 235px: %.2f" % [str(bspec["res"]), rendered_h])
				return false

	host.queue_free()
	await process_frame
	return true


func _test_dynamic_stage_depth_bounds() -> bool:
	var camp_map := ISO_MAP_SCRIPT.new() as Node2D
	root.add_child(camp_map)
	await process_frame
	var b_camp: Vector2 = DEPTH_PERSP.resolve_stage_y_bounds(camp_map)
	camp_map.queue_free()
	await process_frame

	var scen_map := SCENARIO_MAP_SCRIPT.new() as Node2D
	root.add_child(scen_map)
	await process_frame
	var b_scen: Vector2 = DEPTH_PERSP.resolve_stage_y_bounds(scen_map)
	scen_map.queue_free()
	await process_frame

	if b_camp.y <= 2100.0 or b_scen.y <= 3000.0 or b_scen.y <= b_camp.y:
		_fail("Expected campaign max_y > 2100 (got %.1f) and 76x76 scenario max_y > 3000 (got %.1f)" % [b_camp.y, b_scen.y])
		return false
	return true


func _test_intro_v3_character_stage() -> bool:
	var orig_seen: bool = SAVE_MGR.was_intro_seen()
	LANG.set_lang("en", true)
	FLOW.reset_intro_session()

	var packed: PackedScene = load(INTRO_SCENE) as PackedScene
	var live: DeusIntroScreen = packed.instantiate() as DeusIntroScreen
	root.add_child(live)
	await process_frame

	var stage_char: Control = live.get_node_or_null("IntroLayer/Root/StageRoot/HeroicCharacterStage") as Control
	var tc_char: Control = live.get_node_or_null("IntroLayer/Root/TitleCard/HeroicCharacterStage") as Control
	if stage_char == null or tc_char == null:
		root.remove_child(live)
		live.free()
		_fail("Missing HeroicCharacterStage in StageRoot or TitleCard")
		return false

	for p_idx: int in range(DeusIntroScreen.PANELS.size()):
		live._show_panel(p_idx)
		await process_frame
		if (stage_char.get("_actors") as Array).is_empty():
			root.remove_child(live)
			live.free()
			_fail("HeroicCharacterStage has no actors on panel %d" % p_idx)
			return false

	# التحقق من اللوحة 6 (5 فصائل + تمييز عند التمرير)
	var showcase: HBoxContainer = live.find_child("VisualShowcase", true, false) as HBoxContainer
	if showcase == null or showcase.get_child_count() != 5:
		root.remove_child(live)
		live.free()
		_fail("Panel 6 must contain 5 faction cards")
		return false
	live.call("_on_faction_card_hovered", "oracle")
	if str(stage_char.call("get_spotlight_faction")) != "oracle":
		root.remove_child(live)
		live.free()
		_fail("Hovering ORACLE card did not spotlight oracle on HeroicCharacterStage")
		return false

	live._enter_title_card()
	await process_frame
	if (tc_char.get("_actors") as Array).size() != 5:
		root.remove_child(live)
		live.free()
		_fail("TitleCard Pantheon must display all 5 faction champions, got %d" % (tc_char.get("_actors") as Array).size())
		return false

	root.remove_child(live)
	live.free()
	if orig_seen:
		SAVE_MGR.mark_intro_seen()
	else:
		SAVE_MGR.reset_intro_seen()
	return true
