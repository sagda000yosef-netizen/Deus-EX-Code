extends Node

## CampaignState — الحالة المركزية للحملة (Autoload).
##
## المسؤوليات:
## 1) تتبُّع المراحل المكتملة والمفتوحة (الفصل 1..N).
## 2) تتبُّع الفصائل المفتوحة (DEUS مفتوح دائمًا؛ البقية تُفتح بالحملة).
## 3) الحفظ والتحميل عبر LocalSaveManager (user://deus_ex_code_save.json).
## 4) إشعار أي شاشة/مرحلة بأي تغيّر في التقدم.
##
## مصدر الحقيقة الوحيد لبيانات المراحل هو `RTSCampaignFlow.STAGES` — هذا الملف
## يخزّن حالة التقدم فقط، ولا يكرر أي بيانات أخرى.

signal mission_completed_global(stage_id: String, stage_index: int)
signal progress_changed()
signal save_failed(reason: String)
signal commander_rpg_changed()
signal diplomacy_changed()
signal ending_unlocked(ending_id: String)
signal autosave_status_changed(state: String, message: String)

const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const LOCAL_SAVE_SCRIPT := preload("res://core/local_save_manager.gd")
const COMMANDER_RPG := preload("res://scripts/core/rts_commander_rpg.gd")
const CAMPAIGN_DECISIONS := preload("res://scripts/core/rts_campaign_decisions.gd")
const SAVE_KEY: String = "campaign_state"

## مراحل مكتملة: {"mission_01_system_reboot": true, ...}
var completed_stages: Dictionary = {}
var stage_stars: Dictionary = {}
var stage_best_times: Dictionary = {}
## فصائل مفتوحة: {"deus": true, "ares": false, ...}
var unlocked_factions: Dictionary = {
	"deus": true,
	"ares": false,
	"gaia": false,
	"oracle": false,
	"prometheus": false,
}
## آخر مرحلة تم لعبها (لاستئناف اللعب).
var last_played_stage_id: String = ""

## تطوير القائد RPG (Phase 4)
var commander_xp: int = 0
var commander_points: int = 0
var commander_tracks: Dictionary = COMMANDER_RPG.default_tracks()

## الدبلوماسية والقرارات الأخلاقية والنهايات (Phase 4)
var faction_standing: Dictionary = {"ares": 0, "gaia": 0, "oracle": 0, "prometheus": 0}
var moral_choices: Dictionary = {}
var unlocked_endings: Dictionary = {}
var skirmish_wins: int = 0

var _loaded: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_progress()


## يعيد تحميل حالة الحملة بالكامل من القرص (يُستخدم عند تحميل Save Slot).
func reload_from_disk() -> void:
	_loaded = false
	LOCAL_SAVE_SCRIPT.invalidate_cache()
	completed_stages.clear()
	stage_stars.clear()
	stage_best_times.clear()
	unlocked_factions = {
		"deus": true,
		"ares": false,
		"gaia": false,
		"oracle": false,
		"prometheus": false,
	}
	last_played_stage_id = ""
	commander_xp = 0
	commander_points = 0
	commander_tracks = COMMANDER_RPG.default_tracks()
	faction_standing = {"ares": 0, "gaia": 0, "oracle": 0, "prometheus": 0}
	moral_choices.clear()
	unlocked_endings.clear()
	skirmish_wins = 0
	load_progress()
	commander_rpg_changed.emit()
	diplomacy_changed.emit()
	progress_changed.emit()


# === التحميل والحفظ ===

