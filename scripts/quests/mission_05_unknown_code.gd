class_name Mission05UnknownCode
extends "res://scripts/quests/rts_mission_base.gd"

# cspell:disable
## المهمة الخامسة — ختام الفصل الأول: UNKNOWN CODE.
## اكتشاف المنشأة المدفونة تحت المدينة القديمة، استعادة أجزاء PRIME CODE الثلاثة،
## صد موجة ORACLE الدفاعية، وفك الشيفرة الكاملة لبدء الفصل الثاني (عهد الأنظمة الخمسة).

const FRAGMENT_SCRIPT := preload("res://scripts/buildings/rts_prime_fragment.gd")
const JAMMER_SCRIPT := preload("res://scripts/buildings/rts_signal_interference.gd")
const MISSION_DATA_RES := preload("res://data/missions/mission_05_unknown_code_data.tres")

const STAGE_ID: String = "mission_05_unknown_code"
const NEXT_STAGE_SCENE: String = "res://scenes/battlefield/deus_mining_diplomacy_hub.tscn"
const PREV_STAGE_SCENE: String = "res://scenes/battlefield/mission_04_core_factory.tscn"
const FRAGMENTS_REQUIRED: int = 3

var fragments: Array[Node2D] = []
var _oracle_units: Array[Node2D] = []

var fragments_collected: int = 0
var power_plant_built: bool = false
var unit_factory_built: bool = false
var wave_spawned: bool = false
var wave_warning_timer: float = 0.0
var wave_defeated: bool = false
var elapsed_time: float = 0.0

var obj1_ruins_explored: bool = false
var obj2_supply_line: bool = false
var obj3_fragments_recovered: bool = false
var obj4_jammer_cleared: bool = false
var obj5_key_code_assembled: bool = false
var obj6_oracle_wave_repelled: bool = false
var obj7_unknown_code_decoded: bool = false


func _get_mission_data() -> Resource:
	return MISSION_DATA_RES


func _get_mission_config() -> Dictionary:
	return {
		"stage_id": STAGE_ID,
		"hud_name": "Mission05HUD",
		"arena_plate_path": "res://assets/environment/terrain/arena_oracle_signal_sanctum.png",
		"arena_plate_is_diamond": true,
		"arena_rim_color": Color("#FBBF24"),
		"panel_bg_color": Color(0.08, 0.06, 0.12, 0.78),
		"panel_border_color": Color(0.98, 0.75, 0.14, 0.75),
		"title_color": Color("#FDE047"),
		"initial_res_text": "⚡ ENERGY: 0 / 130   |   🔩 ALLOYS: 620",
		"prev_scene": PREV_STAGE_SCENE,
		"back_btn_name": "BackCoreFactoryButton",
		"back_btn_text": "◀ المرحلة 4",
		"next_scene": NEXT_STAGE_SCENE,
		"next_btn_name": "NextChapterTwoButton",
		"next_btn_text": "🏦 الفصل الثاني: الاقتصاد والدبلوماسية ▶",
		"hero_spawn_cell": Vector2i(5, 6),
		"default_bg_id": "oracle_signal_sanctum",
		"protocol_faction": "oracle",
		"audio_track": 1,
		"start_credits": 1200,
		"obj_panel_size": Vector2(300.0, 200.0),
		"objectives_header": "أهداف UNKNOWN CODE (Tab للإخفاء)",
		"pause_title": "المهمة 5: UNKNOWN CODE",
		"debrief_par_time": 420.0,
		"quick_unit_res": UNIT_TANK_RES,
		"quick_unit_sprite": SPRITE_TANK,
		"quick_unit_btn_text": "🛡️ إنتاج دبابة (160 🔩)",
		"victory_panel_name": "UnknownCodeVictoryPanel",
		"victory_half_size": Vector2(300.0, 165.0),
		"victory_title": "✅ MISSION COMPLETE — UNKNOWN CODE",
		"victory_desc": (
			"تم فك شيفرة UNKNOWN CODE الكاملة، وانتهى الفصل الأول: THE AWAKENING.\n"
			+ "عهد الأنظمة الخمسة يبدأ الآن: DEUS · ARES · GAIA · ORACLE · PROMETHEUS.\n"
			+ "المرحلة التالية: الفصل الثاني — الاقتصاد والدبلوماسية."
		),
		"victory_next_btn_name": "VictoryNextChapterTwoButton",
		"victory_next_btn_text": "▶ الانتقال إلى الفصل الثاني: الاقتصاد والدبلوماسية",
		"victory_btn_width": 380.0,
	}


