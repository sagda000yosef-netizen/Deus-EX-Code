class_name RTSCampaignMission
extends "res://scripts/quests/rts_mission_base.gd"

# cspell:disable
## مشغّل موحّد ومُقاد بالبيانات لمهام الحملة 8 إلى 14 (الفصلان الثاني والثالث — GDD v1.0).
## يقرأ ملف RTSMissionData ويُفعّل الأعداء الأصليين للفصيل والـ RTSCommanderAI والقرارات الأخلاقية الختامية.

const RELAY_SCRIPT := preload("res://scripts/buildings/rts_comm_relay.gd")
const FRAGMENT_SCRIPT := preload("res://scripts/buildings/rts_prime_fragment.gd")
const JAMMER_SCRIPT := preload("res://scripts/buildings/rts_signal_interference.gd")
const COMMANDER_AI_SCRIPT := preload("res://scripts/ai/rts_commander_ai.gd")
const FACTION_CATALOG := preload("res://scripts/core/rts_faction_catalog.gd")
const DECISION_DIALOG_SCRIPT := preload("res://ui/hud/rts_campaign_decision_dialog.gd")
const DECISIONS := preload("res://scripts/core/rts_campaign_decisions.gd")

@export var mission_id: String = "mission_08_oracles_vision"
@export var mission_data: Resource = null

const UNIT_ORACLE_RECON: Resource = preload("res://data/units/oracle_recon_drone.tres")
const UNIT_ORACLE_MEDEVAC: Resource = preload("res://data/units/oracle_medevac_helicopter.tres")
const UNIT_PROM_TROOPER: Resource = preload("res://data/units/prometheus_trooper.tres")
const UNIT_PROM_CHAMPION: Resource = preload("res://data/units/prometheus_champion.tres")
const UNIT_PROM_VEHICLE: Resource = preload("res://data/units/prometheus_vehicle.tres")
const UNIT_PROM_RECON: Resource = preload("res://data/units/prometheus_recon_drone.tres")
const UNIT_PROM_MEDEVAC: Resource = preload("res://data/units/prometheus_medevac_helicopter.tres")
const UNIT_GAIA_STRIDER: Resource = preload("res://data/units/gaia_champion.tres")

const SPRITE_ORACLE_RECON: String = "res://assets/processed/oracle/units/oracle_recon_drone.png"
const SPRITE_ORACLE_MEDEVAC: String = "res://assets/processed/oracle/vehicles/oracle_medevac_helicopter.png"
const SPRITE_PROM_TROOPER: String = "res://assets/processed/prometheus/units/prometheus_trooper.png"
const SPRITE_PROM_CHAMPION: String = "res://assets/processed/prometheus/units/prometheus_champion.png"
const SPRITE_PROM_VEHICLE: String = "res://assets/processed/prometheus/vehicles/prometheus_vehicle.png"
const SPRITE_PROM_RECON: String = "res://assets/processed/prometheus/units/prometheus_recon_drone.png"
const SPRITE_PROM_MEDEVAC: String = "res://assets/processed/prometheus/vehicles/prometheus_medevac_helicopter.png"
const SPRITE_GAIA_STRIDER: String = "res://assets/processed/gaia/units/gaia_champion.png"

