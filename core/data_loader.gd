extends Node

## Autoload DataLoader for Cyber-Olympics AI Avatar archetypes and persisted player tactical configs.

const ARCHETYPES_JSON_PATH: String = "res://ai_agents/archetypes/archetypes.json"
const USER_CUSTOM_CONFIG_PATH: String = "user://custom_player_agent.json"
const LOCAL_SAVE_SCRIPT := preload("res://core/local_save_manager.gd")
const CLOUD_SYNC_SCRIPT := preload("res://core/cloud_sync_synchronizer.gd")

var archetypes_cache: Dictionary = {}
var schema_version: String = "1.0"
var active_player_config: Dictionary = {}
var local_save_manager: Node
var cloud_sync_synchronizer: Node
var local_save_data: Dictionary = {}


func _ready() -> void:
	_load_archetypes_from_json()
	_init_local_save_manager()
	_init_cloud_sync_synchronizer()


func _init_cloud_sync_synchronizer() -> void:
	if cloud_sync_synchronizer == null:
		cloud_sync_synchronizer = CLOUD_SYNC_SCRIPT.new() as Node
		cloud_sync_synchronizer.name = "CloudSyncSynchronizer"
		add_child(cloud_sync_synchronizer)


func _init_local_save_manager() -> void:
	if local_save_manager == null:
		local_save_manager = LOCAL_SAVE_SCRIPT.new() as Node
		local_save_manager.name = "LocalSaveManager"
		add_child(local_save_manager)
	if local_save_manager != null and local_save_manager.has_method("load_game_data"):
		var loaded_var: Variant = local_save_manager.call("load_game_data")
		if loaded_var is Dictionary:
			local_save_data = (loaded_var as Dictionary).duplicate(true)


