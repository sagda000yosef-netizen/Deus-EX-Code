class_name Mission04CoreFactory
extends "res://scripts/quests/rts_mission_base.gd"

# cspell:disable
## المهمة الرابعة من الحملة — DEUS EX CODE: MISSION 04 (THE CORE FACTORY).
## كسر حصار ORACLE عن مصنع النواة القديم، تأمينه، استخراج أرشيف THE PRIME CODE،
## وإفشال اختراق ORACLE بعد بناء إسناد القاعدة (طاقة + مصنع).

const CORE_FACTORY_SCRIPT := preload("res://scripts/buildings/rts_core_factory.gd")
const FRAGMENT_SCRIPT := preload("res://scripts/buildings/rts_prime_fragment.gd")
const JAMMER_SCRIPT := preload("res://scripts/buildings/rts_signal_interference.gd")
const MISSION_DATA_RES := preload("res://data/missions/mission_04_core_factory_data.tres")

const STAGE_ID: String = "mission_04_core_factory"
const NEXT_STAGE_SCENE: String = "res://scenes/battlefield/mission_05_unknown_code.tscn"
const PREV_STAGE_SCENE: String = "res://scenes/battlefield/mission_03_first_contact.tscn"
const FRAGMENTS_REQUIRED: int = 2

var core_factory: Node2D = null
var fragments: Array[Node2D] = []
var _oracle_units: Array[Node2D] = []

var fragments_collected: int = 0
var power_plant_built: bool = false
var unit_factory_built: bool = false

var obj1_support_base: bool = false
var obj2_factory_discovered: bool = false
var obj3_siege_broken: bool = false
var obj4_factory_secured: bool = false
var obj5_archive_extracted: bool = false
var obj6_fragments_collected: bool = false
var obj7_intrusion_stopped: bool = false


func _get_mission_data() -> Resource:
	return MISSION_DATA_RES


func _get_mission_config() -> Dictionary:
	return {
		"stage_id": STAGE_ID,
		"hud_name": "Mission04HUD",
		"arena_plate_path": "res://assets/environment/terrain/arena_deus_reboot_citadel.png",
		"arena_rim_color": Color("#B388FF"),
		"panel_bg_color": Color(0.05, 0.06, 0.14, 0.76),
		"panel_border_color": Color(0.70, 0.53, 1.0, 0.7),
		"title_color": Color("#C4B5FD"),
		"initial_res_text": "⚡ ENERGY: 0 / 120   |   🔩 ALLOYS: 560",
		"prev_scene": PREV_STAGE_SCENE,
		"back_btn_name": "BackFirstContactButton",
		"back_btn_text": "◀ المرحلة 3",
		"next_scene": NEXT_STAGE_SCENE,
		"next_btn_name": "NextUnknownCodeButton",
		"next_btn_text": "🔑 المرحلة 5: UNKNOWN CODE ▶",
		"hero_spawn_cell": Vector2i(4, 5),
		"default_bg_id": "deus_reboot_citadel",
		"protocol_faction": "oracle",
		"audio_track": 2,
		"start_credits": 1000,
		"obj_panel_size": Vector2(290.0, 192.0),
		"objectives_header": "أهداف THE CORE FACTORY (Tab للإخفاء)",
		"pause_title": "المهمة 4: THE CORE FACTORY",
		"debrief_par_time": 380.0,
		"quick_unit_res": UNIT_BOT_RES,
		"quick_unit_sprite": SPRITE_BOT,
		"quick_unit_btn_text": "🤖 إنتاج Combat Bot (90 🔩)",
		"victory_panel_name": "CoreFactoryVictoryPanel",
		"victory_half_size": Vector2(290.0, 155.0),
		"victory_title": "✅ MISSION COMPLETE — THE CORE FACTORY",
		"victory_desc": (
			"تم كسر حصار ORACLE واستخراج أرشيف PRIME CODE من مصنع النواة.\n"
			+ "أُفشل الاختراق، وأصبحت شفرة النظام في حوزة DEUS.\n"
			+ "المرحلة التالية: المهمة 5 — UNKNOWN CODE."
		),
		"victory_next_btn_name": "VictoryNextUnknownCodeButton",
		"victory_next_btn_text": "▶ الانتقال إلى المهمة 5: UNKNOWN CODE",
		"victory_btn_width": 360.0,
	}


func _build_objective_specs() -> Array[Dictionary]:
	return [
		{"label": "1. بناء محطة الطاقة ومصنع الوحدات", "done": false, "key": "support"},
		{"label": "2. الوصول إلى مصنع النواة (Core Factory)", "done": false, "key": "discover"},
		{"label": "3. كسر حصار ORACLE المحاصر", "done": false, "key": "siege"},
		{"label": "4. تأمين مصنع النواة", "done": false, "key": "secure"},
		{"label": "5. استخراج أرشيف PRIME CODE من المصنع", "done": false, "key": "archive"},
		{"label": "6. جمع أجزاء PRIME CODE (2/2)", "done": false, "key": "fragments"},
		{"label": "7. إفشال اختراق ORACLE للمصنع", "done": false, "key": "intrusion"},
	]


