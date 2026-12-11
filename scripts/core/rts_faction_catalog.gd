class_name RTSFactionCatalog
extends RefCounted

## السجل الموحّد لموارد الفصائل الخمسة (DEUS / ARES / GAIA / ORACLE / PROMETHEUS).
## يربط كل فصيل بملفات .tres الخاصة به وبأصوله المعتمدة لسهولة الاستخدام في الحملة والذكاء الاصطناعي.

const FACTION_IDS: Array[String] = ["deus", "ares", "gaia", "oracle", "prometheus"]
const BUILDING_KEYS: Array[String] = [
	"hq",
	"power_plant",
	"unit_factory",
	"mining_cave",
	"research_center",
	"diplomatic_tower",
	"bank",
	"financial_market",
]

const CATALOG: Dictionary = {
	"deus": {
		"faction_res": "res://data/factions/deus_faction.tres",
		"hq_res": "res://data/buildings/deus_command_center.tres",
		"power_plant_res": "res://data/buildings/deus_power_plant.tres",
		"unit_factory_res": "res://data/buildings/deus_unit_factory.tres",
		"research_center_res": "res://data/buildings/deus_research_center.tres",
		"mining_cave_res": "res://data/buildings/deus_mining_cave.tres",
		"diplomatic_tower_res": "res://data/buildings/deus_diplomatic_tower.tres",
		"bank_res": "res://data/buildings/deus_bank.tres",
		"financial_market_res": "res://data/buildings/deus_financial_market.tres",
		"units": [
			{
				"slot": "trooper",
				"res_path": "res://data/units/deus_combat_bot.tres",
				"sprite_path": "res://assets/processed/deus/units/deus_combat_bot.png",
				"scale": 0.115,
				"offset_y": -18.0,
			},
			{
				"slot": "champion",
				"res_path": "res://data/units/deus_recon_drone.tres",
				"sprite_path": "res://assets/processed/deus/units/deus_recon_drone.png",
				"scale": 0.11,
				"offset_y": -20.0,
			},
			{
				"slot": "vehicle",
				"res_path": "res://data/units/deus_medium_tank.tres",
				"sprite_path": "res://assets/processed/deus/vehicles/deus_medium_tank.png",
				"scale": 0.145,
				"offset_y": -12.0,
			},
			{
				"slot": "recon_drone",
				"res_path": "res://data/units/deus_recon_drone.tres",
				"sprite_path": "res://assets/processed/deus/units/deus_recon_drone.png",
				"scale": 0.11,
				"offset_y": -20.0,
			},
			{
				"slot": "maintenance_drone",
				"res_path": "res://data/units/deus_maintenance_drone.tres",
				"sprite_path": "res://assets/processed/deus/units/deus_maintenance_drone.png",
				"scale": 0.115,
				"offset_y": -22.0,
			},
			{
				"slot": "medevac_helicopter",
				"res_path": "res://data/units/deus_medevac_helicopter.tres",
				"sprite_path": "res://assets/processed/deus/vehicles/deus_medevac_helicopter.png",
				"scale": 0.135,
				"offset_y": -26.0,
			},
		],
	},
	"ares": {
		"faction_res": "res://data/factions/ares_faction.tres",
		"hq_res": "res://data/buildings/ares_hq.tres",
		"power_plant_res": "res://data/buildings/ares_power_plant.tres",
		"unit_factory_res": "res://data/buildings/ares_unit_factory.tres",
		"research_center_res": "res://data/buildings/ares_research_center.tres",
		"mining_cave_res": "res://data/buildings/ares_mining_cave.tres",
		"diplomatic_tower_res": "res://data/buildings/ares_diplomatic_tower.tres",
		"bank_res": "res://data/buildings/ares_bank.tres",
		"financial_market_res": "res://data/buildings/ares_financial_market.tres",
		"units": [
			{
				"slot": "trooper",
				"res_path": "res://data/units/ares_assault_bot.tres",
				"sprite_path": "res://assets/processed/ares/units/ares_assault_bot.png",
				"scale": 0.135,
				"offset_y": -22.0,
			},
			{
				"slot": "champion",
				"res_path": "res://data/units/ares_heavy_mech.tres",
				"sprite_path": "res://assets/processed/ares/units/ares_heavy_mech.png",
				"scale": 0.165,
				"offset_y": -24.0,
			},
			{
				"slot": "vehicle",
				"res_path": "res://data/units/ares_assault_tank.tres",
				"sprite_path": "res://assets/processed/ares/vehicles/ares_assault_tank.png",
				"scale": 0.175,
				"offset_y": -12.0,
			},
			{
				"slot": "recon_drone",
				"res_path": "res://data/units/ares_recon_drone.tres",
				"sprite_path": "res://assets/processed/ares/units/ares_recon_drone.png",
				"scale": 0.115,
				"offset_y": -24.0,
			},
			{
				"slot": "maintenance_drone",
				"res_path": "res://data/units/ares_maintenance_drone.tres",
				"sprite_path": "res://assets/processed/ares/units/ares_maintenance_drone.png",
				"scale": 0.115,
				"offset_y": -24.0,
			},
			{
				"slot": "medevac_helicopter",
				"res_path": "res://data/units/ares_medevac_helicopter.tres",
				"sprite_path": "res://assets/processed/ares/vehicles/ares_medevac_helicopter.png",
				"scale": 0.135,
				"offset_y": -26.0,
			},
		],
	},
	"gaia": {
		"faction_res": "res://data/factions/gaia_faction.tres",
		"hq_res": "res://data/buildings/gaia_hq.tres",
		"power_plant_res": "res://data/buildings/gaia_power_plant.tres",
		"unit_factory_res": "res://data/buildings/gaia_unit_factory.tres",
		"research_center_res": "res://data/buildings/gaia_research_center.tres",
		"mining_cave_res": "res://data/buildings/gaia_mining_cave.tres",
		"diplomatic_tower_res": "res://data/buildings/gaia_diplomatic_tower.tres",
		"bank_res": "res://data/buildings/gaia_bank.tres",
		"financial_market_res": "res://data/buildings/gaia_financial_market.tres",
		"units": [
			{
				"slot": "trooper",
				"res_path": "res://data/units/gaia_trooper.tres",
				"sprite_path": "res://assets/processed/gaia/units/gaia_trooper.png",
				"scale": 0.125,
				"offset_y": -22.0,
			},
			{
				"slot": "champion",
				"res_path": "res://data/units/gaia_champion.tres",
				"sprite_path": "res://assets/processed/gaia/units/gaia_champion.png",
				"scale": 0.145,
				"offset_y": -24.0,
			},
			{
				"slot": "vehicle",
				"res_path": "res://data/units/gaia_vehicle.tres",
				"sprite_path": "res://assets/processed/gaia/vehicles/gaia_vehicle.png",
				"scale": 0.17,
				"offset_y": -12.0,
			},
			{
				"slot": "recon_drone",
				"res_path": "res://data/units/gaia_recon_drone.tres",
				"sprite_path": "res://assets/processed/gaia/units/gaia_recon_drone.png",
				"scale": 0.115,
				"offset_y": -24.0,
			},
			{
				"slot": "maintenance_drone",
				"res_path": "res://data/units/gaia_maintenance_drone.tres",
				"sprite_path": "res://assets/processed/gaia/units/gaia_maintenance_drone.png",
				"scale": 0.115,
				"offset_y": -24.0,
			},
			{
				"slot": "medevac_helicopter",
				"res_path": "res://data/units/gaia_medevac_helicopter.tres",
				"sprite_path": "res://assets/processed/gaia/vehicles/gaia_medevac_helicopter.png",
				"scale": 0.135,
				"offset_y": -26.0,
			},
		],
	},
	"oracle": {
		"faction_res": "res://data/factions/oracle_faction.tres",
		"hq_res": "res://data/buildings/oracle_hq.tres",
		"power_plant_res": "res://data/buildings/oracle_power_plant.tres",
		"unit_factory_res": "res://data/buildings/oracle_unit_factory.tres",
		"research_center_res": "res://data/buildings/oracle_research_center.tres",
		"mining_cave_res": "res://data/buildings/oracle_mining_cave.tres",
		"diplomatic_tower_res": "res://data/buildings/oracle_diplomatic_tower.tres",
		"bank_res": "res://data/buildings/oracle_bank.tres",
		"financial_market_res": "res://data/buildings/oracle_financial_market.tres",
		"units": [
			{
				"slot": "trooper",
				"res_path": "res://data/units/oracle_trooper.tres",
				"sprite_path": "res://assets/processed/oracle/units/oracle_trooper.png",
				"scale": 0.125,
				"offset_y": -22.0,
			},
			{
				"slot": "champion",
				"res_path": "res://data/units/oracle_champion.tres",
				"sprite_path": "res://assets/processed/oracle/units/oracle_champion.png",
				"scale": 0.145,
				"offset_y": -24.0,
			},
			{
				"slot": "vehicle",
				"res_path": "res://data/units/oracle_vehicle.tres",
				"sprite_path": "res://assets/processed/oracle/vehicles/oracle_vehicle.png",
				"scale": 0.17,
				"offset_y": -12.0,
			},
			{
				"slot": "recon_drone",
				"res_path": "res://data/units/oracle_recon_drone.tres",
				"sprite_path": "res://assets/processed/oracle/units/oracle_recon_drone.png",
				"scale": 0.115,
				"offset_y": -24.0,
			},
			{
				"slot": "maintenance_drone",
				"res_path": "res://data/units/oracle_maintenance_drone.tres",
				"sprite_path": "res://assets/processed/oracle/units/oracle_maintenance_drone.png",
				"scale": 0.115,
				"offset_y": -24.0,
			},
			{
				"slot": "medevac_helicopter",
				"res_path": "res://data/units/oracle_medevac_helicopter.tres",
				"sprite_path": "res://assets/processed/oracle/vehicles/oracle_medevac_helicopter.png",
				"scale": 0.135,
				"offset_y": -26.0,
			},
		],
	},
	"prometheus": {
		"faction_res": "res://data/factions/prometheus_faction.tres",
		"hq_res": "res://data/buildings/prometheus_hq.tres",
		"power_plant_res": "res://data/buildings/prometheus_power_plant.tres",
		"unit_factory_res": "res://data/buildings/prometheus_unit_factory.tres",
		"research_center_res": "res://data/buildings/prometheus_research_center.tres",
		"mining_cave_res": "res://data/buildings/prometheus_mining_cave.tres",
		"diplomatic_tower_res": "res://data/buildings/prometheus_diplomatic_tower.tres",
		"bank_res": "res://data/buildings/prometheus_bank.tres",
		"financial_market_res": "res://data/buildings/prometheus_financial_market.tres",
		"units": [
			{
				"slot": "trooper",
				"res_path": "res://data/units/prometheus_trooper.tres",
				"sprite_path": "res://assets/processed/prometheus/units/prometheus_trooper.png",
				"scale": 0.125,
				"offset_y": -22.0,
			},
			{
				"slot": "champion",
				"res_path": "res://data/units/prometheus_champion.tres",
				"sprite_path": "res://assets/processed/prometheus/units/prometheus_champion.png",
				"scale": 0.145,
				"offset_y": -24.0,
			},
			{
				"slot": "vehicle",
				"res_path": "res://data/units/prometheus_vehicle.tres",
				"sprite_path": "res://assets/processed/prometheus/vehicles/prometheus_vehicle.png",
				"scale": 0.17,
				"offset_y": -12.0,
			},
			{
				"slot": "recon_drone",
				"res_path": "res://data/units/prometheus_recon_drone.tres",
				"sprite_path": "res://assets/processed/prometheus/units/prometheus_recon_drone.png",
				"scale": 0.115,
				"offset_y": -24.0,
			},
			{
				"slot": "maintenance_drone",
				"res_path": "res://data/units/prometheus_maintenance_drone.tres",
				"sprite_path": "res://assets/processed/prometheus/units/prometheus_maintenance_drone.png",
				"scale": 0.115,
				"offset_y": -24.0,
			},
			{
				"slot": "medevac_helicopter",
				"res_path": "res://data/units/prometheus_medevac_helicopter.tres",
				"sprite_path": "res://assets/processed/prometheus/vehicles/prometheus_medevac_helicopter.png",
				"scale": 0.135,
				"offset_y": -26.0,
			},
		],
	},
}