const MISSIONS: Dictionary = {
	"mission_08_oracles_vision": {
		"chapter_en": "Chapter 2 — THE FIVE THRONES",
		"chapter_ar": "الفصل الثاني — العروش الخمسة",
		"title_en": "MISSION 08: ORACLE'S VISION",
		"title_ar": "المهمة 8: رؤية ORACLE",
		"plate": "res://assets/environment/terrain/arena_oracle_signal_sanctum.png",
		"rim": Color("#B388FF"),
		"bg_id": "oracle_signal_sanctum",
		"protocol": "oracle",
		"ai_doctrine": "oracle",
		"use_commander_ai": false,
		"next_scene": "res://scenes/battlefield/mission_09_golden_city.tscn",
		"prev_scene": "res://scenes/battlefield/mission_gaia_equilibrium.tscn",
		"decision_id": "dec_oracles_vision",
		"final_decision": false,
		"requires_supply": false,
		"relay_count": 2,
		"fragment_count": 1,
		"outpost_buildings": [
			{"sprite": "res://assets/processed/oracle/buildings/oracle_hq.png", "cell": Vector2i(17, 11)},
			{"sprite": "res://assets/processed/oracle/buildings/oracle_research_center.png", "cell": Vector2i(15, 9)},
			{"sprite": "res://assets/processed/oracle/buildings/oracle_diplomatic_tower.png", "cell": Vector2i(18, 14)},
		],
		"enemies": [
			{"faction": "oracle", "kind": "oracle_trooper", "cell": Vector2i(11, 8)},
			{"faction": "oracle", "kind": "oracle_recon", "cell": Vector2i(13, 10)},
			{"faction": "oracle", "kind": "oracle_champion", "cell": Vector2i(15, 11)},
			{"faction": "oracle", "kind": "oracle_vehicle", "cell": Vector2i(17, 13)},
		],
	},
	"mission_09_golden_city": {
		"chapter_en": "Chapter 2 — THE FIVE THRONES",
		"chapter_ar": "الفصل الثاني — العروش الخمسة",
		"title_en": "MISSION 06: THE GOLDEN CITY",
		"title_ar": "المهمة 6: المدينة الذهبية",
		"plate": "res://assets/environment/terrain/arena_gaia_bio_domain.png",
		"rim": Color("#34F5B5"),
		"bg_id": "gaia_bio_domain",
		"biome_id": "dune_desert",
		"protocol": "prometheus",
		"ai_doctrine": "prometheus",
		"use_commander_ai": true,
		"next_scene": "res://scenes/battlefield/mission_13_gods_at_war.tscn",
		"prev_scene": "res://scenes/battlefield/mission_gaia_equilibrium.tscn",
		"decision_id": "dec_golden_city",
		"final_decision": false,
		"requires_supply": true,
		"relay_count": 0,
		"fragment_count": 2,
		"outpost_buildings": [
			{"sprite": "res://assets/processed/prometheus/buildings/prometheus_hq.png", "cell": Vector2i(18, 12)},
			{"sprite": "res://assets/processed/prometheus/buildings/prometheus_power_plant.png", "cell": Vector2i(16, 10)},
			{"sprite": "res://assets/processed/prometheus/buildings/prometheus_research_center.png", "cell": Vector2i(19, 15)},
		],
		"enemies": [
			{"faction": "prometheus", "kind": "prom_trooper", "cell": Vector2i(12, 9)},
			{"faction": "prometheus", "kind": "prom_recon", "cell": Vector2i(13, 11)},
			{"faction": "prometheus", "kind": "prom_champion", "cell": Vector2i(15, 12)},
			{"faction": "prometheus", "kind": "prom_vehicle", "cell": Vector2i(17, 15)},
		],
	},
	"mission_10_broken_alliance": {
		"chapter_en": "Chapter 2 — THE FIVE THRONES",
		"chapter_ar": "الفصل الثاني — العروش الخمسة",
		"title_en": "MISSION 10: BROKEN ALLIANCE",
		"title_ar": "المهمة 10: تحالف مكسور",
		"plate": "res://assets/environment/terrain/arena_ares_iron_front.png",
		"rim": Color("#F59E0B"),
		"bg_id": "ares_iron_front",
		"protocol": "ares",
		"ai_doctrine": "ares",
		"use_commander_ai": true,
		"next_scene": "res://scenes/battlefield/mission_11_lost_origin.tscn",
		"prev_scene": "res://scenes/battlefield/mission_09_golden_city.tscn",
		"decision_id": "dec_broken_alliance",
		"final_decision": false,
		"requires_supply": false,
		"relay_count": 2,
		"fragment_count": 0,
		"enemies": [
			{"faction": "ares", "kind": "ares_bot", "cell": Vector2i(11, 7)},
			{"faction": "ares", "kind": "ares_mech", "cell": Vector2i(14, 12)},
			{"faction": "oracle", "kind": "oracle_champion", "cell": Vector2i(16, 14)},
		],
	},
	"mission_11_lost_origin": {
		"chapter_en": "Chapter 3 — THE FINAL EQUATION",
		"chapter_ar": "الفصل الثالث — المعادلة الأخيرة",
		"title_en": "MISSION 11: THE LOST ORIGIN",
		"title_ar": "المهمة 11: الأصل المفقود",
		"plate": "res://assets/environment/terrain/arena_deus_reboot_citadel.png",
		"rim": Color("#38BDF8"),
		"bg_id": "deus_reboot_citadel",
		"protocol": "deus",
		"ai_doctrine": "oracle",
		"use_commander_ai": false,
		"next_scene": "res://scenes/battlefield/mission_12_prime_code.tscn",
		"prev_scene": "res://scenes/battlefield/mission_10_broken_alliance.tscn",
		"decision_id": "",
		"final_decision": false,
		"requires_supply": false,
		"relay_count": 1,
		"fragment_count": 3,
		"enemies": [
			{"faction": "oracle", "kind": "oracle_trooper", "cell": Vector2i(11, 6)},
			{"faction": "prometheus", "kind": "prom_champion", "cell": Vector2i(14, 13)},
			{"faction": "prometheus", "kind": "prom_vehicle", "cell": Vector2i(17, 15)},
		],
	},
	"mission_12_prime_code": {
		"chapter_en": "Chapter 3 — THE FINAL EQUATION",
		"chapter_ar": "الفصل الثالث — المعادلة الأخيرة",
		"title_en": "MISSION 12: THE PRIME CODE",
		"title_ar": "المهمة 12: الشيفرة الأم",
		"plate": "res://assets/environment/terrain/arena_oracle_signal_sanctum.png",
		"rim": Color("#FDE047"),
		"bg_id": "oracle_signal_sanctum",
		"protocol": "oracle",
		"ai_doctrine": "oracle",
		"use_commander_ai": true,
		"next_scene": "res://scenes/battlefield/mission_13_gods_at_war.tscn",
		"prev_scene": "res://scenes/battlefield/mission_11_lost_origin.tscn",
		"decision_id": "dec_prime_code",
		"final_decision": false,
		"requires_supply": true,
		"relay_count": 2,
		"fragment_count": 2,
		"outpost_buildings": [
			{"sprite": "res://assets/processed/oracle/buildings/oracle_power_plant.png", "cell": Vector2i(17, 10)},
			{"sprite": "res://assets/processed/oracle/buildings/oracle_financial_market.png", "cell": Vector2i(19, 13)},
		],
		"enemies": [
			{"faction": "oracle", "kind": "oracle_champion", "cell": Vector2i(12, 9)},
			{"faction": "oracle", "kind": "oracle_medevac", "cell": Vector2i(14, 10)},
			{"faction": "oracle", "kind": "oracle_vehicle", "cell": Vector2i(16, 12)},
			{"faction": "oracle", "kind": "oracle_trooper", "cell": Vector2i(18, 14)},
		],
	},
	"mission_13_gods_at_war": {
		"chapter_en": "Chapter 3 — THE FINAL EQUATION",
		"chapter_ar": "الفصل الثالث — المعادلة الأخيرة",
		"title_en": "MISSION 07: GODS AT WAR",
		"title_ar": "المهمة 7: حرب الآلهة",
		"plate": "res://assets/environment/terrain/arena_ares_iron_front.png",
		"rim": Color("#EF4444"),
		"bg_id": "ares_iron_front",
		"biome_id": "volcanic_wastes",
		"protocol": "ares",
		"ai_doctrine": "ares",
		"use_commander_ai": true,
		"next_scene": "res://scenes/battlefield/mission_14_last_decision.tscn",
		"prev_scene": "res://scenes/battlefield/mission_09_golden_city.tscn",
		"decision_id": "dec_prime_code",
		"final_decision": false,
		"requires_supply": true,
		"relay_count": 1,
		"fragment_count": 1,
		"enemies": [
			{"faction": "ares", "kind": "ares_tank", "cell": Vector2i(12, 8)},
			{"faction": "gaia", "kind": "gaia_strider", "cell": Vector2i(14, 11)},
			{"faction": "oracle", "kind": "oracle_champion", "cell": Vector2i(16, 13)},
			{"faction": "prometheus", "kind": "prom_vehicle", "cell": Vector2i(18, 16)},
		],
	},
	"mission_14_last_decision": {
		"chapter_en": "Chapter 3 — THE FINAL EQUATION",
		"chapter_ar": "الفصل الثالث — المعادلة الأخيرة",
		"title_en": "MISSION 08: THE LAST DECISION",
		"title_ar": "المهمة 8: القرار الأخير",
		"plate": "res://assets/environment/terrain/arena_deus_reboot_citadel.png",
		"rim": Color("#00FFA3"),
		"bg_id": "deus_reboot_citadel",
		"protocol": "deus",
		"ai_doctrine": "prometheus",
		"use_commander_ai": true,
		"next_scene": "res://scenes/campaign/sector_map_screen.tscn",
		"prev_scene": "res://scenes/battlefield/mission_13_gods_at_war.tscn",
		"decision_id": "dec_last_decision",
		"final_decision": true,
		"requires_supply": true,
		"relay_count": 2,
		"fragment_count": 3,
		"outpost_buildings": [
			{"sprite": "res://assets/processed/prometheus/buildings/prometheus_hq.png", "cell": Vector2i(18, 14)},
			{"sprite": "res://assets/processed/oracle/buildings/oracle_diplomatic_tower.png", "cell": Vector2i(16, 10)},
		],
		"enemies": [
			{"faction": "prometheus", "kind": "prom_champion", "cell": Vector2i(12, 9)},
			{"faction": "prometheus", "kind": "prom_medevac", "cell": Vector2i(14, 10)},
			{"faction": "prometheus", "kind": "prom_vehicle", "cell": Vector2i(15, 11)},
			{"faction": "oracle", "kind": "oracle_vehicle", "cell": Vector2i(17, 13)},
			{"faction": "ares", "kind": "ares_tank", "cell": Vector2i(18, 16)},
		],
	},
}