func agent_anchor_cell() -> Vector2i:
	return MISSION_DATA_RES.get("deus_hq_cell") as Vector2i


func _spawn_mission_entities() -> void:
	var hq_cell: Vector2i = agent_anchor_cell()
	_spawn_starter_deus_squad(hq_cell, "Cf")

	# مصنع النواة في قلب الخريطة
	var factory_cell: Vector2i = MISSION_DATA_RES.get("stranded_squad_cell")
	core_factory = CORE_FACTORY_SCRIPT.new() as Node2D
	core_factory.name = "CoreFactory"
	core_factory.set("grid_cell", factory_cell)
	core_factory.set("display_name_ar", "مصنع النواة THE CORE FACTORY")
	core_factory.position = iso_map.call("cell_to_world", factory_cell)
	core_factory.connect("factory_discovered", _on_factory_discovered)
	core_factory.connect("factory_secured", _on_factory_secured)
	core_factory.connect("factory_activated", _on_factory_activated)
	buildings_layer.add_child(core_factory)

	# مصدر تشويش ORACLE بجوار المصنع (أحد أشكال الحصار)
	var jammer_cell: Vector2i = MISSION_DATA_RES.get("jammer_cell")
	signal_jammer = JAMMER_SCRIPT.new() as CharacterBody2D
	signal_jammer.name = "OracleSiegeJammer"
	signal_jammer.set("grid_cell", jammer_cell)
	signal_jammer.position = iso_map.call("cell_to_world", jammer_cell)
	signal_jammer.connect("jammer_disabled", _on_jammer_disabled)
	units_layer.add_child(signal_jammer)

	# أجزاء PRIME CODE مخبأة حول المصنع
	var frag_cells: Array[Vector2i] = [
		factory_cell + Vector2i(-3, 2),
		Vector2i(hq_cell.x - 2, hq_cell.y + 3),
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

	# حراس ORACLE + مركبة الحصار (أصول ORACLE الأصلية)
	var siege_specs: Array[Dictionary] = [
		{
			"cell": factory_cell + Vector2i(2, 0), "res": UNIT_ORACLE_CHAMPION_RES,
			"sprite": SPRITE_ORACLE_CHAMPION, "scale": 0.145, "off_y": - 24.0, "name": "ORACLE_Siege_Seer",
		},
		{
			"cell": factory_cell + Vector2i(-2, 1), "res": UNIT_ORACLE_TROOPER_RES,
			"sprite": SPRITE_ORACLE_TROOPER, "scale": 0.125, "off_y": - 22.0, "name": "ORACLE_Siege_01",
		},
		{
			"cell": jammer_cell + Vector2i(1, -1), "res": UNIT_ORACLE_VEHICLE_RES,
			"sprite": SPRITE_ORACLE_VEHICLE, "scale": 0.17, "off_y": - 12.0, "name": "ORACLE_Siege_Carrier",
		},
		{
			"cell": jammer_cell + Vector2i(-1, 2), "res": UNIT_ORACLE_TROOPER_RES,
			"sprite": SPRITE_ORACLE_TROOPER, "scale": 0.125, "off_y": - 22.0, "name": "ORACLE_Siege_02",
		},
	]
	for gs: Dictionary in siege_specs:
		var g: CharacterBody2D = _spawn_combat_unit(
			gs["res"],
			"oracle",
			str(gs["sprite"]),
			gs["cell"],
			str(gs["name"]),
			float(gs["scale"]),
			float(gs["off_y"]),
			true
		)
		g.set("visual_faction_id", "oracle")
		g.set("permanent_neutralize_on_zero", true)
		_oracle_units.append(g)


func _register_offscreen_markers() -> void:
	if core_factory != null:
		offscreen_indicators.call("set_objective_marker", "core_factory", core_factory, "مصنع النواة", Color("#FDE047"), "⚙", 1)
	for i: int in range(fragments.size()):
		offscreen_indicators.call("set_objective_marker", "prime_fragment_%d" % (i + 1), fragments[i], "جزء PRIME CODE", Color("#FBBF24"), "💠", 2)
	offscreen_indicators.call("track_node_group", "oracle_siege", _oracle_units, "حصار ORACLE", Color("#B388FF"), "⚔", 2)


func _append_extra_vision_sources(sources: Array[Dictionary]) -> void:
	if core_factory != null and is_instance_valid(core_factory) and bool(core_factory.call("is_activated")):
		sources.append({"cell": core_factory.get("grid_cell"), "radius": 6})


func _get_fog_tracked_enemies() -> Array[Node2D]:
	return _oracle_units


func _on_mission_tick(delta: float, deus_active: Array[Node2D]) -> void:
	if core_factory != null and is_instance_valid(core_factory):
		core_factory.call("evaluate_step", delta, deus_active, _oracle_units)
	for frag: Node2D in fragments:
		if is_instance_valid(frag):
			frag.call("evaluate_step", delta, deus_active)

	# الهدف 3: كسر الحصار = تحييد كل حراس ORACLE + إسكات التشويش
	if not obj3_siege_broken:
		var all_neutralized: bool = not _oracle_units.is_empty() and _count_neutralized_oracle() >= _oracle_units.size()
		var jammer_gone: bool = signal_jammer == null or not is_instance_valid(signal_jammer) or bool(signal_jammer.get("is_in_standby"))
		if all_neutralized and jammer_gone:
			obj3_siege_broken = true
			_mark_objective("siege")
			_play_voice(VOICE_SOLVED_PATH)
			_on_status_message("تم كسر حصار ORACLE — المصنع جاهز للتأمين!")
			_refresh_objectives_ui()


func _on_building_placed(building: Node2D, building_id: String, _cell: Vector2i) -> void:
	super._on_building_placed(building, building_id, _cell)
	if building_id == "deus_power_plant":
		power_plant_built = true
	elif building_id == "deus_unit_factory":
		unit_factory_built = true
	if power_plant_built and unit_factory_built and not obj1_support_base:
		obj1_support_base = true
		_mark_objective("support")
		_on_status_message("تم تأسيس إسناد القاعدة (طاقة + مصنع) — انطلق إلى مصنع النواة!")
		_refresh_objectives_ui()


func _on_factory_discovered(_f: Node2D) -> void:
	if not obj2_factory_discovered:
		obj2_factory_discovered = true
		_mark_objective("discover")
		_play_voice(VOICE_ONLINE_PATH)
		_on_status_message("⚙️ تم الوصول إلى THE CORE FACTORY — اكسر حصار ORACLE أولاً!")
		_refresh_objectives_ui()


func _on_factory_secured(_f: Node2D) -> void:
	if not obj4_factory_secured:
		obj4_factory_secured = true
		_mark_objective("secure")
		_on_status_message("تم تأمين مصنع النواة — أبقِ وحدات DEUS في المحيط لاستخراج الأرشيف.")
		_refresh_objectives_ui()


func _on_factory_activated(_f: Node2D) -> void:
	if not obj5_archive_extracted:
		obj5_archive_extracted = true
		_mark_objective("archive")
		_play_voice(VOICE_ONLINE_PATH)
		_on_status_message("💠 تم استخراج أرشيف PRIME CODE من المصنع — ابحث عن أجزاء الشفرة المخبأة.")
		_refresh_objectives_ui()


func _on_jammer_disabled(_j: Node2D) -> void:
	_on_status_message("تم إسكات تشويش ORACLE حول المصنع.")
	_refresh_objectives_ui()


func _on_fragment_revealed(frag: Node2D) -> void:
	var idx: int = int(frag.get("fragment_index")) if frag.get("fragment_index") != null else 0
	_on_status_message("✨ رُصد جزء PRIME CODE رقم %d — اقترب لجمعه." % idx)


func _on_fragment_collected(_frag: Node2D) -> void:
	fragments_collected += 1
	_mark_objective_label("fragments", "6. جمع أجزاء PRIME CODE (%d/%d)" % [mini(fragments_collected, FRAGMENTS_REQUIRED), FRAGMENTS_REQUIRED])
	if fragments_collected >= FRAGMENTS_REQUIRED and not obj6_fragments_collected:
		obj6_fragments_collected = true
		_mark_objective("fragments")
		_play_voice(VOICE_SOLVED_PATH)
		_on_status_message("تم جمع كل أجزاء الشفرة المتاحة — حماية الأرشيف مكتملة!")
	_refresh_objectives_ui()
	_check_mission_victory()


func _count_neutralized_oracle() -> int:
	var c: int = 0
	for e: Node2D in _oracle_units:
		if not is_instance_valid(e) or bool(e.get("is_in_standby")):
			c += 1
	return c


func _check_mission_victory() -> void:
	if is_mission_complete:
		return
	if not (obj3_siege_broken and obj4_factory_secured and obj5_archive_extracted and obj6_fragments_collected):
		return
	obj7_intrusion_stopped = true
	_mark_objective("intrusion")
	_complete_mission(STAGE_ID, [], "🏆 THE CORE FACTORY محمي — تم إفشال اختراق ORACLE للمصنع!")