func _load_archetypes_from_json() -> void:
	archetypes_cache.clear()
	if not FileAccess.file_exists(ARCHETYPES_JSON_PATH):
		push_warning("DataLoader: Archetypes JSON not found at %s" % ARCHETYPES_JSON_PATH)
		return

	var raw_text: String = FileAccess.get_file_as_string(ARCHETYPES_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_warning("DataLoader: Failed to parse archetypes JSON.")
		return

	var root_dict: Dictionary = parsed as Dictionary
	schema_version = str(root_dict.get("schema_version", "1.0"))
	var loaded_archetypes: Variant = root_dict.get("archetypes", {})
	if loaded_archetypes is Dictionary:
		archetypes_cache = (loaded_archetypes as Dictionary).duplicate(true)


func get_all_avatar_ids() -> Array[String]:
	if archetypes_cache.is_empty():
		_load_archetypes_from_json()
	var ids: Array[String] = []
	for key: Variant in archetypes_cache.keys():
		ids.append(str(key))
	return ids


func get_avatar_config(avatar_id: String = "architect") -> Dictionary:
	if archetypes_cache.is_empty():
		_load_archetypes_from_json()

	var normalized_id: String = avatar_id.strip_edges().to_lower()
	if archetypes_cache.has(normalized_id):
		var found: Variant = archetypes_cache.get(normalized_id)
		if found is Dictionary:
			return (found as Dictionary).duplicate(true)

	if archetypes_cache.has("architect"):
		var fallback_arch: Variant = archetypes_cache.get("architect")
		if fallback_arch is Dictionary:
			return (fallback_arch as Dictionary).duplicate(true)

	for first_val: Variant in archetypes_cache.values():
		if first_val is Dictionary:
			return (first_val as Dictionary).duplicate(true)

	return {}


func save_custom_player_config(config: Dictionary) -> void:
	if config.is_empty():
		return

	active_player_config = config.duplicate(true)
	var file: FileAccess = FileAccess.open(USER_CUSTOM_CONFIG_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("DataLoader: Unable to open %s for writing custom player config." % USER_CUSTOM_CONFIG_PATH)
		return

	file.store_string(JSON.stringify(active_player_config, "\t"))
	file.close()

	_sync_config_to_local_save(active_player_config)


func _sync_config_to_local_save(config: Dictionary) -> void:
	if local_save_manager == null:
		return
	if local_save_data.is_empty():
		var loaded_var: Variant = local_save_manager.call("load_game_data")
		if loaded_var is Dictionary:
			local_save_data = (loaded_var as Dictionary).duplicate(true)

	local_save_data["selected_archetype"] = str(config.get("id", "architect")).to_lower()
	var weights_var: Variant = config.get("priority_weights", {})
	if weights_var is Dictionary:
		local_save_data["custom_weights"] = (weights_var as Dictionary).duplicate(true)
	var thresholds_var: Variant = config.get("tactical_thresholds", {})
	if thresholds_var is Dictionary:
		local_save_data["tactical_thresholds"] = (thresholds_var as Dictionary).duplicate(true)
	local_save_data["pending_sync"] = true

	local_save_manager.call("save_game_data", local_save_data)


func record_match_career_stats(player_won: bool, player_score: int) -> Dictionary:
	if local_save_manager == null:
		return {}
	if local_save_data.is_empty():
		var loaded_var: Variant = local_save_manager.call("load_game_data")
		if loaded_var is Dictionary:
			local_save_data = (loaded_var as Dictionary).duplicate(true)

	var stats: Dictionary = (local_save_data.get("career_stats", {}) as Dictionary).duplicate(true)
	stats["matches_played"] = int(stats.get("matches_played", 0)) + 1
	if player_won:
		stats["wins"] = int(stats.get("wins", 0)) + 1
	stats["total_score"] = int(stats.get("total_score", 0)) + maxi(player_score, 0)
	local_save_data["career_stats"] = stats
	local_save_manager.call("save_game_data", local_save_data)
	return local_save_data.duplicate(true)


func get_local_save_data() -> Dictionary:
	if local_save_data.is_empty() and local_save_manager != null:
		var loaded_var: Variant = local_save_manager.call("load_game_data")
		if loaded_var is Dictionary:
			local_save_data = (loaded_var as Dictionary).duplicate(true)
	return local_save_data.duplicate(true)


func get_active_player_config(default_avatar_id: String = "architect") -> Dictionary:
	if not active_player_config.is_empty():
		return _ensure_calibrated_base_stats(active_player_config).duplicate(true)

	if FileAccess.file_exists(USER_CUSTOM_CONFIG_PATH):
		var raw_text: String = FileAccess.get_file_as_string(USER_CUSTOM_CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(raw_text)
		if parsed is Dictionary:
			var parsed_dict: Dictionary = parsed as Dictionary
			if not parsed_dict.is_empty():
				active_player_config = _ensure_calibrated_base_stats(parsed_dict).duplicate(true)
				return active_player_config.duplicate(true)

	if not local_save_data.is_empty() and local_save_data.has("selected_archetype"):
		var arch_id: String = str(local_save_data.get("selected_archetype", default_avatar_id))
		var base_cfg: Dictionary = get_avatar_config(arch_id)
		var saved_weights: Variant = local_save_data.get("custom_weights", {})
		if saved_weights is Dictionary and not (saved_weights as Dictionary).is_empty():
			base_cfg["priority_weights"] = (saved_weights as Dictionary).duplicate(true)
		var saved_thresholds: Variant = local_save_data.get("tactical_thresholds", {})
		if saved_thresholds is Dictionary and not (saved_thresholds as Dictionary).is_empty():
			var merged_thresholds: Dictionary = (base_cfg.get("tactical_thresholds", {}) as Dictionary).duplicate(true)
			for t_key: Variant in (saved_thresholds as Dictionary).keys():
				merged_thresholds[t_key] = (saved_thresholds as Dictionary)[t_key]
			base_cfg["tactical_thresholds"] = merged_thresholds
		active_player_config = base_cfg.duplicate(true)
		return active_player_config.duplicate(true)

	return get_avatar_config(default_avatar_id)


func _ensure_calibrated_base_stats(config: Dictionary) -> Dictionary:
	var out: Dictionary = config.duplicate(true)
	var stats_var: Variant = out.get("base_stats", {})
	if stats_var is Dictionary:
		var stats: Dictionary = stats_var as Dictionary
		if float(stats.get("base_speed", 0.0)) > 120.0:
			var preset: Dictionary = get_avatar_config(str(out.get("id", "architect")))
			if preset.has("base_stats"):
				out["base_stats"] = (preset["base_stats"] as Dictionary).duplicate(true)
	return out