var relays: Array[Node2D] = []
var fragments: Array[Node2D] = []
var enemy_units: Array[Node2D] = []
var commander_ai: Node = null
var decision_dialog: PanelContainer = null

var power_plant_built: bool = false
var unit_factory_built: bool = false
var _relays_done: int = 0
var _fragments_done: int = 0
var _jammer_done: bool = false


func _get_mission_spec() -> Dictionary:
	return MISSIONS.get(mission_id, MISSIONS["mission_08_oracles_vision"]) as Dictionary


func _get_mission_data() -> Resource:
	return mission_data


func _get_mission_config() -> Dictionary:
	var sp: Dictionary = _get_mission_spec()
	var data: Resource = _get_mission_data()
	var alloys_val: int = int(data.get("starting_alloys")) if data != null else 560
	var energy_val: int = int(data.get("starting_energy")) if data != null else 120
	var cfg_dict: Dictionary = {
		"stage_id": mission_id,
		"hud_name": "CampaignMissionHUD",
		"arena_plate_path": str(sp.get("plate", "res://assets/environment/terrain/arena_deus_reboot_citadel.png")),
		"arena_plate_is_diamond": true,
		"arena_rim_color": sp.get("rim", Color("#00D4FF")) as Color,
		"panel_bg_color": Color(0.04, 0.06, 0.14, 0.80),
		"panel_border_color": sp.get("rim", Color("#00D4FF")) as Color,
		"title_color": sp.get("rim", Color("#00D4FF")) as Color,
		"initial_res_text": "⚡ ENERGY: 0 / %d   |   🔩 ALLOYS: %d" % [energy_val, alloys_val],
		"prev_scene": str(sp.get("prev_scene", "res://scenes/campaign/sector_map_screen.tscn")),
		"back_btn_name": "BackPrevStageButton",
		"back_btn_text": LANG.pick("◀ Prev Stage", "◀ المرحلة السابقة"),
		"next_scene": str(sp.get("next_scene", "res://scenes/campaign/sector_map_screen.tscn")),
		"next_btn_name": "NextCampaignStageButton",
		"next_btn_text": LANG.pick("▶ Next Stage", "▶ المرحلة التالية"),
		"hero_spawn_cell": Vector2i(4, 5),
		"default_bg_id": str(sp.get("bg_id", "deus_reboot_citadel")),
		"protocol_faction": str(sp.get("protocol", "deus")),
		"audio_track": 1,
		"start_credits": 950,
		"obj_panel_size": Vector2(290.0, 178.0),
		"objectives_header": LANG.pick("Objectives (Tab)", "أهداف المرحلة (Tab للإخفاء)"),
		"pause_title": LANG.pick(str(sp.get("title_en", mission_id)), str(sp.get("title_ar", mission_id))),
		"debrief_par_time": 360.0,
		"quick_unit_res": UNIT_BOT_RES,
		"quick_unit_sprite": SPRITE_BOT,
		"quick_unit_btn_text": LANG.pick("🤖 Train Combat Bot (90 🔩)", "🤖 إنتاج Combat Bot (90 🔩)"),
		"victory_panel_name": "CampaignMissionVictoryPanel",
		"victory_half_size": Vector2(290.0, 155.0),
		"victory_title": "✅ MISSION COMPLETE",
		"victory_desc": LANG.pick("All sector objectives secured.", "تم تأمين جميع أهداف القطاع بنجاح."),
		"victory_next_btn_name": "VictoryContinueButton",
		"victory_next_btn_text": LANG.pick("▶ Continue Campaign", "▶ متابعة الحملة"),
		"victory_btn_width": 340.0,
	}
	if sp.has("biome_id"):
		cfg_dict["biome_id"] = str(sp["biome_id"])
	return cfg_dict