func _build_objective_specs() -> Array[Dictionary]:
	return [
		{"label": "1. استكشاف المنشأة المدفونة تحت المدينة", "done": false, "key": "explore"},
		{"label": "2. بناء محطة طاقة ومصنع لتأمين الإمداد", "done": false, "key": "supply"},
		{"label": "3. استعادة أجزاء PRIME CODE الثلاثة (3/3)", "done": false, "key": "fragments"},
		{"label": "4. تحييد تشويش المدينة القديمة", "done": false, "key": "jammer"},
		{"label": "5. تجميع مفتاح الشيفرة الكامل", "done": false, "key": "assemble"},
		{"label": "6. صد موجة ORACLE الدفاعية", "done": false, "key": "wave"},
		{"label": "7. فك شيفرة UNKNOWN CODE", "done": false, "key": "decode"},
	]


func _spawn_mission_entities() -> void:
	var hq_cell: Vector2i = MISSION_DATA_RES.get("deus_hq_cell")
	_spawn_starter_deus_squad(hq_cell, "Uc")

	# مصدر تشويش المدينة القديمة
	var jammer_cell: Vector2i = MISSION_DATA_RES.get("jammer_cell")
	signal_jammer = JAMMER_SCRIPT.new() as CharacterBody2D
	signal_jammer.name = "AncientCityJammer"
	signal_jammer.set("grid_cell", jammer_cell)
	signal_jammer.set("max_sync", 160.0)
	signal_jammer.position = iso_map.call("cell_to_world", jammer_cell)
	signal_jammer.connect("jammer_disabled", _on_jammer_disabled)
	units_layer.add_child(signal_jammer)

	# أجزاء PRIME CODE الثلاثة
	var frag_cells: Array[Vector2i] = [
		Vector2i(12, 4),
		Vector2i(7, 12),
		Vector2i(18, 18),
	]
	for i: int in range(frag_cells.size()):
		var frag: Node2D = FRAGMENT_SCRIPT.new() as Node2D
		frag.name = "PrimeFragment_%d" % (i + 1)
		frag.set("fragment_index", i + 1)
		frag.set("grid_cell", frag_cells[i])
		frag.position = iso_map.call("cell_to_world", frag_cells[i])
		frag.connect("fragment_revealed", _on_fragment_revealed)
		frag.connect("fragment_collected", _on_fragment_collected)
		units_layer.add_child(frag)
		fragments.append(frag)

	# حراس ORACLE الموزعون (أصول ORACLE الأصلية)
	var guard_cells: Array[Vector2i] = [
		Vector2i(11, 5),
		Vector2i(6, 11),
		Vector2i(16, 16),
	]
	for i: int in range(guard_cells.size()):
		var is_seer: bool = (i == 1)
		var g: CharacterBody2D = _spawn_combat_unit(
			UNIT_ORACLE_CHAMPION_RES if is_seer else UNIT_ORACLE_TROOPER_RES,
			"oracle",
			SPRITE_ORACLE_CHAMPION if is_seer else SPRITE_ORACLE_TROOPER,
			guard_cells[i],
			"ORACLE_Scout_%02d" % (i + 1),
			0.145 if is_seer else 0.125,
			-24.0 if is_seer else -22.0,
			true
		)
		g.set("visual_faction_id", "oracle")
		g.set("permanent_neutralize_on_zero", true)
		_oracle_units.append(g)


func _register_offscreen_markers() -> void:
	for i: int in range(fragments.size()):
		offscreen_indicators.call("set_objective_marker", "prime_fragment_%d" % (i + 1), fragments[i], "جزء PRIME CODE", Color("#FBBF24"), "💠", 1)
	if signal_jammer != null:
		offscreen_indicators.call("set_objective_marker", "ancient_jammer", signal_jammer, "تشويش المدينة", Color("#EF4444"), "⚠", 2)
	offscreen_indicators.call("track_node_group", "oracle_wave", _oracle_units, "ORACLE", Color("#B388FF"), "⚔", 2)


func _get_fog_tracked_enemies() -> Array[Node2D]:
	return _oracle_units


func _on_mission_tick(delta: float, deus_active: Array[Node2D]) -> void:
	elapsed_time += delta

	for frag: Node2D in fragments:
		if is_instance_valid(frag):
			frag.call("evaluate_step", delta, deus_active)

	# الهدف 1: استكشاف المنشأة المدفونة (الوصول إلى مركز المدينة القديمة)
	if not obj1_ruins_explored:
		var center_pos: Vector2 = iso_map.call("cell_to_world", Vector2i(13, 10))
		for u: Node2D in deus_active:
			if u.global_position.distance_to(center_pos) <= 200.0:
				obj1_ruins_explored = true
				_mark_objective("explore")
				_play_voice(VOICE_ONLINE_PATH)
				_on_status_message("تم الوصول إلى المنشأة المدفونة — رموز PRIME CODE بدأت تظهر!")
				_refresh_objectives_ui()
				break

	# الهدف 6: موجة ORACLE الدفاعية (تُطلق بعد استعادة الأجزاء)
	if obj3_fragments_recovered and not wave_spawned:
		wave_spawned = true
		wave_warning_timer = 12.0
		_on_status_message("⚠️ تحذير: موجة ORACLE الدفاعية قادمة خلال 12 ثانية لحماية الشيفرة!")
	elif wave_spawned and not obj6_oracle_wave_repelled:
		if wave_warning_timer > 0.0:
			wave_warning_timer = maxf(0.0, wave_warning_timer - delta)
			if wave_warning_timer <= 0.0:
				_spawn_oracle_wave()
		elif _count_active_oracle() == 0:
			wave_defeated = true
			obj6_oracle_wave_repelled = true
			_mark_objective("wave")
			_on_status_message("تم صد موجة ORACLE — طريق فك الشيفرة آمن.")
			_refresh_objectives_ui()