static func get_faction_ids() -> Array[String]:
	return FACTION_IDS.duplicate()


static func get_all_building_keys() -> Array[String]:
	return BUILDING_KEYS.duplicate()


static func get_faction_entry(faction_id: String) -> Dictionary:
	var key: String = faction_id.to_lower()
	if CATALOG.has(key):
		return CATALOG[key] as Dictionary
	return CATALOG["deus"] as Dictionary


static func load_faction_data(faction_id: String) -> Resource:
	var entry: Dictionary = get_faction_entry(faction_id)
	var p: String = str(entry.get("faction_res", ""))
	if not p.is_empty() and ResourceLoader.exists(p):
		return load(p)
	return null


static func load_building_data(faction_id: String, building_key: String = "hq_res") -> Resource:
	var entry: Dictionary = get_faction_entry(faction_id)
	var key: String = building_key if building_key.ends_with("_res") else (building_key + "_res")
	var p: String = str(entry.get(key, ""))
	if not p.is_empty() and ResourceLoader.exists(p):
		return load(p)
	return null


static func get_unit_specs(faction_id: String) -> Array[Dictionary]:
	var entry: Dictionary = get_faction_entry(faction_id)
	var raw: Array = entry.get("units", []) as Array
	var out: Array[Dictionary] = []
	for item: Variant in raw:
		if item is Dictionary:
			out.append(item as Dictionary)
	return out


static func load_unit_data(faction_id: String, slot: String = "trooper") -> Resource:
	var specs: Array[Dictionary] = get_unit_specs(faction_id)
	for s: Dictionary in specs:
		if str(s.get("slot", "")) == slot:
			var p: String = str(s.get("res_path", ""))
			if not p.is_empty() and ResourceLoader.exists(p):
				return load(p)
	if not specs.is_empty():
		var fallback: String = str(specs[0].get("res_path", ""))
		if not fallback.is_empty() and ResourceLoader.exists(fallback):
			return load(fallback)
	return null
