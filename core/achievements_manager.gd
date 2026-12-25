extends Node

## AchievementsManager — نظام الإنجازات المركزي (Autoload).
## • تعريفات الإنجازات في `ACHIEVEMENTS` (مصدر الحقيقة الوحيد).
## • التتبّع والفتح عبر استدعاءات من أي نظام (مهام، بطل، اقتصاد، حملة…).
## • الحفظ داخل ملف الحفظ المحلي عبر LocalSaveManager (مفتاح "achievements").
## • يطلق toast عبر الإشارة `achievement_unlocked` لأي شاشة/overlay تعرضه.

signal achievement_unlocked(ach_id: String, title_ar: String)
signal achievements_changed()

const LOCAL_SAVE_SCRIPT := preload("res://core/local_save_manager.gd")
const SAVE_KEY: String = "achievements"

## التعريفات: id / title_ar / desc_ar / icon (إيموجي) / reward (نقاط PRIME CODE)
const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "first_steps", "title_ar": "أول توصيلات", "desc_ar": "أكمل المرحلة الأولى من الحملة", "icon": "🚀", "reward": 1},
	{"id": "reboot_complete", "title_ar": "إعادة التشغيل", "desc_ar": "أكمل مهمة SYSTEM REBOOT", "icon": "⚙️", "reward": 2},
	{"id": "signal_lost", "title_ar": "الإشارة المفقودة", "desc_ar": "أكمل مهمة LOST SIGNAL", "icon": "📡", "reward": 2},
	{"id": "first_contact", "title_ar": "المدينة الذهبية", "desc_ar": "أكمل مهمة THE GOLDEN CITY", "icon": "🔮", "reward": 3},
	{"id": "core_factory_defender", "title_ar": "حرب الآلهة", "desc_ar": "أكمل مهمة GODS AT WAR", "icon": "⚙️", "reward": 4},
	{"id": "unknown_code", "title_ar": "الشيفرة المفقودة", "desc_ar": "أكمل مهمة UNKNOWN CODE وأتمّ الفصل الأول", "icon": "🔑", "reward": 5},
	{"id": "diplomat", "title_ar": "الدبلوماسي", "desc_ar": "أكمل مرحلة الاقتصاد والعلاقات الخارجية", "icon": "🏛️", "reward": 3},
	{"id": "arena_champion", "title_ar": "بطل الساحة", "desc_ar": "أكمل المرحلة الرابعة — التوازن الحيوي (GAIA)", "icon": "🏆", "reward": 5},
	{"id": "campaign_done", "title_ar": "حملة مكتملة", "desc_ar": "أكمل جميع مراحل الحملة", "icon": "👑", "reward": 10},
	{"id": "hero_survivor", "title_ar": "القائد الصامد", "desc_ar": "أكمل مرحلة دون أن يدخل البطل STANDBY", "icon": "🛡️", "reward": 3},
	{"id": "triple_threat", "title_ar": "الترسانة الكاملة", "desc_ar": "استخدم الأسلحة الثلاثة للبطل في مرحلة واحدة", "icon": "🔫", "reward": 2},
	{"id": "builder", "title_ar": "المهندس", "desc_ar": "ابنِ 5 مبانٍ في مرحلة واحدة", "icon": "🏗️", "reward": 2},
	{"id": "economist", "title_ar": "الاقتصادي", "desc_ar": "اجمع 500 وحدة من الموارد في مرحلة واحدة", "icon": "💎", "reward": 2},
	{"id": "flawless_arena", "title_ar": "التزامن المثالي", "desc_ar": "أنهِ المرحلة الرابعة بـ sync_level فوق 80%", "icon": "⚡", "reward": 4},
	{"id": "speedrunner", "title_ar": "سرعة البرق", "desc_ar": "أكمل أي مرحلة في أقل من 3 دقائق", "icon": "⏱️", "reward": 3},
]

## الحالة: {ach_id: {"unlocked": bool, "unlocked_at": int}}
var _state: Dictionary = {}

## عدّادات الجلسة الحالية (لا تُحفظ) للمقاييس "في مرحلة واحدة".
var _session_counters: Dictionary = {}

var _loaded: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_state()


# === التحميل والحفظ ===

func load_state() -> void:
	if _loaded:
		return
	_loaded = true
	var data: Dictionary = LOCAL_SAVE_SCRIPT.load_game_data()
	var raw: Variant = data.get(SAVE_KEY, {})
	if raw is Dictionary:
		_state = (raw as Dictionary).duplicate(true)