func load_progress() -> void:
	if _loaded:
		return
	_loaded = true
	var data: Dictionary = LOCAL_SAVE_SCRIPT.load_game_data()
	var raw: Variant = data.get(SAVE_KEY, {})
	if not (raw is Dictionary):
		return
	var saved: Dictionary = raw as Dictionary
	var c_stages: Variant = saved.get("completed_stages", {})
	if c_stages is Dictionary:
		completed_stages = (c_stages as Dictionary).duplicate(true)
	var s_stars: Variant = saved.get("stage_stars", {})
	if s_stars is Dictionary:
		stage_stars = (s_stars as Dictionary).duplicate(true)
	var s_times: Variant = saved.get("stage_best_times", {})
	if s_times is Dictionary:
		stage_best_times = (s_times as Dictionary).duplicate(true)
	var c_fac: Variant = saved.get("unlocked_factions", {})
	if c_fac is Dictionary:
		for k: Variant in (c_fac as Dictionary).keys():
			unlocked_factions[str(k)] = bool((c_fac as Dictionary)[k])
	unlocked_factions["deus"] = true
	last_played_stage_id = str(saved.get("last_played_stage_id", ""))
	commander_xp = maxi(0, int(saved.get("commander_xp", 0)))
	commander_points = maxi(0, int(saved.get("commander_points", 0)))
	commander_tracks = COMMANDER_RPG.sanitize_tracks(saved.get("commander_tracks", {}))

	var s_stand: Variant = saved.get("faction_standing", {})
	faction_standing = {"ares": 0, "gaia": 0, "oracle": 0, "prometheus": 0}
	if s_stand is Dictionary:
		for f_k: String in CAMPAIGN_DECISIONS.RIVAL_FACTIONS:
			faction_standing[f_k] = clampi(int((s_stand as Dictionary).get(f_k, 0)), -100, 100)

	var s_choices: Variant = saved.get("moral_choices", {})
	moral_choices = (s_choices as Dictionary).duplicate(true) if s_choices is Dictionary else {}
	var s_ends: Variant = saved.get("unlocked_endings", {})
	unlocked_endings = (s_ends as Dictionary).duplicate(true) if s_ends is Dictionary else {}
	skirmish_wins = maxi(0, int(saved.get("skirmish_wins", 0)))


func save_progress() -> bool:
	load_progress()
	var data: Dictionary = LOCAL_SAVE_SCRIPT.load_game_data()
	data[SAVE_KEY] = {
		"completed_stages": completed_stages.duplicate(true),
		"stage_stars": stage_stars.duplicate(true),
		"stage_best_times": stage_best_times.duplicate(true),
		"unlocked_factions": unlocked_factions.duplicate(true),
		"last_played_stage_id": last_played_stage_id,
		"commander_xp": commander_xp,
		"commander_points": commander_points,
		"commander_tracks": commander_tracks.duplicate(true),
		"faction_standing": faction_standing.duplicate(true),
		"moral_choices": moral_choices.duplicate(true),
		"unlocked_endings": unlocked_endings.duplicate(true),
		"skirmish_wins": skirmish_wins,
	}
	var ok: bool = bool(LOCAL_SAVE_SCRIPT.save_game_data(data))
	if not ok:
		save_failed.emit("تعذر حفظ تقدم الحملة محليًا.")
	return ok


# === الاستعلام ===

func is_stage_completed(stage_id: String) -> bool:
	if completed_stages.has(stage_id):
		return true
	# توافق مع القيم القديمة المحفوظة بصيغة "true"
	return bool(completed_stages.get(stage_id, false)) == true


## المرحلة 1 مفتوحة دائمًا. أي مرحلة أخرى تُفتح عند إكمال التي قبلها.
func is_stage_unlocked(stage_id: String) -> bool:
	var stages: Array = FLOW.STAGES
	if stages.is_empty():
		return false
	for i: int in range(stages.size()):
		var s: Dictionary = stages[i] as Dictionary
		if str(s.get("id", "")) != stage_id:
			continue
		if i == 0:
			return true
		var prev: Dictionary = stages[i - 1] as Dictionary
		return is_stage_completed(str(prev.get("id", "")))
	return false


func get_stage_status(stage_id: String) -> String:
	if is_stage_completed(stage_id):
		return "completed"
	if is_stage_unlocked(stage_id):
		return "unlocked"
	return "locked"


func get_completed_count() -> int:
	var n: int = 0
	for s: Variant in FLOW.STAGES:
		if is_stage_completed(str((s as Dictionary).get("id", ""))):
			n += 1
	return n


func get_stage_count() -> int:
	return FLOW.get_stage_count()


func get_first_unlocked_incomplete_stage() -> Dictionary:
	for s: Variant in FLOW.STAGES:
		var d: Dictionary = s as Dictionary
		if is_stage_unlocked(str(d.get("id", ""))) and not is_stage_completed(str(d.get("id", ""))):
			return d
	return {}


func is_faction_unlocked(faction_id: String) -> bool:
	return bool(unlocked_factions.get(faction_id, false))


func get_unlocked_faction_ids() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in unlocked_factions.keys():
		if bool(unlocked_factions[k]):
			out.append(str(k))
	return out


# === التعديل ===

