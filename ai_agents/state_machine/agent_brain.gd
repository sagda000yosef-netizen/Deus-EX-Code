class_name AgentBrain
extends Node

## Tactical AI state machine decoupled from KineticBot physics/movement.
## Runs an evaluation tick to choose between COLLECT_DATA, CONTROL_MIRROR,
## RECHARGE_SYNC, and EVADE_HAZARD using data-driven AvatarProfile weights.

enum TacticalState { IDLE, COLLECT_DATA, CONTROL_MIRROR, RECHARGE_SYNC, EVADE_HAZARD, STANDBY, TENNIS_REFLEX }

const TICK_INTERVAL := 0.2
const RECHARGE_THRESHOLD := 0.30
const RECHARGE_EXIT_RATIO := 0.85

@export var avatar_profile: AvatarProfile
@export var archetype_key: String = "architect"
@export var archetypes_json_path: String = "res://ai_agents/archetypes/archetypes.json"
@export var tick_interval: float = TICK_INTERVAL
@export var brain_enabled: bool = true
@export var tennis_reflex_mode: bool = false

var current_state: TacticalState = TacticalState.IDLE
var _bot: KineticBot
var _tick_timer: Timer
var _manual_override_active: bool = false
var _last_reported_state: int = -1
var _gather_cooldown: float = 0.0
var _forced_order: String = ""
var _forced_order_timer: float = 0.0


func _ready() -> void:
	_bot = get_parent() as KineticBot
	if avatar_profile == null:
		avatar_profile = AvatarProfile.load_from_json(archetypes_json_path, archetype_key)

	_tick_timer = Timer.new()
	_tick_timer.one_shot = false
	_tick_timer.autostart = true
	_tick_timer.timeout.connect(_on_tick)
	add_child(_tick_timer)

	if avatar_profile != null:
		set_avatar_profile(avatar_profile)
	else:
		_tick_timer.wait_time = maxf(tick_interval, 0.05)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null and bus.has_signal("player_agent_deployed") and not bus.is_connected("player_agent_deployed", _on_player_agent_deployed):
		bus.connect("player_agent_deployed", _on_player_agent_deployed)

	if _bot != null and _bot.is_player_controlled_ai:
		var loader: Node = get_node_or_null("/root/DataLoader")
		if loader != null and loader.has_method("get_active_player_config"):
			var active_cfg_var: Variant = loader.call("get_active_player_config", archetype_key)
			if active_cfg_var is Dictionary and not (active_cfg_var as Dictionary).is_empty():
				apply_cloud_config(active_cfg_var as Dictionary)


func _on_player_agent_deployed(custom_config: Dictionary) -> void:
	if _bot == null or not is_instance_valid(_bot):
		return
	if not _bot.is_player_controlled_ai:
		return
	apply_cloud_config(custom_config)


func apply_cloud_config(custom_config: Dictionary) -> void:
	if custom_config.is_empty():
		return

	var new_id: String = str(custom_config.get("id", archetype_key)).strip_edges().to_lower()
	if not new_id.is_empty():
		archetype_key = new_id

	var profile: AvatarProfile = AvatarProfile.from_dict(custom_config)
	set_avatar_profile(profile)

	if _bot != null and is_instance_valid(_bot):
		_bot.set("archetype_id", archetype_key)
		_bot.avatar_id = archetype_key
		_bot.set("unit_color", profile.get_primary_color(Color(0.0, 0.94, 1.0)))
		if _bot.visual_renderer != null:
			_bot.visual_renderer.set_render_state(
				_bot.avatar_id,
				_bot.team_id,
				_bot.sync_level,
				_bot.max_sync,
				_bot.is_in_standby
			)


func set_avatar_profile(profile: AvatarProfile) -> void:
	avatar_profile = profile
	if avatar_profile == null:
		return
	var profile_tick := avatar_profile.get_base_stat("decision_tick_rate", tick_interval)
	tick_interval = clampf(profile_tick, 0.05, 1.0)
	sync_tick_timer()
	if _bot != null:
		_bot.apply_avatar_profile(avatar_profile)


func sync_tick_timer() -> void:
	if _tick_timer != null:
		_tick_timer.wait_time = clampf(tick_interval, 0.05, 1.0)