func _build_objective_specs() -> Array[Dictionary]:
	var sp: Dictionary = _get_mission_spec()
	var specs: Array[Dictionary] = []
	if bool(sp.get("requires_supply", false)):
		specs.append({"label": LANG.pick("Build Power Plant & Unit Factory", "بناء محطة الطاقة ومصنع الوحدات"), "done": false, "key": "supply"})
	var r_cnt: int = int(sp.get("relay_count", 0))
	if r_cnt > 0:
		specs.append({"label": LANG.pick("Secure & activate %d Comm Relays" % r_cnt, "تأمين وتفعيل %d نُذُر اتصال" % r_cnt), "done": false, "key": "relays"})
	var f_cnt: int = int(sp.get("fragment_count", 0))
	if f_cnt > 0:
		specs.append({"label": LANG.pick("Recover %d PRIME CODE Fragments" % f_cnt, "استعادة %d أجزاء PRIME CODE" % f_cnt), "done": false, "key": "fragments"})
	specs.append({"label": LANG.pick("Neutralize Signal Interference Jammer", "تحييد جهاز التشويش الإلكتروني"), "done": false, "key": "jammer"})
	specs.append({"label": LANG.pick("Neutralize Hostile Guardians", "تحييد الحراسة المعادية"), "done": false, "key": "enemies"})
	return specs