## يعلن اكتمال مرحلة. idempotent — نداء ثانٍ لمرحلة مكتملة لا يفعل شيئًا.
func complete_stage(stage_id: String) -> bool:
	if stage_id.is_empty() or is_stage_completed(stage_id):
		return false
	completed_stages[stage_id] = true
	last_played_stage_id = stage_id
	_apply_unlocks_for(stage_id)
	commander_points += 1
	award_commander_xp(100, false)
	# تتبّع الإنجازات (إن كان Autoload Achievements متاحًا)
	var ach: Node = get_node_or_null("/root/Achievements")
	if ach != null and ach.has_method("track_stage_completed"):
		ach.call("track_stage_completed", stage_id)
	save_progress()
	mission_completed_global.emit(stage_id, _index_of(stage_id))
	commander_rpg_changed.emit()
	progress_changed.emit()
	if not DisplayServer.get_name().to_lower().contains("headless"):
		autosave_status_changed.emit("saving", "")
		var slots_script: GDScript = load("res://core/save_slots_manager.gd") as GDScript
		if slots_script != null:
			var res: Dictionary = slots_script.call("save_to_slot", 0, get_viewport(), "Auto-Save — " + stage_id) as Dictionary
			if bool(res.get("ok", false)):
				autosave_status_changed.emit("saved", "")
			else:
				autosave_status_changed.emit("error", str(res.get("error", "")))
	return true


func unlock_faction(faction_id: String) -> bool:
	if faction_id.is_empty() or is_faction_unlocked(faction_id):
		return false
	unlocked_factions[faction_id] = true
	save_progress()
	progress_changed.emit()
	return true


func mark_stage_played(stage_id: String) -> void:
	if last_played_stage_id == stage_id:
		return
	last_played_stage_id = stage_id
	save_progress()


## إعادة ضبط كاملة (للاختبارات أو "لعبة جديدة").
func reset_progress() -> void:
	completed_stages.clear()
	stage_stars.clear()
	stage_best_times.clear()
	unlocked_factions = {
		"deus": true,
		"ares": false,
		"gaia": false,
		"oracle": false,
		"prometheus": false,
	}
	last_played_stage_id = ""
	commander_xp = 0
	commander_points = 0
	commander_tracks = COMMANDER_RPG.default_tracks()
	faction_standing = {"ares": 0, "gaia": 0, "oracle": 0, "prometheus": 0}
	moral_choices.clear()
	unlocked_endings.clear()
	skirmish_wins = 0
	save_progress()
	commander_rpg_changed.emit()
	diplomacy_changed.emit()
	progress_changed.emit()


func record_stage_rating(stage_id: String, stars: int, elapsed_sec: float) -> Dictionary:
	load_progress()
	var clamped_stars: int = clampi(stars, 1, 3)
	var prev_stars: int = int(stage_stars.get(stage_id, 0))
	var best_stars: int = maxi(prev_stars, clamped_stars)
	stage_stars[stage_id] = best_stars

	var prev_time: float = float(stage_best_times.get(stage_id, 0.0))
	var best_time: float = elapsed_sec if (prev_time <= 0.0 or elapsed_sec < prev_time) else prev_time
	stage_best_times[stage_id] = best_time
	save_progress()
	progress_changed.emit()
	return {
		"best_stars": best_stars,
		"prev_stars": prev_stars,
		"new_stars_gained": maxi(0, best_stars - prev_stars),
		"best_time": best_time,
	}


func get_stage_stars(stage_id: String) -> int:
	return clampi(int(stage_stars.get(stage_id, 0)), 0, 3)


func get_total_stars() -> int:
	var total: int = 0
	for k: Variant in stage_stars.keys():
		total += clampi(int(stage_stars[k]), 0, 3)
	return total


## تُطبّق الفتحات التلقائية بناءً على المرحلة المكتملة في مسار الـ RTS:
## - إكمال المرحلة 2 (LOST SIGNAL) => اتصال أولي وفتح ORACLE.
## - إكمال المرحلة 3 (FIRST CONTACT) => ترسيخ قناة ORACLE وفتح ARES الثاني.
## - إكمال المرحلة 4 (THE CORE FACTORY) => فتح ARES رسميًا في عهد الأنظمة.
## - إكمال المرحلة 5 (UNKNOWN CODE) => فتح GAIA و PROMETHEUS لانطلاق الفصل الثاني.
## - إكمال المرحلة 6 (الاقتصاد والعلاقات الخارجية) => ترسيخ ARES حليفًا اقتصاديًا.
## - إكمال المرحلة 7 (التوازن الحيوي — GAIA) => فتح كامل للفصائل الخمسة.
func _apply_unlocks_for(stage_id: String) -> void:
	match stage_id:
		"mission_02_lost_signal":
			unlock_faction("oracle")
		"mission_03_first_contact":
			unlock_faction("oracle")
		"mission_04_core_factory":
			unlock_faction("ares")
		"mission_05_unknown_code":
			unlock_faction("oracle")
			unlock_faction("ares")
			unlock_faction("gaia")
			unlock_faction("prometheus")
		"stage_03_economy_diplomacy":
			unlock_faction("ares")
		"mission_gaia_equilibrium":
			unlock_faction("gaia")
			unlock_faction("prometheus")


