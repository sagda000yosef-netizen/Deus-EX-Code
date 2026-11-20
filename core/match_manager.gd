class_name MatchManager
extends Node

## Manages Olympic round countdown, team score aggregation via TelemetryBus,
## and match conclusion broadcast.

@export var match_duration_seconds: int = 120

var time_left: int = 120
var is_match_running: bool = false
var team_scores: Dictionary = {0: 0, 1: 0}
var team_analytics: Dictionary = {}

var _tick_timer: Timer
var _unit_team_map: Dictionary = {}


func _ready() -> void:
	_tick_timer = Timer.new()
	_tick_timer.wait_time = 1.0
	_tick_timer.one_shot = false
	_tick_timer.autostart = false
	_tick_timer.timeout.connect(_on_timer_tick)
	add_child(_tick_timer)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.connect("score_updated", _on_score_updated)
		bus.connect("unit_registered", _on_unit_registered)
		bus.connect("unit_entered_standby", _on_unit_entered_standby)
		bus.connect("stat_node_collected", _on_stat_node_collected)
		bus.connect("stat_mirror_tick_scored", _on_stat_mirror_tick_scored)
		bus.connect("stat_gadget_activated", _on_stat_gadget_activated)
		bus.connect("stat_energy_recharged", _on_stat_energy_recharged)

	start_match()


func _make_empty_team_analytics() -> Dictionary:
	return {
		"data_points": 0,
		"mirror_points": 0,
		"standby_count": 0,
		"gadgets_used": 0,
		"energy_recharged": 0.0,
		"ingenuity_score": 0,
	}


func _ensure_team_analytics(team_id: int) -> Dictionary:
	var clamped_team: int = 0 if team_id <= 0 else 1
	if not team_analytics.has(clamped_team):
		team_analytics[clamped_team] = _make_empty_team_analytics()
	return team_analytics[clamped_team] as Dictionary


func start_match() -> void:
	time_left = maxi(match_duration_seconds, 1)
	is_match_running = true
	team_scores = {0: 0, 1: 0}
	team_analytics = {
		0: _make_empty_team_analytics(),
		1: _make_empty_team_analytics(),
	}

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("match_timer_tick", time_left)
		for t_key: Variant in team_scores.keys():
			bus.emit_signal("team_total_score_changed", int(t_key), 0)

	_tick_timer.start()


func end_match_now(forced_winner_id: int = -2) -> void:
	if not is_match_running:
		return
	is_match_running = false
	_tick_timer.stop()

	_compute_ingenuity_scores()

	var winner_id: int = forced_winner_id if forced_winner_id >= -1 else _determine_winning_team()

	var loader: Node = get_node_or_null("/root/DataLoader")
	if loader != null and loader.has_method("record_match_career_stats"):
		var player_team: int = 0
		var gm: Node = get_tree().get_first_node_in_group("game_manager") if get_tree() != null else null
		if gm != null and gm.get("player_team_id") != null:
			player_team = int(gm.get("player_team_id"))
		loader.call("record_match_career_stats", winner_id == player_team, int(team_scores.get(player_team, 0)))

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("match_ended", winner_id, team_scores.duplicate(true))
		bus.emit_signal("match_analytics_ready", winner_id, team_analytics.duplicate(true))


func _compute_ingenuity_scores() -> void:
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	for t_key: Variant in team_analytics.keys():
		var t_id: int = int(t_key)
		if not _is_team_active_in_match(t_id):
			continue
		var entry: Dictionary = team_analytics[t_key] as Dictionary
		var standby_count: int = int(entry.get("standby_count", 0))
		var data_pts: int = int(entry.get("data_points", 0))
		var mirror_pts: int = int(entry.get("mirror_points", 0))

		var ingenuity_bonus: int = 0
		if standby_count == 0:
			ingenuity_bonus += 25
		if data_pts > 0 and mirror_pts > 0:
			ingenuity_bonus += 15

		entry["ingenuity_score"] = ingenuity_bonus
		if ingenuity_bonus > 0:
			var updated_total: int = int(team_scores.get(t_id, 0)) + ingenuity_bonus
			team_scores[t_id] = updated_total
			if bus != null:
				bus.emit_signal("team_total_score_changed", t_id, updated_total)