func set_manual_override(active: bool) -> void:
	_manual_override_active = active


func set_tennis_reflex_mode(enabled: bool) -> void:
	tennis_reflex_mode = enabled
	if tennis_reflex_mode:
		tick_interval = 0.08
	elif avatar_profile != null:
		tick_interval = clampf(avatar_profile.get_base_stat("decision_tick_rate", TICK_INTERVAL), 0.05, 1.0)
	else:
		tick_interval = TICK_INTERVAL
	sync_tick_timer()


func issue_wireless_order(order_key: String, duration: float = 6.0) -> void:
	if _bot == null or not is_instance_valid(_bot) or _bot.is_in_standby or _bot.is_benched:
		return
	var normalized: String = order_key.strip_edges().to_upper()
	if normalized == "VIRTUAL_WEAPON_PUSH":
		normalized = "FIRE_WEAPON"
	_manual_override_active = false
	if normalized == "FIRE_WEAPON":
		if _bot.gadget_controller != null:
			_bot.gadget_controller.trigger_virtual_weapon()
		return
	if normalized in ["TENNIS_SMASH", "TENNIS_CROSS", "TENNIS_MIRROR_AIM"]:
		if _bot.tennis_baton != null:
			_bot.tennis_baton.set("tactical_shot_mode", normalized)
			_bot.tennis_baton.set("swing_power", 1.60 if normalized == "TENNIS_SMASH" else 1.15)
	_forced_order = normalized
	_forced_order_timer = maxf(duration, 0.5)
	_on_tick()


func get_state_name(state: TacticalState = current_state) -> String:
	return TacticalState.keys()[int(state)]


