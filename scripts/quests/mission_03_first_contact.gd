class_name Mission03FirstContact
extends "res://scripts/quests/rts_mission_base.gd"

# cspell:disable
## المهمة الثالثة من الحملة — DEUS EX CODE: MISSION 03 (FIRST CONTACT).
## أول تواصل مباشر بين DEUS و ORACLE: استطلاع → تأمين نُذُر الاتصال الثلاثة → إسكات التشويش
## → تحييد دورية ORACLE → اكتمال قناة التواصل.

const RELAY_SCRIPT := preload("res://scripts/buildings/rts_comm_relay.gd")
const JAMMER_SCRIPT := preload("res://scripts/buildings/rts_signal_interference.gd")
const MISSION_DATA_RES := preload("res://data/missions/mission_03_first_contact_data.tres")

const STAGE_ID: String = "mission_03_first_contact"
const NEXT_STAGE_SCENE: String = "res://scenes/battlefield/mission_04_core_factory.tscn"
const PREV_STAGE_SCENE: String = "res://scenes/battlefield/mission_02_lost_signal.tscn"

var relay_alpha: Node2D = null
var relay_beta: Node2D = null
var recon_unit: CharacterBody2D = null

var _oracle_units: Array[Node2D] = []
var _oracle_neutralized: int = 0

var obj1_recon_deployed: bool = false
var obj2_central_hub_secured: bool = false
var obj3_cor_node_secured: bool = false
var obj4_official_channel: bool = false
var obj5_jammer_silenced: bool = false
var obj6_oracle_patrol_neutralized: bool = false


func _get_mission_data() -> Resource:
	return MISSION_DATA_RES


func _get_mission_config() -> Dictionary:
	return {
		"stage_id": STAGE_ID,
		"hud_name": "Mission03HUD",
		"arena_plate_path": "res://assets/environment/terrain/arena_oracle_signal_sanctum.png",
		"arena_plate_is_diamond": true,
		"arena_rim_color": Color("#B388FF"),
		"panel_bg_color": Color(0.05, 0.04, 0.14, 0.76),
		"panel_border_color": Color(0.70, 0.53, 1.0, 0.7),
		"title_color": Color("#C4B5FD"),
		"initial_res_text": "⚡ ENERGY: 0 / 120   |   🔩 ALLOYS: 480",
		"prev_scene": PREV_STAGE_SCENE,
		"back_btn_name": "BackMission02Button",
		"back_btn_text": "◀ المرحلة 2",
		"next_scene": NEXT_STAGE_SCENE,
		"next_btn_name": "NextStageCoreFactoryButton",
		"next_btn_text": "🏭 المرحلة 4: THE CORE FACTORY ▶",
		"hero_spawn_cell": Vector2i(4, 5),
		"default_bg_id": "oracle_signal_sanctum",
		"protocol_faction": "oracle",
		"audio_track": 1,
		"start_credits": 800,
		"obj_panel_size": Vector2(278.0, 170.0),
		"objectives_header": "أهداف FIRST CONTACT (Tab للإخفاء)",
		"pause_title": "المهمة 3: FIRST CONTACT",
		"debrief_par_time": 320.0,
		"quick_unit_res": UNIT_RECON_RES,
		"quick_unit_sprite": SPRITE_RECON,
		"quick_unit_btn_text": "🛸 إنتاج Recon (60 🔩)",
		"victory_panel_name": "FirstContactVictoryPanel",
		"victory_half_size": Vector2(290.0, 150.0),
		"victory_title": "✅ MISSION COMPLETE — FIRST CONTACT",
		"victory_desc": "أُقيمت أول قناة تواصل رسمية بين DEUS و ORACLE.\nتم فتح نظام ORACLE للتحالف المستقبلي.\nالمرحلة التالية: المهمة 4 — THE CORE FACTORY.",
		"victory_next_btn_name": "VictoryNextCoreFactoryButton",
		"victory_next_btn_text": "▶ الانتقال إلى المهمة 4: THE CORE FACTORY",
		"victory_btn_width": 360.0,
	}


func _build_objective_specs() -> Array[Dictionary]:
	return [
		{"label": "1. إرسال وحدة Recon إلى وادٍ ORACLE", "done": false, "key": "recon"},
		{"label": "2. تأمين نُذُر الاتصال المركزية", "done": false, "key": "hub"},
		{"label": "3. تأمين نُذُر الاتصال الطرفية", "done": false, "key": "cor"},
		{"label": "4. تحييد التشويش وفتح القناة الرسمية", "done": false, "key": "channel"},
		{"label": "5. تحييد دورية ORACLE الراكدة", "done": false, "key": "patrol"},
		{"label": "6. إعلان FIRST CONTACT مع ORACLE", "done": false, "key": "contact"},
	]