func _is_team_active_in_match(team_id: int) -> bool:
	if int(team_scores.get(team_id, 0)) > 0:
		return true
	if team_analytics.has(team_id):
		var entry: Dictionary = team_analytics[team_id] as Dictionary
		if (
			int(entry.get("data_points", 0)) > 0
			or int(entry.get("mirror_points", 0)) > 0
			or int(entry.get("standby_count", 0)) > 0
			or int(entry.get("gadgets_used", 0)) > 0
			or float(entry.get("energy_recharged", 0.0)) > 0.0
		):
			return true
	for uid: Variant in _unit_team_map.keys():
		if int(_unit_team_map[uid]) == team_id:
			return true
	var tree: SceneTree = get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group("kinetic_bots"):
			if is_instance_valid(node) and int(node.get("team_id")) == team_id and node.get("auto_patrol") != true:
				return true
	return false


func _on_unit_registered(unit_id: String, team_id: int, _avatar_id: String) -> void:
	if not unit_id.is_empty():
		_unit_team_map[unit_id] = team_id


func _on_unit_entered_standby(unit_id: String, _duration: float) -> void:
	if not is_match_running:
		return
	var team_id: int = -1
	if _unit_team_map.has(unit_id):
		team_id = int(_unit_team_map[unit_id])
	else:
		var tree: SceneTree = get_tree()
		if tree != null:
			for node: Node in tree.get_nodes_in_group("kinetic_bots"):
				if is_instance_valid(node) and node.has_method("get_unit_id") and str(node.call("get_unit_id")) == unit_id:
					team_id = int(node.get("team_id"))
					break
	if team_id >= 0:
		var entry: Dictionary = _ensure_team_analytics(team_id)
		entry["standby_count"] = int(entry.get("standby_count", 0)) + 1


func _on_stat_node_collected(team_id: int, points: int) -> void:
	if not is_match_running or team_id < 0:
		return
	var entry: Dictionary = _ensure_team_analytics(team_id)
	entry["data_points"] = int(entry.get("data_points", 0)) + maxi(points, 0)


func _on_stat_mirror_tick_scored(team_id: int, points: int) -> void:
	if not is_match_running or team_id < 0:
		return
	var entry: Dictionary = _ensure_team_analytics(team_id)
	entry["mirror_points"] = int(entry.get("mirror_points", 0)) + maxi(points, 0)


func _on_stat_gadget_activated(team_id: int, _gadget_name: String) -> void:
	if not is_match_running or team_id < 0:
		return
	var entry: Dictionary = _ensure_team_analytics(team_id)
	entry["gadgets_used"] = int(entry.get("gadgets_used", 0)) + 1


func _on_stat_energy_recharged(team_id: int, amount: float) -> void:
	if not is_match_running or team_id < 0 or amount <= 0.0:
		return
	var entry: Dictionary = _ensure_team_analytics(team_id)
	entry["energy_recharged"] = float(entry.get("energy_recharged", 0.0)) + amount


func _on_score_updated(team_id: int, points_delta: int) -> void:
	if not is_match_running or (team_id != 0 and team_id != 1):
		return
	var current_total: int = int(team_scores.get(team_id, 0)) + points_delta
	team_scores[team_id] = maxi(current_total, 0)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("team_total_score_changed", team_id, int(team_scores[team_id]))


func _on_timer_tick() -> void:
	if not is_match_running:
		return

	time_left = maxi(time_left - 1, 0)
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("match_timer_tick", time_left)

	if time_left <= 0:
		end_match_now()


func _determine_winning_team() -> int:
	var best_score: int = -1
	var best_team: int = -1
	var is_tie: bool = false

	for t_key: Variant in team_scores.keys():
		var t_id: int = int(t_key)
		var score: int = int(team_scores[t_key])
		if score > best_score:
			best_score = score
			best_team = t_id
			is_tie = false
		elif score == best_score:
			is_tie = true

	if is_tie or best_score <= 0:
		return -1
	return best_team


static func format_time(total_seconds: int) -> String:
	var clamped: int = maxi(total_seconds, 0)
	var mins: int = floori(float(clamped) / 60.0)
	var secs: int = clamped % 60
	return "%02d:%02d" % [mins, secs]