func _on_tick() -> void:
	if not brain_enabled or _bot == null or not is_instance_valid(_bot):
		return
	if _bot.is_benched:
		return

	if _gather_cooldown > 0.0:
		_gather_cooldown = maxf(_gather_cooldown - tick_interval, 0.0)
	if _forced_order_timer > 0.0:
		_forced_order_timer = maxf(_forced_order_timer - tick_interval, 0.0)
		if _forced_order_timer <= 0.0:
			_forced_order = ""

	if _bot.is_in_standby:
		_set_state(TacticalState.STANDBY)
		return

	if _bot.get("direct_player_control") == true:
		var m_vec: Variant = _bot.get("_manual_move_input")
		if m_vec is Vector2 and (m_vec as Vector2).length_squared() > 0.01:
			_forced_order_timer = 0.0
			_forced_order = ""
			return
		if _forced_order_timer <= 0.0:
			return

	if tennis_reflex_mode:
		_execute_tennis_reflex_mode()
		return

	if avatar_profile == null:
		avatar_profile = AvatarProfile.load_from_json(archetypes_json_path, archetype_key)
		if avatar_profile != null:
			set_avatar_profile(avatar_profile)

	var retreat_ratio := clampf(
		avatar_profile.get_threshold("critical_sync_retreat_pct", RECHARGE_THRESHOLD * 100.0) / 100.0,
		0.05,
		0.90
	)
	var resume_ratio := clampf(
		avatar_profile.get_threshold("safe_sync_resume_pct", RECHARGE_EXIT_RATIO * 100.0) / 100.0,
		retreat_ratio + 0.05,
		1.0
	)
	var min_safe_distance := maxf(
		avatar_profile.get_threshold("min_opponent_safe_distance", 160.0),
		40.0
	)
	var gadget_reserve_ratio := clampf(
		avatar_profile.get_threshold("gadget_energy_reserve_pct", 20.0) / 100.0,
		0.0,
		0.95
	)

	# Respect active player manual orders unless sync drops below critical threshold.
	if _manual_override_active and _bot.get_sync_ratio() >= retreat_ratio:
		return

	if _forced_order_timer > 0.0 and not _forced_order.is_empty():
		match _forced_order:
			"RECHARGE_SYNC":
				_execute_recharge_sync()
				return
			"CONTROL_MIRROR":
				var ordered_prism: Node2D = _find_best_prism_mirror()
				if ordered_prism == null:
					ordered_prism = _find_nearest_node(_get_all_prism_mirrors())
				if ordered_prism != null:
					_execute_control_prism(ordered_prism)
					return
			"COLLECT_DATA":
				var ordered_data: Node2D = _find_nearest_data_node()
				if ordered_data != null:
					_execute_seek_data_node(ordered_data)
					return

	var sync_ratio := _bot.get_sync_ratio()
	var energy_weight := avatar_profile.get_weight("maintain_energy_balance", 0.75)
	var dynamic_retreat := clampf(retreat_ratio + (energy_weight - 0.5) * 0.12, 0.1, 0.65)
	var needs_recharge := sync_ratio < dynamic_retreat or (
		current_state == TacticalState.RECHARGE_SYNC and sync_ratio < resume_ratio
	)
	_evaluate_tactical_options(needs_recharge, min_safe_distance, gadget_reserve_ratio)
	if needs_recharge:
		_manual_override_active = false
		_execute_recharge_sync()
		return

	var rivals := _scan_rivals()
	var nearest_rival := _find_nearest_node(rivals)
	var nearest_data := _find_nearest_data_node()
	var nearest_prism := _find_best_prism_mirror()

	var prism_weight := avatar_profile.get_weight("control_prism_mirrors", 0.5)
	var capture_weight := avatar_profile.get_weight(
		"capture_data_node",
		avatar_profile.get_weight("seek_data", 1.0)
	)
	var prism_score := prism_weight * (1.12 if nearest_prism != null else 0.0)
	var seek_score := capture_weight * (1.0 if nearest_data != null else 0.0)

	if nearest_rival != null:
		var scanner_range := maxf(avatar_profile.scanner_range, 40.0)
		var dist_to_rival := _bot.global_position.distance_to(nearest_rival.global_position)
		var threat_urgency := 1.0 - clampf(dist_to_rival / scanner_range, 0.0, 1.0)
		var evade_weight := avatar_profile.get_weight(
			"evade_crowded_zones",
			avatar_profile.get_weight("evade", 1.0)
		)
		var disrupt_weight := avatar_profile.get_weight("disrupt_opponent", 0.5)
		var evade_score := evade_weight * (0.65 + threat_urgency) * (1.25 - sync_ratio * 0.5)
		var objective_score := maxf(seek_score, prism_score)
		var can_use_gadget := sync_ratio >= gadget_reserve_ratio

		if dist_to_rival <= min_safe_distance or evade_score >= objective_score or (nearest_data == null and nearest_prism == null):
			_execute_evade_hazard(nearest_rival, can_use_gadget)
			return
		elif can_use_gadget and disrupt_weight >= 0.6:
			_try_preferred_gadget(nearest_rival)

	if nearest_prism != null and (prism_score >= seek_score or nearest_data == null):
		_execute_control_prism(nearest_prism)
		return

	if nearest_data != null:
		_execute_seek_data_node(nearest_data)
		return

	_set_state(TacticalState.IDLE)
	_bot.stop_movement()


func _evaluate_tactical_options(
	is_retreating: bool = false,
	min_safe_distance: float = 160.0,
	gadget_reserve_ratio: float = 0.20
) -> void:
	if _bot == null or not is_instance_valid(_bot) or avatar_profile == null:
		return
	if _bot.gadget_controller == null or not _bot.gadget_controller.can_activate():
		return
	if _bot.get_sync_ratio() < gadget_reserve_ratio:
		return

	var scanner_range: float = maxf(avatar_profile.scanner_range, 40.0)
	var nearest_opponent: KineticBot = _bot.get_nearest_opponent(scanner_range)
	if nearest_opponent == null:
		return

	var dist_to_opponent: float = _bot.global_position.distance_to(nearest_opponent.global_position)
	var disrupt_weight: float = avatar_profile.get_weight("disrupt_opponent", 0.5)
	var evade_weight: float = avatar_profile.get_weight(
		"evade_crowded_zones",
		avatar_profile.get_weight("evade", 0.5)
	)

	if not is_retreating and dist_to_opponent < min_safe_distance and disrupt_weight >= 0.60:
		_bot.gadget_controller.use_kinetic_beam(nearest_opponent)
	elif (is_retreating or current_state == TacticalState.RECHARGE_SYNC or evade_weight >= 0.65) and dist_to_opponent <= min_safe_distance * 1.25:
		_bot.gadget_controller.deploy_light_barrier(nearest_opponent)
	elif dist_to_opponent <= min_safe_distance * 1.35 and disrupt_weight >= 0.45:
		_bot.gadget_controller.use_logic_scramble(nearest_opponent)


