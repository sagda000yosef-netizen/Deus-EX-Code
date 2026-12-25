class_name SaveSlotsManager
extends RefCounted

## مدير خانات الحفظ والتحميل (3 خانات: 0 حفظ تلقائي، 1 و 2 يدوي) مع صور مصغّرة تلقائية.
## يستخدم `LocalSaveManager` كمصدر للحقيقة للحفظ النشط ولا يلمس ملفات اللاعب في الاختبارات
## عند ضبط `custom_slots_dir`.

const LOCAL_SAVE := preload("res://core/local_save_manager.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const COMMANDER_RPG := preload("res://scripts/core/rts_commander_rpg.gd")
const PROGRESSION_SCRIPT := preload("res://ui/hud/deus_progression_panel.gd")

const SLOT_COUNT: int = 3
const DEFAULT_SLOTS_DIR: String = "user://save_slots"
const THUMB_W: int = 320
const THUMB_H: int = 180

static var custom_slots_dir: String = ""


static func get_slots_dir() -> String:
	return custom_slots_dir if not custom_slots_dir.is_empty() else DEFAULT_SLOTS_DIR


static func get_slot_json_path(slot_idx: int) -> String:
	return "%s/slot_%d.json" % [get_slots_dir(), clampi(slot_idx, 0, SLOT_COUNT - 1)]


static func get_slot_thumb_path(slot_idx: int) -> String:
	return "%s/slot_%d.png" % [get_slots_dir(), clampi(slot_idx, 0, SLOT_COUNT - 1)]


static func ensure_dir() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(get_slots_dir())
	DirAccess.make_dir_recursive_absolute(abs_dir)


static func get_slot_meta(slot_idx: int) -> Dictionary:
	var idx: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	var empty_meta: Dictionary = {
		"exists": false,
		"slot_index": idx,
		"is_autosave": idx == 0,
		"slot_name": "",
		"saved_at": 0,
		"saved_date_str": "",
		"completed_stages": 0,
		"total_stages": FLOW.get_stage_count(),
		"commander_level": 1,
		"unlocked_factions": ["deus"],
		"last_stage_id": "",
		"playtime_sec": 0,
		"thumbnail_path": "",
	}
	var path: String = get_slot_json_path(idx)
	if not FileAccess.file_exists(path):
		return empty_meta
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return empty_meta
	var d: Dictionary = parsed as Dictionary
	var factions_out: Array[String] = []
	var f_raw: Variant = d.get("unlocked_factions", ["deus"])
	if f_raw is Array:
		for fv: Variant in (f_raw as Array):
			factions_out.append(str(fv))
	return {
		"exists": true,
		"slot_index": idx,
		"is_autosave": idx == 0,
		"slot_name": str(d.get("slot_name", "")),
		"saved_at": int(d.get("saved_at", 0)),
		"saved_date_str": str(d.get("saved_date_str", "")),
		"completed_stages": int(d.get("completed_stages", 0)),
		"total_stages": int(d.get("total_stages", FLOW.get_stage_count())),
		"commander_level": maxi(1, int(d.get("commander_level", 1))),
		"unlocked_factions": factions_out,
		"last_stage_id": str(d.get("last_stage_id", "")),
		"playtime_sec": maxi(0, int(d.get("playtime_sec", 0))),
		"thumbnail_path": str(d.get("thumbnail_path", "")),
	}


static func get_all_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(SLOT_COUNT):
		out.append(get_slot_meta(i))
	return out


static func save_to_slot(slot_idx: int, viewport: Viewport = null, custom_name: String = "") -> Dictionary:
	var idx: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	ensure_dir()

	var raw_save: Dictionary = LOCAL_SAVE.load_game_data()
	var cs_data: Dictionary = {}
	if raw_save.get("campaign_state", {}) is Dictionary:
		cs_data = raw_save.get("campaign_state", {}) as Dictionary

	var completed_cnt: int = 0
	if cs_data.get("completed_stages", {}) is Dictionary:
		for k: Variant in (cs_data["completed_stages"] as Dictionary).keys():
			if bool((cs_data["completed_stages"] as Dictionary)[k]):
				completed_cnt += 1

	var unlocked_factions: Array[String] = []
	if cs_data.get("unlocked_factions", {}) is Dictionary:
		for fk: Variant in (cs_data["unlocked_factions"] as Dictionary).keys():
			if bool((cs_data["unlocked_factions"] as Dictionary)[fk]):
				unlocked_factions.append(str(fk))
	if unlocked_factions.is_empty():
		unlocked_factions.append("deus")

	var xp: int = maxi(0, int(cs_data.get("commander_xp", 0)))
	var cmd_lvl: int = 1 + int(float(xp) / float(COMMANDER_RPG.XP_PER_LEVEL))
	var last_stage: String = str(cs_data.get("last_played_stage_id", ""))
	if last_stage.is_empty():
		last_stage = "mission_01_system_reboot"

	var thumb_path: String = ""
	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")
	if not is_headless and viewport != null:
		var tex: ViewportTexture = viewport.get_texture()
		if tex != null:
			var img: Image = tex.get_image()
			if img != null and not img.is_empty():
				img.resize(THUMB_W, THUMB_H, Image.INTERPOLATE_BILINEAR)
				var tp: String = get_slot_thumb_path(idx)
				if img.save_png(tp) == OK:
					thumb_path = tp

	var now_unix: int = int(Time.get_unix_time_from_system())
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var date_str: String = "%04d-%02d-%02d %02d:%02d" % [
		int(dt.get("year", 2026)),
		int(dt.get("month", 1)),
		int(dt.get("day", 1)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0)),
	]
	var default_name: String = (
		"Auto-Save — DEUS Command"
		if idx == 0
		else "DEUS Save Slot %d" % idx
	)
	var final_name: String = custom_name.strip_edges() if not custom_name.strip_edges().is_empty() else default_name
	var playtime_sec: int = maxi(0, int(Time.get_ticks_msec() / 1000))

	var payload: Dictionary = {
		"slot_index": idx,
		"is_autosave": idx == 0,
		"slot_name": final_name,
		"saved_at": now_unix,
		"saved_date_str": date_str,
		"completed_stages": completed_cnt,
		"total_stages": FLOW.get_stage_count(),
		"commander_level": cmd_lvl,
		"unlocked_factions": unlocked_factions,
		"last_stage_id": last_stage,
		"playtime_sec": playtime_sec,
		"thumbnail_path": thumb_path,
		"snapshot_data": raw_save.duplicate(true),
	}

	var jp: String = get_slot_json_path(idx)
	var f: FileAccess = FileAccess.open(jp, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "write_failed"}
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return {"ok": true, "meta": get_slot_meta(idx)}


