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

const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const LOCAL_SAVE_SCRIPT := preload("res://core/local_save_manager.gd")
const SAVE_KEY: String = "campaign_state"

## مراحل مكتملة: {"mission_01_system_reboot": true, ...}
var completed_stages: Dictionary = {}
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

var _loaded: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_progress()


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
	var c_fac: Variant = saved.get("unlocked_factions", {})
	if c_fac is Dictionary:
		for k: Variant in (c_fac as Dictionary).keys():
			unlocked_factions[str(k)] = bool((c_fac as Dictionary)[k])
	unlocked_factions["deus"] = true
	last_played_stage_id = str(saved.get("last_played_stage_id", ""))


func save_progress() -> bool:
	load_progress()
	var data: Dictionary = LOCAL_SAVE_SCRIPT.load_game_data()
	data[SAVE_KEY] = {
		"completed_stages": completed_stages.duplicate(true),
		"unlocked_factions": unlocked_factions.duplicate(true),
		"last_played_stage_id": last_played_stage_id,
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
	save_progress()
	mission_completed_global.emit(stage_id, _index_of(stage_id))
	progress_changed.emit()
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
	unlocked_factions = {
		"deus": true,
		"ares": false,
		"gaia": false,
		"oracle": false,
		"prometheus": false,
	}
	last_played_stage_id = ""
	save_progress()
	progress_changed.emit()


## تُطبّق الفتحات التلقائية بناءً على المرحلة المكتملة.
## - إكمال المرحلة 2 (LOST SIGNAL) => اتصال أولي مع أطراف خارجية.
## - إكمال المرحلة 3 (الاقتصاد والخارجية) => تُفتح بوابة ARES.
## - إكمال المرحلة 4 (ساحة DEUS EX) => الفصائل الباقية تُفتح تدريجيًا حسب نتائج الساحة.
func _apply_unlocks_for(stage_id: String) -> void:
	match stage_id:
		"mission_02_lost_signal":
			unlock_faction("oracle")
		"stage_03_economy_diplomacy":
			unlock_faction("ares")
		"stage_04_deus_ex_arena":
			unlock_faction("gaia")
			unlock_faction("prometheus")


func _index_of(stage_id: String) -> int:
	var i: int = 0
	for s: Variant in FLOW.STAGES:
		i += 1
		if str((s as Dictionary).get("id", "")) == stage_id:
			return i
	return -1
