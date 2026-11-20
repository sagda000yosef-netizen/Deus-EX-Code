class_name AvatarProfile
extends Resource

## Data-driven Cyber-Olympics AI Avatar archetype and gadget configuration (Schema v1.0).

const REFERENCE_SPEED := 260.0

@export var schema_version: String = "1.0"
@export var archetype_id: String = "architect"
@export var avatar_name: String = "The Architect"
@export var display_name_ar: String = "المعماري (The Architect)"
@export_multiline var role_description: String = ""

@export var speed_multiplier: float = 1.0
@export var scanner_range: float = 550.0
@export var sync_recovery_rate: float = 10.0

@export var visuals: Dictionary = {
	"primary_color": "#00E5FF",
	"secondary_color": "#004D61",
	"hologram_icon": "res://assets/icons/avatar_architect.svg",
	"trail_style": "grid_line",
}

@export var base_stats: Dictionary = {
	"max_sync_level": 110.0,
	"base_speed": 260.0,
	"acceleration": 850.0,
	"scanner_radius": 550.0,
	"decision_tick_rate": 0.15,
	"standby_recovery_seconds": 4.5,
	"energy_efficiency": 1.25,
}

@export var priority_weights: Dictionary = {
	"capture_data_node": 0.90,
	"maintain_energy_balance": 0.85,
	"control_prism_mirrors": 0.95,
	"disrupt_opponent": 0.25,
	"evade_crowded_zones": 0.80,
}

@export var tactical_thresholds: Dictionary = {
	"critical_sync_retreat_pct": 35.0,
	"safe_sync_resume_pct": 85.0,
	"min_opponent_safe_distance": 180.0,
	"gadget_energy_reserve_pct": 30.0,
}

@export var preferred_gadgets: Array[String] = ["light_barrier", "optic_stabilizer"]
@export var primary_gadget_id: String = "light_barrier"
@export var gadget_params: Dictionary = {
	"cooldown": 2.4,
	"range": 165.0,
	"sync_drain": 16.0,
	"sync_boost": 14.0,
	"push_force": 220.0,
}


func get_weight(key: String, default_value: float = 1.0) -> float:
	if priority_weights.has(key):
		return float(priority_weights[key])
	return default_value


func get_base_stat(key: String, default_value: float = 0.0) -> float:
	if base_stats.has(key):
		return float(base_stats[key])
	return default_value


func get_threshold(key: String, default_value: float = 0.0) -> float:
	if tactical_thresholds.has(key):
		return float(tactical_thresholds[key])
	return default_value


func get_primary_color(fallback: Color = Color(0.0, 0.898, 1.0)) -> Color:
	var hex := str(visuals.get("primary_color", ""))
	if hex.is_empty():
		return fallback
	return Color.from_string(hex, fallback)


func get_secondary_color(fallback: Color = Color(0.0, 0.302, 0.380)) -> Color:
	var hex := str(visuals.get("secondary_color", ""))
	if hex.is_empty():
		return fallback
	return Color.from_string(hex, fallback)


func get_preferred_gadget(index: int = 0) -> String:
	if index >= 0 and index < preferred_gadgets.size():
		return preferred_gadgets[index]
	return primary_gadget_id


func to_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"id": archetype_id,
		"archetype_id": archetype_id,
		"avatar_name": avatar_name,
		"display_name_ar": display_name_ar,
		"role_description": role_description,
		"visuals": visuals.duplicate(true),
		"base_stats": base_stats.duplicate(true),
		"priority_weights": priority_weights.duplicate(true),
		"tactical_thresholds": tactical_thresholds.duplicate(true),
		"preferred_gadgets": preferred_gadgets.duplicate(),
		"gadget_params": gadget_params.duplicate(true),
	}


static func from_dict(data: Dictionary, schema_ver: String = "1.0") -> AvatarProfile:
	var profile := new()
	profile.schema_version = str(data.get("schema_version", schema_ver))
	profile.archetype_id = str(data.get("id", data.get("archetype_id", "architect")))
	profile.display_name_ar = str(data.get("display_name_ar", data.get("avatar_name", "The Architect")))
	profile.avatar_name = str(data.get("avatar_name", profile.display_name_ar))
	profile.role_description = str(data.get("role_description", ""))

	var raw_visuals: Variant = data.get("visuals", null)
	if raw_visuals is Dictionary:
		profile.visuals = (raw_visuals as Dictionary).duplicate(true)

	var raw_stats: Variant = data.get("base_stats", null)
	if raw_stats is Dictionary:
		profile.base_stats = (raw_stats as Dictionary).duplicate(true)

	var raw_weights: Variant = data.get("priority_weights", null)
	if raw_weights is Dictionary:
		profile.priority_weights = (raw_weights as Dictionary).duplicate(true)

	var raw_thresholds: Variant = data.get("tactical_thresholds", null)
	if raw_thresholds is Dictionary:
		profile.tactical_thresholds = (raw_thresholds as Dictionary).duplicate(true)

	var raw_gadgets: Variant = data.get("preferred_gadgets", null)
	if raw_gadgets is Array:
		var typed_gadgets: Array[String] = []
		for item in raw_gadgets as Array:
			typed_gadgets.append(str(item))
		if not typed_gadgets.is_empty():
			profile.preferred_gadgets = typed_gadgets
			profile.primary_gadget_id = typed_gadgets[0]

	if data.has("primary_gadget_id"):
		profile.primary_gadget_id = str(data["primary_gadget_id"])

	var raw_params: Variant = data.get("gadget_params", null)
	if raw_params is Dictionary:
		profile.gadget_params = (raw_params as Dictionary).duplicate(true)

	# Sync derived convenience properties from v1.0 base_stats
	var base_speed := profile.get_base_stat("base_speed", REFERENCE_SPEED)
	profile.speed_multiplier = float(data.get("speed_multiplier", base_speed / REFERENCE_SPEED))
	profile.scanner_range = float(data.get("scanner_range", profile.get_base_stat("scanner_radius", 550.0)))
	var efficiency := profile.get_base_stat("energy_efficiency", 1.0)
	profile.sync_recovery_rate = float(data.get("sync_recovery_rate", efficiency * 8.0))

	return profile


static func load_from_json(json_path: String, archetype_key: String = "architect") -> AvatarProfile:
	if not FileAccess.file_exists(json_path):
		push_warning("AvatarProfile: JSON file not found at %s" % json_path)
		return new()

	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_warning("AvatarProfile: Failed to open %s" % json_path)
		return new()

	var raw_text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if not parsed is Dictionary:
		push_warning("AvatarProfile: Invalid JSON format in %s" % json_path)
		return new()

	var root := parsed as Dictionary
	var schema_ver := str(root.get("schema_version", "1.0"))
	var pool: Dictionary = root
	if root.has("archetypes") and root["archetypes"] is Dictionary:
		pool = root["archetypes"] as Dictionary

	if pool.has(archetype_key) and pool[archetype_key] is Dictionary:
		return from_dict(pool[archetype_key] as Dictionary, schema_ver)

	if root.has("id") or root.has("avatar_name"):
		return from_dict(root, schema_ver)

	push_warning("AvatarProfile: Archetype '%s' not found in %s" % [archetype_key, json_path])
	return new()
