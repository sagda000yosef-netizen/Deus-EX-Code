class_name LoreCampaignCatalog
extends RefCounted

## مدير قصة عام 2189 والقوى الخمس (DEUS / ARES / GAIA / ORACLE / PROMETHEUS).
## يربط فلسفة كل نظام ذكاء اصطناعي بخلفيات عالمه الجاهزة وعقيدته القتالية في الساحة.

const FACTIONS_JSON_PATH: String = "res://data/factions_2189.json"

static var _cache: Dictionary = {}


static func load_lore(force_reload: bool = false) -> Dictionary:
	if not _cache.is_empty() and not force_reload:
		return _cache
	if not FileAccess.file_exists(FACTIONS_JSON_PATH):
		return {}
	var raw: String = FileAccess.get_file_as_string(FACTIONS_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_cache = parsed as Dictionary
	return _cache


static func get_all_factions() -> Array[Dictionary]:
	var data: Dictionary = load_lore()
	var out: Array[Dictionary] = []
	for item: Variant in (data.get("factions", []) as Array):
		if item is Dictionary:
			out.append(item as Dictionary)
	return out


static func get_faction_by_id(faction_id: String) -> Dictionary:
	var needle: String = faction_id.to_lower()
	for f: Dictionary in get_all_factions():
		if str(f.get("id", "")).to_lower() == needle or str(f.get("code", "")).to_lower() == needle:
			return f
	return {}


static func get_premise_ar() -> String:
	return str(load_lore().get("premise_ar", ""))


static func get_central_question_ar() -> String:
	return str(load_lore().get("central_question_ar", ""))