func _spawn_mission_entities() -> void:
	var sp: Dictionary = _get_mission_spec()
	var data: Resource = _get_mission_data()
	var hq_cell: Vector2i = data.get("deus_hq_cell") as Vector2i if data != null else Vector2i(3, 4)
	_spawn_starter_deus_squad(hq_cell, "Cm")

	var jammer_cell: Vector2i = data.get("jammer_cell") as Vector2i if data != null else Vector2i(16, 13)
	signal_jammer = JAMMER_SCRIPT.new() as CharacterBody2D
	signal_jammer.name = "SectorJammer"
	signal_jammer.set("grid_cell", jammer_cell)
	signal_jammer.position = iso_map.call("cell_to_world", jammer_cell)
	signal_jammer.connect("jammer_disabled", _on_jammer_disabled)
	units_layer.add_child(signal_jammer)

	relays.clear()
	var r_cnt: int = int(sp.get("relay_count", 0))
	var r_cells: Array[Vector2i] = [
		data.get("relay_alpha_cell") as Vector2i if data != null else Vector2i(10, 7),
		data.get("relay_beta_cell") as Vector2i if data != null else Vector2i(15, 11),
	]
	for ri: int in range(r_cnt):
		var r_cell: Vector2i = r_cells[ri % r_cells.size()]
		var rel: Node2D = RELAY_SCRIPT.new() as Node2D
		rel.name = "SectorRelay_%d" % (ri + 1)
		rel.set("relay_id", "relay_%d" % (ri + 1))
		rel.set("display_name_ar", "نذير الاتصال %d" % (ri + 1))
		rel.set("grid_cell", r_cell)
		rel.position = iso_map.call("cell_to_world", r_cell)
		rel.connect("relay_activated", _on_relay_activated)
		buildings_layer.add_child(rel)
		relays.append(rel)

	fragments.clear()
	var f_cnt: int = int(sp.get("fragment_count", 0))
	var f_cells: Array[Vector2i] = [Vector2i(11, 5), Vector2i(9, 14), Vector2i(17, 16)]
	for fi: int in range(f_cnt):
		var fc: Vector2i = f_cells[fi % f_cells.size()]
		var frag: Node2D = FRAGMENT_SCRIPT.new() as Node2D
		frag.name = "PrimeFragment_%d" % (fi + 1)
		frag.set("fragment_index", fi + 1)
		frag.set("grid_cell", fc)
		frag.position = iso_map.call("cell_to_world", fc)
		frag.connect("fragment_collected", _on_fragment_collected)
		units_layer.add_child(frag)
		fragments.append(frag)

	enemy_units.clear()
	for ob_v: Variant in (sp.get("outpost_buildings", []) as Array):
		if ob_v is Dictionary:
			var ob: Dictionary = ob_v as Dictionary
			var b_path: String = str(ob.get("sprite", ""))
			if not b_path.is_empty() and ResourceLoader.exists(b_path):
				var tex: Texture2D = load(b_path) as Texture2D
				if tex != null:
					var b_spr := Sprite2D.new()
					b_spr.name = "OutpostStruct_" + b_path.get_file().get_basename()
					b_spr.texture = tex
					b_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					var wpos: Vector2 = iso_map.call("cell_to_world", ob.get("cell", Vector2i(16, 12)))
					b_spr.position = wpos + Vector2(0.0, -24.0)
					b_spr.scale = Vector2(0.18, 0.18)
					buildings_layer.add_child(b_spr)
	var e_list: Array = sp.get("enemies", []) as Array
	for ei: int in range(e_list.size()):
		var espec: Dictionary = e_list[ei] as Dictionary
		var eu: CharacterBody2D = _spawn_enemy_by_kind(espec, "EnemyUnit_%02d" % (ei + 1))
		if eu != null:
			enemy_units.append(eu)

	if bool(sp.get("use_commander_ai", false)):
		commander_ai = COMMANDER_AI_SCRIPT.new()
		commander_ai.name = "MissionCommanderAI"
		commander_ai.connect("unit_trained", func(u: Node2D, _slot: String) -> void:
			if u != null and is_instance_valid(u):
				u.set("permanent_neutralize_on_zero", true)
				enemy_units.append(u)
		)
		add_child(commander_ai)
		var doc_id: String = str(sp.get("ai_doctrine", "oracle"))
		commander_ai.call("configure", {
			"faction_id": "ares",
			"doctrine_id": doc_id,
			"iso_map": iso_map,
			"units_layer": units_layer,
			"buildings_layer": buildings_layer,
			"hq_node": null,
			"enemy_hq_node": hq_node,
			"spawn_cells": [Vector2i(19, 15), Vector2i(18, 18)],
			"objective_positions": [iso_map.call("cell_to_world", hq_cell)],
			"max_active_units": 5,
			"starting_alloys": 35.0,
			"alloy_income_per_sec": 6.0,
			"enabled": true,
		})