func save_state() -> void:
	var data: Dictionary = LOCAL_SAVE_SCRIPT.load_game_data()
	data[SAVE_KEY] = _state.duplicate(true)
	LOCAL_SAVE_SCRIPT.save_game_data(data)


func reset_all() -> void:
	_state.clear()
	save_state()
	achievements_changed.emit()


# === الاستعلام ===

func is_unlocked(ach_id: String) -> bool:
	var entry: Variant = _state.get(ach_id, {})
	if entry is Dictionary:
		return bool((entry as Dictionary).get("unlocked", false))
	return false


func get_unlocked_count() -> int:
	var n: int = 0
	for a: Dictionary in ACHIEVEMENTS:
		if is_unlocked(str(a["id"])):
			n += 1
	return n


func get_total_count() -> int:
	return ACHIEVEMENTS.size()


func get_total_reward_points() -> int:
	var total: int = 0
	for a: Dictionary in ACHIEVEMENTS:
		if is_unlocked(str(a["id"])):
			total += int(a.get("reward", 0))
	return total


func get_definition(ach_id: String) -> Dictionary:
	for a: Dictionary in ACHIEVEMENTS:
		if str(a["id"]) == ach_id:
			return a
	return {}


# === الفتح ===

## يفتح إنجازًا إذا لم يكن مفتوحًا. يعيد true إن كان فتحًا جديدًا.
func unlock(ach_id: String) -> bool:
	if is_unlocked(ach_id):
		return false
	var def: Dictionary = get_definition(ach_id)
	if def.is_empty():
		return false
	_state[ach_id] = {"unlocked": true, "unlocked_at": int(Time.get_unix_time_from_system())}
	save_state()
	achievement_unlocked.emit(ach_id, str(def.get("title_ar", ach_id)))
	achievements_changed.emit()
	return true


# === عدّادات الجلسة (للمقاييس "في مرحلة واحدة") ===

## يُستدعى عند بدء أي مرحلة/جلسة قتال.
func begin_session() -> void:
	_session_counters = {
		"buildings_built": 0,
		"weapons_used": {},
		"hero_standbys": 0,
		"resources_gathered": 0,
		"elapsed_sec": 0.0,
	}


func end_session() -> void:
	_session_counters = {}


func track_building_built() -> void:
	_session_counters["buildings_built"] = int(_session_counters.get("buildings_built", 0)) + 1
	if int(_session_counters.get("buildings_built", 0)) >= 5:
		unlock("builder")


func track_weapon_used(weapon_id: String) -> void:
	var used: Dictionary = _session_counters.get("weapons_used", {})
	used[weapon_id] = true
	_session_counters["weapons_used"] = used
	if used.size() >= 3:
		unlock("triple_threat")


func track_hero_standby() -> void:
	_session_counters["hero_standbys"] = int(_session_counters.get("hero_standbys", 0)) + 1


func track_resources(amount: int) -> void:
	_session_counters["resources_gathered"] = int(_session_counters.get("resources_gathered", 0)) + amount
	if int(_session_counters.get("resources_gathered", 0)) >= 500:
		unlock("economist")


func track_stage_completed(stage_id: String, sync_ratio: float = 1.0) -> void:
	match stage_id:
		"mission_01_system_reboot":
			unlock("first_steps")
			unlock("reboot_complete")
		"mission_02_lost_signal":
			unlock("signal_lost")
		"mission_03_first_contact", "mission_09_golden_city":
			unlock("first_contact")
		"mission_04_core_factory", "mission_13_gods_at_war":
			unlock("core_factory_defender")
		"mission_05_unknown_code":
			unlock("unknown_code")
		"stage_03_economy_diplomacy":
			unlock("diplomat")
		"mission_gaia_equilibrium":
			unlock("arena_champion")
		_:
			pass
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null and int(cs.call("get_completed_count")) >= int(cs.call("get_stage_count")):
		unlock("campaign_done")
	# إنجازات جلسة
	if float(_session_counters.get("hero_standbys", 0)) == 0 and not _session_counters.is_empty():
		unlock("hero_survivor")
	if sync_ratio >= 0.8 and stage_id == "mission_gaia_equilibrium":
		unlock("flawless_arena")
	if not _session_counters.is_empty() and float(_session_counters.get("elapsed_sec", 99999.0)) <= 180.0:
		unlock("speedrunner")


func add_session_time(delta: float) -> void:
	if not _session_counters.is_empty():
		_session_counters["elapsed_sec"] = float(_session_counters.get("elapsed_sec", 0.0)) + delta