func _spawn_oracle_wave() -> void:
	var wave_cells: Array[Vector2i] = [
		Vector2i(19, 5),
		Vector2i(19, 12),
		Vector2i(5, 16),
	]
	for i: int in range(wave_cells.size()):
		var is_carrier: bool = (i == 1)
		var g: CharacterBody2D = _spawn_combat_unit(
			UNIT_ORACLE_VEHICLE_RES if is_carrier else UNIT_ORACLE_TROOPER_RES,
			"oracle",
			SPRITE_ORACLE_VEHICLE if is_carrier else SPRITE_ORACLE_TROOPER,
			wave_cells[i],
			"ORACLE_Wave_%02d" % (i + 1),
			0.17 if is_carrier else 0.125,
			-12.0 if is_carrier else -22.0,
			true
		)
		g.set("visual_faction_id", "oracle")
		g.set("permanent_neutralize_on_zero", true)
		_oracle_units.append(g)
	_on_status_message("⚔️ بدأت موجة ORACLE الدفاعية — صدها لحماية الشيفرة!")


func _on_building_placed(building: Node2D, building_id: String, _cell: Vector2i) -> void:
	super._on_building_placed(building, building_id, _cell)
	if building_id == "deus_power_plant":
		power_plant_built = true
	elif building_id == "deus_unit_factory":
		unit_factory_built = true
	if power_plant_built and unit_factory_built and not obj2_supply_line:
		obj2_supply_line = true
		_mark_objective("supply")
		_on_status_message("تم تأسيس خط الإمداد — واصل استعادة أجزاء الشيفرة.")
		_refresh_objectives_ui()


func _on_fragment_revealed(frag: Node2D) -> void:
	var idx: int = int(frag.get("fragment_index")) if frag.get("fragment_index") != null else 0
	_on_status_message("✨ رُصد جزء PRIME CODE رقم %d — اقترب لجمعه." % idx)


func _on_fragment_collected(_frag: Node2D) -> void:
	fragments_collected += 1
	_mark_objective_label("fragments", "3. استعادة أجزاء PRIME CODE الثلاثة (%d/%d)" % [mini(fragments_collected, FRAGMENTS_REQUIRED), FRAGMENTS_REQUIRED])
	_play_voice(VOICE_SOLVED_PATH)
	if fragments_collected >= FRAGMENTS_REQUIRED and not obj3_fragments_recovered:
		obj3_fragments_recovered = true
		_mark_objective("fragments")
		_on_status_message("تم استعادة أجزاء الشيفرة الثلاثة — ORACLE أطلق موجة دفاعية!")
	_refresh_objectives_ui()


func _on_jammer_disabled(_j: Node2D) -> void:
	if not obj4_jammer_cleared:
		obj4_jammer_cleared = true
		_mark_objective("jammer")
		_on_status_message("تم تحييد تشويش المدينة القديمة — الشيفرة مكشوفة بالكامل.")
		_refresh_objectives_ui()


func _count_active_oracle() -> int:
	var c: int = 0
	for e: Node2D in _oracle_units:
		if is_instance_valid(e) and not bool(e.get("is_in_standby")):
			c += 1
	return c


func _check_mission_victory() -> void:
	if is_mission_complete:
		return
	# الهدف 5: تجميع مفتاح الشيفرة الكامل = الأجزاء الثلاثة + إسكات التشويش
	if not obj5_key_code_assembled and obj3_fragments_recovered and obj4_jammer_cleared:
		obj5_key_code_assembled = true
		_mark_objective("assemble")
		_play_voice(VOICE_ONLINE_PATH)
		_on_status_message("🔑 تم تجميع مفتاح الشيفرة الكامل — اصمد لحظة فك التشفير.")
		_refresh_objectives_ui()

	if obj5_key_code_assembled and obj6_oracle_wave_repelled and not obj7_unknown_code_decoded:
		obj7_unknown_code_decoded = true
		_mark_objective("decode")
		_complete_mission(STAGE_ID, ["oracle"], "🏆 UNKNOWN CODE مفكوك — انتهى فصل الاستيقاظ وبدأ عهد الأنظمة الخمسة!")