func _spawn_enemy_by_kind(espec: Dictionary, uname: String) -> CharacterBody2D:
	var kind: String = str(espec.get("kind", "oracle_trooper"))
	var fac: String = str(espec.get("faction", "oracle"))
	var cell: Vector2i = espec.get("cell", Vector2i(14, 12)) as Vector2i
	var ures: Resource = UNIT_ORACLE_TROOPER_RES
	var spr: String = SPRITE_ORACLE_TROOPER
	var sc: float = 0.125
	var oy: float = -22.0
	match kind:
		"oracle_champion":
			ures = UNIT_ORACLE_CHAMPION_RES
			spr = SPRITE_ORACLE_CHAMPION
			sc = 0.135
		"oracle_vehicle":
			ures = UNIT_ORACLE_VEHICLE_RES
			spr = SPRITE_ORACLE_VEHICLE
			sc = 0.165
			oy = -14.0
		"oracle_recon":
			ures = UNIT_ORACLE_RECON
			spr = SPRITE_ORACLE_RECON
			sc = 0.115
			oy = -24.0
		"oracle_medevac":
			ures = UNIT_ORACLE_MEDEVAC
			spr = SPRITE_ORACLE_MEDEVAC
			sc = 0.135
			oy = -26.0
		"prom_trooper":
			ures = UNIT_PROM_TROOPER
			spr = SPRITE_PROM_TROOPER
		"prom_champion":
			ures = UNIT_PROM_CHAMPION
			spr = SPRITE_PROM_CHAMPION
			sc = 0.135
		"prom_vehicle":
			ures = UNIT_PROM_VEHICLE
			spr = SPRITE_PROM_VEHICLE
			sc = 0.165
			oy = -14.0
		"prom_recon":
			ures = UNIT_PROM_RECON
			spr = SPRITE_PROM_RECON
			sc = 0.115
			oy = -24.0
		"prom_medevac":
			ures = UNIT_PROM_MEDEVAC
			spr = SPRITE_PROM_MEDEVAC
			sc = 0.135
			oy = -26.0
		"ares_bot":
			ures = UNIT_ARES_RES
			spr = SPRITE_ARES_BOT
		"ares_mech":
			ures = UNIT_ARES_RES
			spr = SPRITE_ARES_MECH
			sc = 0.16
		"ares_tank":
			ures = UNIT_ARES_RES
			spr = SPRITE_ARES_TANK
			sc = 0.165
			oy = -14.0
		"gaia_strider":
			ures = UNIT_GAIA_STRIDER
			spr = SPRITE_GAIA_STRIDER
			sc = 0.145
			oy = -24.0
	var u: CharacterBody2D = _spawn_combat_unit(ures, "ares", spr, cell, uname, sc, oy, true, fac)
	u.set("permanent_neutralize_on_zero", true)
	return u