func _spawn_mission_entities() -> void:
	var hq_cell: Vector2i = MISSION_DATA_RES.get("deus_hq_cell")
	var squad: Array[CharacterBody2D] = _spawn_starter_deus_squad(hq_cell, "Fc")
	recon_unit = squad[0]

	var alpha_cell: Vector2i = MISSION_DATA_RES.get("relay_alpha_cell")
	var beta_cell: Vector2i = MISSION_DATA_RES.get("relay_beta_cell")
	var jammer_cell: Vector2i = MISSION_DATA_RES.get("jammer_cell")

	relay_alpha = RELAY_SCRIPT.new() as Node2D
	relay_alpha.name = "OracleRelayAlpha"
	relay_alpha.set("relay_id", "relay_alpha")
	relay_alpha.set("display_name_ar", "نُذُر الاتصال المركزية")
	relay_alpha.set("grid_cell", alpha_cell)
	relay_alpha.position = iso_map.call("cell_to_world", alpha_cell)
	relay_alpha.connect("relay_discovered", _on_relay_discovered)
	relay_alpha.connect("relay_secured", _on_relay_secured)
	relay_alpha.connect("relay_activated", _on_relay_activated)
	buildings_layer.add_child(relay_alpha)

	signal_jammer = JAMMER_SCRIPT.new() as CharacterBody2D
	signal_jammer.name = "OracleJammerCore"
	signal_jammer.set("grid_cell", jammer_cell)
	signal_jammer.position = iso_map.call("cell_to_world", jammer_cell)
	signal_jammer.connect("jammer_disabled", _on_jammer_disabled)
	units_layer.add_child(signal_jammer)

	relay_beta = RELAY_SCRIPT.new() as Node2D
	relay_beta.name = "OracleRelayBeta"
	relay_beta.set("relay_id", "relay_beta")
	relay_beta.set("display_name_ar", "نُذُر الاتصال الطرفية")
	relay_beta.set("grid_cell", beta_cell)
	relay_beta.set("blocked_by_jammer", signal_jammer)
	relay_beta.position = iso_map.call("cell_to_world", beta_cell)
	relay_beta.connect("relay_discovered", _on_relay_discovered)
	relay_beta.connect("relay_secured", _on_relay_secured)
	relay_beta.connect("relay_activated", _on_relay_activated)
	buildings_layer.add_child(relay_beta)

	# حراس ORACLE الأصليون من كتالوج ORACLE
	var guard_specs: Array[Dictionary] = [
		{
			"cell": alpha_cell + Vector2i(1, 1), "res": UNIT_ORACLE_TROOPER_RES,
			"sprite": SPRITE_ORACLE_TROOPER, "scale": 0.125, "off_y": - 22.0, "name": "ORACLE_Guard_01",
		},
		{
			"cell": beta_cell + Vector2i(-1, 1), "res": UNIT_ORACLE_CHAMPION_RES,
			"sprite": SPRITE_ORACLE_CHAMPION, "scale": 0.145, "off_y": - 24.0, "name": "ORACLE_Seer_02",
		},
		{
			"cell": jammer_cell + Vector2i(-1, 1), "res": UNIT_ORACLE_VEHICLE_RES,
			"sprite": SPRITE_ORACLE_VEHICLE, "scale": 0.17, "off_y": - 12.0, "name": "ORACLE_Carrier_03",
		},
	]
	for gs: Dictionary in guard_specs:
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
		g.connect("standby_changed", _on_oracle_standby_changed)
		_oracle_units.append(g)


func _register_offscreen_markers() -> void:
	if relay_alpha != null:
		offscreen_indicators.call("set_objective_marker", "relay_alpha", relay_alpha, "نُذُر مركزية", Color("#FDE047"), "📡", 1)
	if relay_beta != null:
		offscreen_indicators.call("set_objective_marker", "relay_beta", relay_beta, "نُذُر طرفية", Color("#FDE047"), "📡", 1)
	if signal_jammer != null:
		offscreen_indicators.call("set_objective_marker", "signal_jammer", signal_jammer, "تشويش كمّي", Color("#EF4444"), "⚠", 2)
	offscreen_indicators.call("track_node_group", "oracle_patrol", _oracle_units, "دورية ORACLE", Color("#B388FF"), "⚔", 2)


func _append_extra_vision_sources(sources: Array[Dictionary]) -> void:
	for rel: Node2D in [relay_alpha, relay_beta]:
		if rel != null and is_instance_valid(rel) and bool(rel.call("is_relay_active")):
			sources.append({"cell": rel.get("grid_cell"), "radius": int(rel.get("vision_radius_cells"))})


func _get_fog_tracked_enemies() -> Array[Node2D]:
	return _oracle_units


