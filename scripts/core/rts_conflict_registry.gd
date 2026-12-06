class_name RTSConflictRegistry
extends RefCounted

## السجل المركزي لسيناريوهات الصراع الثلاثة وتبديل الفصائل الخمسة (2 في كل سيناريو).
## يقرأ البيانات من data/conflict_scenarios.json ويدير اختيارات اللاعب والمنافس والساحة.

const DATA_PATH: String = "res://data/conflict_scenarios.json"
const FACTION_ORDER: Array[String] = ["deus", "ares", "gaia", "oracle", "prometheus"]
const RESOURCE_PRESET_ORDER: Array[String] = ["standard", "rich", "blitz"]
const AI_PROFILE_ORDER: Array[String] = ["balanced", "aggressive", "defensive"]

const RESOURCE_PRESETS: Dictionary = {
	"standard": {"energy": 80, "alloys": 320, "data": 50, "label_en": "Standard", "label_ar": "قياسي"},
	"rich": {"energy": 160, "alloys": 650, "data": 100, "label_en": "Rich", "label_ar": "وفير"},
	"blitz": {"energy": 240, "alloys": 1000, "data": 160, "label_en": "Blitz", "label_ar": "سريع (Blitz)"},
}

const AI_PROFILES: Dictionary = {
	"balanced": {"label_en": "Balanced", "label_ar": "متوازن"},
	"aggressive": {"label_en": "Aggressive", "label_ar": "هجومي"},
	"defensive": {"label_en": "Defensive", "label_ar": "دفاعي"},
}

static var _cache: Dictionary = {}
static var selected_scenario_id: String = "prophecy_vs_forest"
static var selected_arena_index: int = 0
static var selected_player_faction: String = "gaia"
static var selected_rival_faction: String = "oracle"
static var has_pending_launch: bool = false
static var selected_difficulty: int = 1
static var selected_resource_preset: String = "standard"
static var selected_ai_profile: String = "balanced"


static func load_data() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("RTSConflictRegistry: Missing %s" % DATA_PATH)
		return {}
	var txt: String = FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		_cache = parsed as Dictionary
	return _cache


static func get_faction_ids() -> Array[String]:
	return FACTION_ORDER.duplicate()


static func get_all_factions() -> Array[Dictionary]:
	var data: Dictionary = load_data()
	var fmap: Dictionary = data.get("factions", {}) as Dictionary
	var out: Array[Dictionary] = []
	for fid: String in FACTION_ORDER:
		if fmap.has(fid) and fmap[fid] is Dictionary:
			out.append(fmap[fid] as Dictionary)
	return out


static func get_faction(faction_id: String) -> Dictionary:
	var data: Dictionary = load_data()
	var fmap: Dictionary = data.get("factions", {}) as Dictionary
	var key: String = faction_id.to_lower()
	if fmap.has(key) and fmap[key] is Dictionary:
		return fmap[key] as Dictionary
	if fmap.has("deus") and fmap["deus"] is Dictionary:
		return fmap["deus"] as Dictionary
	return {}


static func get_all_scenarios() -> Array[Dictionary]:
	var data: Dictionary = load_data()
	var raw: Variant = data.get("scenarios", [])
	var out: Array[Dictionary] = []
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Dictionary:
				out.append(item as Dictionary)
	return out


static func get_scenario(scenario_id: String) -> Dictionary:
	for s: Dictionary in get_all_scenarios():
		if str(s.get("id", "")) == scenario_id:
			return s
	var all_s: Array[Dictionary] = get_all_scenarios()
	return all_s[0] if not all_s.is_empty() else {}


static func _sanitize_faction(fid: String, fallback: String) -> String:
	var low: String = fid.to_lower()
	if low in FACTION_ORDER:
		return low
	return fallback


static func _next_distinct_faction(avoid_fid: String) -> String:
	var idx: int = FACTION_ORDER.find(avoid_fid)
	if idx < 0:
		return "ares"
	return FACTION_ORDER[(idx + 1) % FACTION_ORDER.size()]


static func configure_match(scenario_id: String, arena_index: int, player_faction: String, rival_faction: String) -> Dictionary:
	var sc: Dictionary = get_scenario(scenario_id)
	var sc_id: String = str(sc.get("id", scenario_id))
	var arenas: Array = sc.get("arenas", []) as Array
	var a_idx: int = clampi(arena_index, 0, maxi(0, arenas.size() - 1))

	var def_p: String = str(sc.get("default_player", "gaia"))
	var def_r: String = str(sc.get("default_rival", "oracle"))
	var p_fid: String = _sanitize_faction(player_faction, def_p)
	var r_fid: String = _sanitize_faction(rival_faction, def_r)
	if p_fid == r_fid:
		r_fid = _next_distinct_faction(p_fid)

	selected_scenario_id = sc_id
	selected_arena_index = a_idx
	selected_player_faction = p_fid
	selected_rival_faction = r_fid
	has_pending_launch = true

	return {
		"scenario_id": selected_scenario_id,
		"arena_index": selected_arena_index,
		"player_faction": selected_player_faction,
		"rival_faction": selected_rival_faction,
	}


static func swap_active_factions() -> Dictionary:
	var tmp: String = selected_player_faction
	selected_player_faction = selected_rival_faction
	selected_rival_faction = tmp
	if selected_player_faction == selected_rival_faction:
		selected_rival_faction = _next_distinct_faction(selected_player_faction)
	return {
		"player_faction": selected_player_faction,
		"rival_faction": selected_rival_faction,
	}


static func rotate_next_pair(current_p: String, current_r: String) -> Dictionary:
	var p: String = _sanitize_faction(current_p, "deus")
	var r: String = _sanitize_faction(current_r, "ares")
	var pairs: Array[Array] = []
	for i: int in range(FACTION_ORDER.size()):
		for j: int in range(FACTION_ORDER.size()):
			if i != j:
				pairs.append([FACTION_ORDER[i], FACTION_ORDER[j]])
	var cur_idx: int = -1
	for k: int in range(pairs.size()):
		if str(pairs[k][0]) == p and str(pairs[k][1]) == r:
			cur_idx = k
			break
	var next_pair: Array = pairs[(cur_idx + 1) % pairs.size()]
	selected_player_faction = str(next_pair[0])
	selected_rival_faction = str(next_pair[1])
	return {
		"player_faction": selected_player_faction,
		"rival_faction": selected_rival_faction,
	}


static func configure_skirmish_options(difficulty_tier: int, resource_preset: String, ai_profile: String) -> Dictionary:
	selected_difficulty = clampi(difficulty_tier, 0, 2)
	selected_resource_preset = resource_preset if RESOURCE_PRESETS.has(resource_preset) else "standard"
	selected_ai_profile = ai_profile if AI_PROFILES.has(ai_profile) else "balanced"
	RTSDifficulty.set_tier(selected_difficulty, false)
	return {
		"difficulty": selected_difficulty,
		"resource_preset": selected_resource_preset,
		"ai_profile": selected_ai_profile,
	}


static func get_starting_resources() -> Dictionary:
	var p: Dictionary = RESOURCE_PRESETS.get(selected_resource_preset, RESOURCE_PRESETS["standard"]) as Dictionary
	return {
		"energy": int(p.get("energy", 80)),
		"alloys": int(p.get("alloys", 320)),
		"data": int(p.get("data", 50)),
	}