func _execute_tennis_reflex_mode() -> void:
	_set_state(TacticalState.TENNIS_REFLEX)
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var balls: Array[Node] = tree.get_nodes_in_group("tennis_balls")
	var ball: Node2D = balls[0] as Node2D if (not balls.is_empty() and balls[0] is Node2D) else null
	var is_left_team: bool = _bot.team_id == 0
	var base_defend_x: float = 175.0 if is_left_team else 977.0

	if ball == null or not is_instance_valid(ball) or ball.get("is_waiting_serve") == true:
		_bot.move_to_target(Vector2(base_defend_x, 320.0))
		return

	var ball_dir_var: Variant = ball.get("move_direction")
	var ball_dir: Vector2 = ball_dir_var as Vector2 if ball_dir_var is Vector2 else Vector2.RIGHT
	var ball_speed: float = float(ball.get("current_speed"))
	var approaching: bool = (ball_dir.x < 0.0) if is_left_team else (ball_dir.x > 0.0)

	var target_x: float = base_defend_x
	var target_y: float = 320.0
	if approaching:
		# Advance toward net on slow drop shots so the robot reaches the ball cleanly
		if ball_speed < 200.0:
			if is_left_team:
				target_x = clampf(minf(ball.global_position.x + 12.0, 505.0), 110.0, 505.0)
			else:
				target_x = clampf(maxf(ball.global_position.x - 12.0, 647.0), 647.0, 1042.0)
		target_y = _predict_ball_intercept(ball, target_x)
	else:
		target_y = lerpf(320.0, ball.global_position.y, 0.45)

	target_y = clampf(target_y, 92.0, 548.0)
	_bot.move_to_target(Vector2(target_x, target_y))
	_update_tennis_return_angle(is_left_team)


func _predict_ball_intercept(ball: Node2D, target_x: float) -> float:
	var ball_dir_var: Variant = ball.get("move_direction")
	var dir: Vector2 = ball_dir_var as Vector2 if ball_dir_var is Vector2 else Vector2.RIGHT
	if absf(dir.x) < 0.05:
		return ball.global_position.y

	var travel_dist: float = (target_x - ball.global_position.x) / dir.x
	if travel_dist <= 0.0:
		return ball.global_position.y

	var min_y: float = 70.0
	var max_y: float = 570.0
	var span: float = max_y - min_y
	var raw_y: float = ball.global_position.y + dir.y * travel_dist - min_y
	var wrapped: float = fposmod(raw_y, span * 2.0)
	if wrapped > span:
		wrapped = span * 2.0 - wrapped
	return min_y + wrapped


func _update_tennis_return_angle(is_left_team: bool) -> void:
	if _bot.tennis_baton == null:
		return

	var shot_mode: String = str(_bot.tennis_baton.get("tactical_shot_mode"))
	var opponent: KineticBot = _bot.get_nearest_opponent(1400.0)
	var opp_y: float = opponent.global_position.y if opponent != null else 320.0
	var open_corner_y: float = 510.0 if opp_y < 320.0 else 130.0
	var aim_pos: Vector2 = Vector2(960.0 if is_left_team else 192.0, open_corner_y)

	if shot_mode == "TENNIS_MIRROR_AIM":
		var best_mirror: Node2D = null
		for m: Node in get_tree().get_nodes_in_group("tennis_speed_mirrors"):
			if not (m is Node2D) or not is_instance_valid(m):
				continue
			if int(m.get("current_mode")) == 0:
				best_mirror = m as Node2D
				break
			if best_mirror == null:
				best_mirror = m as Node2D
		if best_mirror != null:
			aim_pos = best_mirror.global_position
	elif shot_mode == "TENNIS_SMASH":
		_bot.tennis_baton.set("swing_power", 1.60)
		aim_pos.y = lerpf(320.0, open_corner_y, 0.55)
	elif shot_mode == "TENNIS_CROSS":
		_bot.tennis_baton.set("swing_power", 1.25)
		aim_pos = Vector2(880.0 if is_left_team else 272.0, 525.0 if _bot.global_position.y < 320.0 else 115.0)
	else:
		_bot.tennis_baton.set("swing_power", 1.15)

	var dir_to_aim: Vector2 = _bot.global_position.direction_to(aim_pos)
	var signed_deg: float = clampf(rad_to_deg(atan2(dir_to_aim.y, maxf(absf(dir_to_aim.x), 0.15))), -34.0, 34.0)
	_bot.tennis_baton.set("aim_angle_deg", signed_deg)