func _on_mission_tick(delta: float, deus_active: Array[Node2D]) -> void:
	if not obj1_recon_deployed and recon_unit != null and is_instance_valid(recon_unit) and relay_alpha != null:
		var hq_pos: Vector2 = iso_map.call("cell_to_world", MISSION_DATA_RES.get("deus_hq_cell"))
		if recon_unit.global_position.distance_to(hq_pos) > 190.0 or recon_unit.global_position.distance_to(relay_alpha.global_position) <= 340.0:
			obj1_recon_deployed = true
			_mark_objective("recon")
			_on_status_message("تم إرسال وحدة الاستطلاع إلى وادٍ ORACLE الصامت.")
			_refresh_objectives_ui()

	if relay_alpha != null:
		relay_alpha.call("evaluate_step", delta, deus_active, _oracle_units)
	if relay_beta != null:
		relay_beta.call("evaluate_step", delta, deus_active, _oracle_units)


func _on_relay_discovered(_rel: Node2D, r_id: String) -> void:
	if r_id == "relay_alpha" and not obj2_central_hub_secured:
		obj1_recon_deployed = true
		_mark_objective("recon")
		_play_voice(VOICE_SOLVED_PATH)
		_on_status_message("تم اكتشاف مركز الاتصال الأصلي لـ ORACLE — أمّن المنطقة من الحراس.")
	elif r_id == "relay_beta" and not obj3_cor_node_secured:
		_play_voice(VOICE_SOLVED_PATH)
		_on_status_message("تم رصد نُذُر الاتصال الطرفية تحت تشويش كمّي قوي!")
	_refresh_objectives_ui()


func _on_relay_secured(_rel: Node2D, r_id: String) -> void:
	if r_id == "relay_alpha" and not obj2_central_hub_secured:
		obj2_central_hub_secured = true
		_mark_objective("hub")
		_on_status_message("تم تأمين نُذُر الاتصال المركزية — أبقِ وحدة DEUS قريبة لتفعيلها.")
	elif r_id == "relay_beta":
		_on_status_message("تم تأمين محيط نُذُر الاتصال الطرفية — أعد تشغيلها.")
	_refresh_objectives_ui()


func _on_relay_activated(_rel: Node2D, r_id: String) -> void:
	_play_voice(VOICE_ONLINE_PATH)
	if r_id == "relay_alpha":
		_on_status_message("نُذُر الاتصال المركزية جاهزة — فك التشويش لتفعيل القناة الرسمية.")
	elif r_id == "relay_beta" and not obj3_cor_node_secured:
		obj3_cor_node_secured = true
		_mark_objective("cor")
		_on_status_message("نُذُر الاتصال الطرفية تفاعلية — اكتملت بنية التواصل.")
	_update_fog_and_visibility()
	_refresh_objectives_ui()


func _on_jammer_disabled(_jammer: Node2D) -> void:
	if not obj5_jammer_silenced:
		obj5_jammer_silenced = true
		_mark_objective("channel")
		_play_voice(VOICE_SOLVED_PATH)
		_on_status_message("تم تحييد التشويش الكمّي — قناة ORACLE الرسمية مفتوحة!")
		_refresh_objectives_ui()


func _on_oracle_standby_changed(_u: Node2D, _is_standby: bool) -> void:
	_oracle_neutralized = _count_neutralized_oracle()
	if not obj6_oracle_patrol_neutralized and _oracle_neutralized >= _oracle_units.size():
		obj6_oracle_patrol_neutralized = true
		_mark_objective("patrol")
		_play_voice(VOICE_SOLVED_PATH)
		_on_status_message("تم تحييد دورية ORACLE بالكامل — أكمل تأمين النُذُر.")
		_refresh_objectives_ui()


func _count_neutralized_oracle() -> int:
	var c: int = 0
	for e: Node2D in _oracle_units:
		if not is_instance_valid(e) or bool(e.get("is_in_standby")):
			c += 1
	return c


func _check_mission_victory() -> void:
	if is_mission_complete:
		return
	if not (obj2_central_hub_secured and obj3_cor_node_secured and obj5_jammer_silenced and obj6_oracle_patrol_neutralized):
		return
	obj4_official_channel = true
	_mark_objective("contact")
	_complete_mission(STAGE_ID, ["oracle"], "🏆 FIRST CONTACT مكتمل — ORACLE أصبح على خط الاتصال الرسمي!")


func _on_building_placed(building: Node2D, building_id: String, _cell: Vector2i) -> void:
	super._on_building_placed(building, building_id, _cell)
	if building_id == "deus_unit_factory":
		_on_status_message("🏭 تم بناء مصنع الوحدات — انقر مرتين عليه للإنتاج.")
