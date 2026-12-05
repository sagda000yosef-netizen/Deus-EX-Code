class_name LocalSaveManager
extends Node

const SAVE_FILE_PATH: String = "user://deus_ex_code_save.json"

static var _cache_loaded: bool = false
static var _cached_data: Dictionary = {}
static var _disk_reads_count: int = 0


static func invalidate_cache() -> void:
	_cache_loaded = false
	_cached_data.clear()


static func get_disk_reads_count() -> int:
	return _disk_reads_count


static func reset_disk_reads_count() -> void:
	_disk_reads_count = 0


## هل شاهد اللاعب المقدمة من قبل؟ (يُحفظ داخل ملف الحفظ المحلي)
static func was_intro_seen() -> bool:
	var data: Dictionary = load_game_data()
	return bool(data.get("intro_seen", false))


## يُسجّل مشاهدة المقدمة داخل ملف الحفظ المحلي مع بقية بيانات اللاعب.
static func mark_intro_seen() -> void:
	var data: Dictionary = load_game_data()
	if bool(data.get("intro_seen", false)):
		return
	data["intro_seen"] = true
	save_game_data(data)


## يُعادة ضبط علامة المقدمة حتى تظهر مرة أخرى («بدء حملة جديدة»).
static func reset_intro_seen() -> void:
	var data: Dictionary = load_game_data()
	if data.get("intro_seen", false) == false:
		return
	data["intro_seen"] = false
	save_game_data(data)


## حفظ بيانات اللاعب محلياً بصيغة JSON لضمان الموثوقية بدون إنترنت
static func save_game_data(data: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(SAVE_FILE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("LocalSaveManager: Failed to open file for writing at " + SAVE_FILE_PATH)
		return false

	# تسجيل الطابع الزمني المحلي لعملية الحفظ
	var payload: Dictionary = data.duplicate(true)
	payload["last_local_save"] = int(Time.get_unix_time_from_system())

	var json_string: String = JSON.stringify(payload, "\t")
	file.store_string(json_string)
	file.close()
	_cached_data = payload.duplicate(true)
	_cache_loaded = true
	if not DisplayServer.get_name().to_lower().contains("headless"):
		print("LocalSaveManager: Game data saved successfully to local storage.")
	return true


## استرجاع البيانات المحلية عند عدم توفر الاتصال بالإنترنت أو عند بدء التشغيل
static func load_game_data() -> Dictionary:
	if _cache_loaded:
		return _cached_data.duplicate(true)

	_disk_reads_count += 1
	if not FileAccess.file_exists(SAVE_FILE_PATH):
		print("LocalSaveManager: No save file found, generating default player profile.")
		var defaults_missing: Dictionary = _get_default_save_data()
		_cached_data = defaults_missing.duplicate(true)
		_cache_loaded = true
		return defaults_missing

	var file: FileAccess = FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
	if file == null:
		push_error("LocalSaveManager: Failed to open save file for reading.")
		var defaults_open_err: Dictionary = _get_default_save_data()
		_cached_data = defaults_open_err.duplicate(true)
		_cache_loaded = true
		return defaults_open_err

	var content: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var error: int = json.parse(content)
	if error != OK:
		push_error("LocalSaveManager: JSON Parse Error: %s at line %d" % [json.get_error_message(), json.get_error_line()])
		var defaults_parse_err: Dictionary = _get_default_save_data()
		_cached_data = defaults_parse_err.duplicate(true)
		_cache_loaded = true
		return defaults_parse_err

	var result_data: Variant = json.data
	if result_data is Dictionary:
		_cached_data = (result_data as Dictionary).duplicate(true)
		_cache_loaded = true
		print("LocalSaveManager: Game data loaded successfully from local storage.")
		return _cached_data.duplicate(true)

	var defaults_fallback: Dictionary = _get_default_save_data()
	_cached_data = defaults_fallback.duplicate(true)
	_cache_loaded = true
	return defaults_fallback


## هيكل البيانات الافتراضي في حال كانت هذه هي المرة الأولى لتشغيل اللعبة
static func _get_default_save_data() -> Dictionary:
	return {
		"player_id": "local_pilot_" + str(randi() % 90000 + 10000),
		"selected_archetype": "architect",
		"custom_weights": {
			"capture_data_node": 0.90,
			"maintain_energy_balance": 0.85,
			"control_prism_mirrors": 0.95,
			"disrupt_opponent": 0.25,
			"evade_crowded_zones": 0.80,
		},
		"tactical_thresholds": {
			"critical_sync_retreat_pct": 35.0,
		},
		"career_stats": {
			"matches_played": 0,
			"wins": 0,
			"total_score": 0,
		},
		"pending_sync": false,
		"intro_seen": false,
		"last_local_save": 0,
	}