static func load_from_slot(slot_idx: int, tree: SceneTree = null) -> Dictionary:
	var idx: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	var jp: String = get_slot_json_path(idx)
	if not FileAccess.file_exists(jp):
		return {"ok": false, "error": "missing"}
	var raw: String = FileAccess.get_file_as_string(jp)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {"ok": false, "error": "corrupt"}
	var d: Dictionary = parsed as Dictionary
	var snap_v: Variant = d.get("snapshot_data", {})
	if not (snap_v is Dictionary):
		return {"ok": false, "error": "invalid_snapshot"}
	var snap: Dictionary = (snap_v as Dictionary).duplicate(true)
	if not bool(LOCAL_SAVE.save_game_data(snap)):
		return {"ok": false, "error": "write_failed"}

	if tree != null and tree.root != null:
		var cs: Node = tree.root.get_node_or_null("CampaignState")
		if cs != null and cs.has_method("reload_from_disk"):
			cs.call("reload_from_disk")
		var ach: Node = tree.root.get_node_or_null("Achievements")
		if ach != null:
			ach.set("_loaded", false)
			ach.call("load_state")
		PROGRESSION_SCRIPT.invalidate_cache()
	return {"ok": true, "meta": get_slot_meta(idx)}


static func delete_slot(slot_idx: int) -> bool:
	var idx: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	var removed_any: bool = false
	for p: String in [get_slot_json_path(idx), get_slot_thumb_path(idx)]:
		if FileAccess.file_exists(p):
			var abs_p: String = ProjectSettings.globalize_path(p)
			if DirAccess.remove_absolute(abs_p) == OK:
				removed_any = true
	return removed_any


static func load_slot_thumbnail(slot_idx: int) -> Texture2D:
	var tp: String = get_slot_thumb_path(slot_idx)
	if not FileAccess.file_exists(tp):
		return null
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(tp))
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


static func format_playtime(sec: int) -> String:
	var s: int = maxi(0, sec)
	var h: int = int(floor(float(s) / 3600.0))
	var m: int = int(floor(float(s % 3600) / 60.0))
	var rem: int = s % 60
	if h > 0:
		return "%02dh %02dm" % [h, m]
	return "%02dm %02ds" % [m, rem]
