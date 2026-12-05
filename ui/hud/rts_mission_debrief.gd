class_name RTSMissionDebrief
extends Node

## مقوّم أداء ما بعد المهمة (1–3 نجوم + زمن الإتمام + نقاط PRIME CODE + حفظ النجوم في CampaignState).

const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const LANG := preload("res://scripts/core/rts_language.gd")

var _stage_id: String = ""
var _units_layer: Node2D = null
var _par_time_sec: float = 240.0
var _elapsed_sec: float = 0.0
var _frozen: bool = false
var _player_standby_events: int = 0
var _tracked_units: Dictionary = {}
var _last_summary: Dictionary = {}


func configure(stage_id: String, units_lyr: Node2D, par_time_sec: float = 240.0) -> void:
	_stage_id = stage_id
	_units_layer = units_lyr
	_par_time_sec = maxf(30.0, par_time_sec)
	_elapsed_sec = 0.0
	_frozen = false
	_player_standby_events = 0
	_tracked_units.clear()
	_last_summary.clear()

	if _units_layer != null and is_instance_valid(_units_layer):
		if not _units_layer.is_connected("child_entered_tree", _on_unit_added):
			_units_layer.connect("child_entered_tree", _on_unit_added)
		for ch: Node in _units_layer.get_children():
			_hook_unit(ch)


func _on_unit_added(node: Node) -> void:
	_hook_unit(node)


func _hook_unit(node: Node) -> void:
	if not (node is Node2D) or not is_instance_valid(node):
		return
	var uid: int = node.get_instance_id()
	if _tracked_units.has(uid):
		return
	var fv: Variant = node.get("faction_id")
	if fv == null or str(fv) != "deus":
		return
	_tracked_units[uid] = true
	if node.has_signal("standby_changed") and not node.is_connected("standby_changed", _on_player_standby):
		node.connect("standby_changed", _on_player_standby)


func _on_player_standby(_u: Node2D, is_standby: bool) -> void:
	if is_standby and not _frozen:
		_player_standby_events += 1


func record_standby_event() -> void:
	if not _frozen:
		_player_standby_events += 1


func _process(delta: float) -> void:
	if not _frozen:
		_elapsed_sec += delta


func compute_rating(force_elapsed_sec: float = -1.0) -> Dictionary:
	if not _frozen:
		_frozen = true
	if force_elapsed_sec >= 0.0:
		_elapsed_sec = force_elapsed_sec

	var stars: int = 1
	if _elapsed_sec <= _par_time_sec and _player_standby_events == 0:
		stars = 3
	elif _elapsed_sec <= _par_time_sec * 1.65 and _player_standby_events <= 2:
		stars = 2

	var bonus: int = stars + DIFFICULTY.get_star_bonus_points()
	var rating_res: Dictionary = {}
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null and cs.has_method("record_stage_rating") and not _stage_id.is_empty():
		rating_res = cs.call("record_stage_rating", _stage_id, stars, _elapsed_sec) as Dictionary

	_last_summary = {
		"stage_id": _stage_id,
		"stars": stars,
		"elapsed_sec": _elapsed_sec,
		"standby_events": _player_standby_events,
		"difficulty_label": DIFFICULTY.get_label(),
		"prime_bonus": bonus,
		"best_stars": int(rating_res.get("best_stars", stars)),
	}
	return _last_summary


func format_time_mmss(sec: float) -> String:
	var s: int = maxi(0, int(round(sec)))
	return "%02d:%02d" % [s / 60, s % 60]


func attach_to_victory_panel(victory_panel: PanelContainer, force_elapsed_sec: float = -1.0) -> Dictionary:
	var summary: Dictionary = compute_rating(force_elapsed_sec)
	if victory_panel == null or not is_instance_valid(victory_panel):
		return summary

	var main_vbox: VBoxContainer = null
	for ch: Node in victory_panel.get_children():
		if ch is VBoxContainer:
			main_vbox = ch as VBoxContainer
			break
	if main_vbox == null:
		return summary

	var existing: Node = main_vbox.get_node_or_null("DebriefSummaryBox")
	if existing != null:
		existing.queue_free()

	var box := PanelContainer.new()
	box.name = "DebriefSummaryBox"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.12, 0.22, 0.88)
	st.border_color = Color("#FDE047")
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 8.0
	st.content_margin_bottom = 8.0
	box.add_theme_stylebox_override("panel", st)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	box.add_child(v)

	var stars: int = int(summary["stars"])
	var star_str: String = "⭐".repeat(stars) + "☆".repeat(3 - stars)
	var stars_lbl := Label.new()
	stars_lbl.name = "DebriefStarsLabel"
	stars_lbl.text = LANG.pick("Performance Rating: %s (%d/3)", "تقييم الأداء: %s (%d/3)") % [star_str, stars]
	stars_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars_lbl.add_theme_font_size_override("font_size", 15)
	stars_lbl.add_theme_color_override("font_color", Color("#FDE047"))
	v.add_child(stars_lbl)

	var stats_lbl := Label.new()
	stats_lbl.name = "DebriefStatsLabel"
	stats_lbl.text = LANG.pick(
		"⏱ Time: %s  |  🛡️ STANDBY Events: %d  |  ⚙️ %s\n💎 PRIME CODE Bonus: +%d pts",
		"⏱ الزمن: %s  |  🛡️ حالات STANDBY: %d  |  ⚙️ %s\n💎 مكافأة PRIME CODE: +%d نقطة"
	) % [
		format_time_mmss(float(summary["elapsed_sec"])),
		int(summary["standby_events"]),
		str(summary["difficulty_label"]),
		int(summary["prime_bonus"]),
	]
	stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_lbl.add_theme_font_size_override("font_size", 12)
	stats_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	v.add_child(stats_lbl)

	main_vbox.add_child(box)
	main_vbox.move_child(box, mini(2, main_vbox.get_child_count() - 1))

	if main_vbox.find_child("DebriefRestartButton", true, false) == null:
		var r_btn := Button.new()
		r_btn.name = "DebriefRestartButton"
		r_btn.text = LANG.pick("🔄 Restart Stage to Improve Rating", "🔄 إعادة المرحلة لتحسين التقييم")
		r_btn.focus_mode = Control.FOCUS_NONE
		r_btn.add_theme_font_size_override("font_size", 11)
		r_btn.pressed.connect(func() -> void:
			var tree: SceneTree = get_tree()
			if tree != null:
				tree.reload_current_scene()
		)
		main_vbox.add_child(r_btn)

	return summary