func _index_of(stage_id: String) -> int:
	var i: int = 0
	for s: Variant in FLOW.STAGES:
		i += 1
		if str((s as Dictionary).get("id", "")) == stage_id:
			return i
	return -1


# === تطوير القائد RPG (Phase 4) ===

func get_commander_level() -> int:
	load_progress()
	return 1 + int(commander_xp / COMMANDER_RPG.XP_PER_LEVEL)


func award_commander_xp(amount: int, do_save: bool = true) -> int:
	load_progress()
	if amount <= 0:
		return commander_xp
	var mods: Dictionary = get_commander_modifiers()
	var gained: int = maxi(1, int(round(float(amount) * float(mods.get("xp_mult", 1.0)))))
	var old_lvl: int = 1 + int(commander_xp / COMMANDER_RPG.XP_PER_LEVEL)
	commander_xp += gained
	var new_lvl: int = 1 + int(commander_xp / COMMANDER_RPG.XP_PER_LEVEL)
	if new_lvl > old_lvl:
		commander_points += (new_lvl - old_lvl)
	if do_save:
		save_progress()
		commander_rpg_changed.emit()
		progress_changed.emit()
	return gained


func upgrade_commander_track(track_id: String) -> bool:
	load_progress()
	if not commander_tracks.has(track_id) or commander_points <= 0:
		return false
	var cur_lvl: int = int(commander_tracks.get(track_id, 0))
	if cur_lvl >= COMMANDER_RPG.MAX_LEVEL:
		return false
	commander_points -= 1
	commander_tracks[track_id] = cur_lvl + 1
	save_progress()
	commander_rpg_changed.emit()
	progress_changed.emit()
	return true


func get_commander_modifiers() -> Dictionary:
	load_progress()
	return COMMANDER_RPG.compute_modifiers(commander_tracks)


# === الدبلوماسية والقرارات الأخلاقية والنهايات الـ 5 (Phase 4) ===

func get_faction_standing(faction_id: String) -> int:
	load_progress()
	return clampi(int(faction_standing.get(faction_id.to_lower(), 0)), -100, 100)


func shift_faction_standing(faction_id: String, delta: int, do_save: bool = true) -> int:
	load_progress()
	var key: String = faction_id.to_lower()
	if not faction_standing.has(key):
		return 0
	var next_val: int = clampi(int(faction_standing.get(key, 0)) + delta, -100, 100)
	faction_standing[key] = next_val
	if do_save:
		save_progress()
		diplomacy_changed.emit()
		progress_changed.emit()
	return next_val


func record_moral_choice(decision_id: String, option_id: String) -> Dictionary:
	load_progress()
	var opt: Dictionary = CAMPAIGN_DECISIONS.find_option(decision_id, option_id)
	if opt.is_empty():
		return {}
	moral_choices[decision_id] = option_id
	var mods: Dictionary = get_commander_modifiers()
	var dip_bonus: int = int(mods.get("diplomacy_bonus", 0))
	var deltas: Dictionary = opt.get("standing_deltas", {}) as Dictionary
	for fk: Variant in deltas.keys():
		var d: int = int(deltas[fk])
		if d > 0 and dip_bonus > 0:
			d += dip_bonus
		shift_faction_standing(str(fk), d, false)
	award_commander_xp(50, false)
	save_progress()
	diplomacy_changed.emit()
	commander_rpg_changed.emit()
	progress_changed.emit()
	return opt


func evaluate_campaign_ending(record_unlock: bool = false) -> Dictionary:
	load_progress()
	var ending: Dictionary = CAMPAIGN_DECISIONS.evaluate_ending(faction_standing, moral_choices)
	var eid: String = str(ending.get("id", "the_perfect_order"))
	if record_unlock and not bool(unlocked_endings.get(eid, false)):
		unlocked_endings[eid] = true
		save_progress()
		ending_unlocked.emit(eid)
		progress_changed.emit()
	return ending


func record_skirmish_win(_player_faction: String, _rival_faction: String) -> void:
	load_progress()
	skirmish_wins += 1
	award_commander_xp(50, false)
	save_progress()
	commander_rpg_changed.emit()
	progress_changed.emit()