func _execute_recharge_sync() -> void:
	_set_state(TacticalState.RECHARGE_SYNC)
	var station := _find_nearest_recharge_station()
	if station != null:
		var distance := _bot.global_position.distance_to(station.global_position)
		if distance <= 125.0:
			_bot.stop_movement()
			_bot.recharge_sync(avatar_profile.sync_recovery_rate * tick_interval)
		else:
			_bot.move_to_target(station.global_position)
	else:
		_bot.stop_movement()
		_bot.recharge_sync(avatar_profile.sync_recovery_rate * 0.5 * tick_interval)


func _execute_evade_hazard(rival: Node2D, can_use_gadget: bool = true) -> void:
	_set_state(TacticalState.EVADE_HAZARD)
	var away_dir := rival.global_position.direction_to(_bot.global_position)
	if away_dir.length_squared() < 0.001:
		away_dir = Vector2.RIGHT
	var strafe := Vector2(-away_dir.y, away_dir.x) * 0.35
	var evade_dir := (away_dir + strafe).normalized()
	var min_safe_distance := maxf(avatar_profile.get_threshold("min_opponent_safe_distance", 160.0), 90.0)
	var evade_distance := clampf(maxf(min_safe_distance, avatar_profile.scanner_range * 0.45), 110.0, 240.0)
	var evade_target := _bot.global_position + evade_dir * evade_distance
	_bot.move_to_target(evade_target)
	if can_use_gadget:
		_try_preferred_gadget(rival)


func _try_preferred_gadget(target: Node2D) -> void:
	for i in range(avatar_profile.preferred_gadgets.size()):
		if _bot.activate_gadget(avatar_profile.preferred_gadgets[i], target):
			return
	_bot.activate_gadget(avatar_profile.primary_gadget_id, target)


func _execute_seek_data_node(data_node: Node2D) -> void:
	_set_state(TacticalState.COLLECT_DATA)
	if data_node is ArenaDataNode:
		_bot.move_to_target(data_node.global_position)
		return

	var target_pos: Vector2 = data_node.global_position
	if data_node.has_method("get_gather_position"):
		target_pos = data_node.call("get_gather_position")

	if _bot.has_method("command_gather"):
		var already_gathering: bool = _bot.has_method("is_gathering_node") and bool(_bot.call("is_gathering_node", data_node))
		var already_returning: bool = _bot.has_method("is_returning_data") and bool(_bot.call("is_returning_data"))
		if not already_gathering and not already_returning:
			_bot.call("command_gather", data_node)
		return

	var distance := _bot.global_position.distance_to(target_pos)
	if distance > 48.0:
		_bot.move_to_target(target_pos)
	else:
		_bot.stop_movement()
		if _gather_cooldown <= 0.0 and data_node.has_method("gather"):
			_gather_cooldown = 1.0
			var captured := int(data_node.call("gather", 10))
			if captured > 0:
				var bus := get_node_or_null("/root/TelemetryBus")
				if bus != null:
					bus.emit_signal("data_node_captured", _bot.team_id, captured)


func _scan_rivals() -> Array[Node2D]:
	var rivals: Array[Node2D] = []
	var scan_range_sq := avatar_profile.scanner_range * avatar_profile.scanner_range
	var seen: Dictionary = {}

	var candidates: Array[Node] = []
	candidates.append_array(get_tree().get_nodes_in_group("kinetic_bots"))
	candidates.append_array(get_tree().get_nodes_in_group("selectable"))

	for candidate in candidates:
		if not candidate is Node2D or candidate == _bot:
			continue
		var node := candidate as Node2D
		var id_key := node.get_instance_id()
		if seen.has(id_key):
			continue
		seen[id_key] = true

		var candidate_team := int(node.get("team_id"))
		if candidate_team < 0 or candidate_team == _bot.team_id:
			continue
		if node.get("auto_patrol") == true or node.get("is_in_standby") == true or node.get("is_benched") == true:
			continue

		if _bot.global_position.distance_squared_to(node.global_position) <= scan_range_sq:
			rivals.append(node)

	return rivals