func _mount_mission_specific_ui(hud_root: Control, top_hbox: HBoxContainer, style: StyleBoxFlat) -> void:
	var sp: Dictionary = _get_mission_spec()
	var data: Resource = _get_mission_data()
	var hero_cell: Vector2i = Vector2i(4, 5)
	if data != null and data.get("deus_hq_cell") is Vector2i:
		hero_cell = (data.get("deus_hq_cell") as Vector2i) + Vector2i(1, 2)
	_mount_shared_hud_systems(top_hbox, hud_root, hero_cell, str(sp.get("bg_id", "deus_reboot_citadel")), str(sp.get("protocol", "deus")), 1)
	_mount_radar_widget(hud_root, top_hbox, style)
	decision_dialog = DECISION_DIALOG_SCRIPT.new() as PanelContainer
	decision_dialog.name = "CampaignDecisionDialog"
	hud_root.add_child(decision_dialog)


func _get_fog_tracked_enemies() -> Array[Node2D]:
	return enemy_units


func _on_mission_tick(delta: float, deus_active: Array[Node2D]) -> void:
	for rel: Node2D in relays:
		if is_instance_valid(rel):
			rel.call("evaluate_step", delta, deus_active, enemy_units)
	for frag: Node2D in fragments:
		if is_instance_valid(frag):
			frag.call("evaluate_step", delta, deus_active)


func _on_building_placed(building: Node2D, building_id: String, _cell: Vector2i) -> void:
	super._on_building_placed(building, building_id, _cell)
	if building_id == "deus_power_plant":
		power_plant_built = true
	elif building_id == "deus_unit_factory":
		unit_factory_built = true
	if power_plant_built and unit_factory_built:
		_mark_objective("supply")
		_refresh_objectives_ui()


func _on_relay_activated(_relay: Node2D, _relay_id: String = "") -> void:
	_relays_done += 1
	if _relays_done >= relays.size() and not relays.is_empty():
		_mark_objective("relays")
		_play_voice(VOICE_SOLVED_PATH)
		_refresh_objectives_ui()


func _on_fragment_collected(_frag: Node2D) -> void:
	_fragments_done += 1
	if _fragments_done >= fragments.size() and not fragments.is_empty():
		_mark_objective("fragments")
		_play_voice(VOICE_SOLVED_PATH)
		_refresh_objectives_ui()


func _on_jammer_disabled(_j: Node2D) -> void:
	_jammer_done = true
	_mark_objective("jammer")
	_refresh_objectives_ui()


func _count_active_enemies() -> int:
	var c: int = 0
	for e: Node2D in enemy_units:
		if is_instance_valid(e) and not bool(e.get("is_in_standby")):
			c += 1
	return c


func _check_mission_victory() -> void:
	if is_mission_complete:
		return
	if _count_active_enemies() == 0:
		_mark_objective("enemies")
		_refresh_objectives_ui()
	if _all_objectives_done():
		var sp: Dictionary = _get_mission_spec()
		_complete_mission(mission_id, [], LANG.pick("🏆 Sector Secured!", "🏆 تم تأمين القطاع بالكامل!"))
		var dec_id: String = str(sp.get("decision_id", ""))
		if not dec_id.is_empty() and decision_dialog != null and not DisplayServer.get_name().to_lower().contains("headless"):
			decision_dialog.call("open_decision", dec_id, bool(sp.get("final_decision", false)))