func _find_nearest_node(nodes: Array[Node2D]) -> Node2D:
	var nearest: Node2D = null
	var nearest_dist_sq := INF
	for node in nodes:
		if not is_instance_valid(node):
			continue
		var dist_sq := _bot.global_position.distance_squared_to(node.global_position)
		if dist_sq < nearest_dist_sq:
			nearest_dist_sq = dist_sq
			nearest = node
	return nearest


func _find_nearest_data_node() -> Node2D:
	var candidates: Array[Node2D] = []
	var seen: Dictionary = {}
	var nodes: Array[Node] = []
	nodes.append_array(get_tree().get_nodes_in_group("data_nodes"))
	nodes.append_array(get_tree().get_nodes_in_group("resources"))

	for item in nodes:
		if not item is Node2D or not item.has_method("get_remaining_amount"):
			continue
		var node := item as Node2D
		var key := node.get_instance_id()
		if seen.has(key):
			continue
		seen[key] = true
		if int(node.call("get_remaining_amount")) > 0:
			candidates.append(node)

	return _find_nearest_node(candidates)


func _execute_control_prism(prism: Node2D) -> void:
	_set_state(TacticalState.CONTROL_MIRROR)
	var distance := _bot.global_position.distance_to(prism.global_position)
	if distance > 28.0:
		_bot.move_to_target(prism.global_position)
	else:
		_bot.stop_movement()
		if prism.has_method("tune_prism"):
			prism.call("tune_prism", _bot.team_id, 24.0)


func _find_best_prism_mirror() -> Node2D:
	var candidates: Array[Node2D] = []
	for item in get_tree().get_nodes_in_group("prism_mirrors"):
		if not item is Node2D or not is_instance_valid(item):
			continue
		var prism := item as Node2D
		var controlling_var: Variant = prism.get("controlling_team_id")
		var owner_id: int = int(controlling_var) if controlling_var != null else int(prism.get("owner_team_id"))
		var progress := float(prism.get("control_progress"))
		if owner_id != _bot.team_id or progress < 100.0:
			candidates.append(prism)
	return _find_nearest_node(candidates)


func _get_all_prism_mirrors() -> Array[Node2D]:
	var mirrors: Array[Node2D] = []
	for item: Node in get_tree().get_nodes_in_group("prism_mirrors"):
		if item is Node2D and is_instance_valid(item):
			mirrors.append(item as Node2D)
	return mirrors


func _find_nearest_recharge_station() -> Node2D:
	var stations: Array[Node2D] = []
	var seen: Dictionary = {}
	var nodes: Array[Node] = []
	nodes.append_array(get_tree().get_nodes_in_group("energy_pads"))
	nodes.append_array(get_tree().get_nodes_in_group("recharge_stations"))
	nodes.append_array(get_tree().get_nodes_in_group("buildings"))

	for item: Node in nodes:
		if not item is Node2D:
			continue
		var node: Node2D = item as Node2D
		var key: int = node.get_instance_id()
		if seen.has(key):
			continue
		seen[key] = true
		var station_team: Variant = node.get("team_id")
		var is_open_or_friendly: bool = station_team == null or int(station_team) < 0 or int(station_team) == _bot.team_id
		if is_open_or_friendly and node.get("is_in_standby") != true:
			stations.append(node)

	return _find_nearest_node(stations)


func _set_state(new_state: TacticalState) -> void:
	current_state = new_state
	if _last_reported_state != int(new_state):
		_last_reported_state = int(new_state)
		var bus: Node = get_node_or_null("/root/TelemetryBus")
		if bus != null and _bot != null:
			var state_name: String = TacticalState.keys()[int(current_state)]
			bus.emit_signal("agent_state_changed", _bot.get_unit_id(), state_name)
			bus.emit_signal("avatar_decision_made", _bot.get_unit_id(), state_name)
