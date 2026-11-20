extends KineticBot

## Tactical arena unit extending KineticBot.
## Uses BotVisualRenderer for procedural Cyber-Olympics rendering and delegates
## autonomous state decisions to AgentBrain.

enum State { IDLE, MOVE, ATTACK, GATHERING, RETURNING_TO_BASE }

const SCAN_INTERVAL: float = 0.25

@export var attack_range: float = 110.0
@export var attack_damage: float = 10.0
@export var attack_cooldown: float = 1.0
@export var combat_enabled: bool = true
@export var unit_size: Vector2 = Vector2(44.0, 44.0)
@export var unit_color: Color = Color(0.0, 0.94, 1.0)
@export_enum("architect", "ghost", "dynamo", "spider", "scorpion")
var archetype_id: String = "architect"
@export_enum("Ambulance", "Police", "Civilian Sedan", "Taxi") var vehicle_type: String = "Ambulance"
@export var cyber_avatar_visuals: bool = true
@export var gather_amount: int = 12
@export var gather_interval: float = 0.9
@export var carry_capacity: int = 60
@export var gather_range: float = 48.0
@export var deposit_range: float = 110.0
@export var auto_patrol: bool = false
@export var patrol_waypoints: PackedVector2Array = PackedVector2Array()
@export var patrol_move_duration: float = 2.2
@export var patrol_stop_duration: float = 1.5
@export var auto_resource_transport: bool = false
@export var autonomous_brain: bool = true

var current_state: State = State.IDLE
var target_position: Vector2 = Vector2.ZERO
var target_enemy: Node2D
var target_resource: Node2D
var target_base: Node2D
var attack_timer: float = 0.0
var scan_timer: float = 0.0
var gather_timer: float = 0.0
var carried_resources: int = 0
var _last_navigation_target: Vector2 = Vector2(INF, INF)
var _selected: bool = false
var _patrol_index: int = 0
var _patrol_paused: bool = false
var _patrol_timer: float = 0.0
var _resource_scan_timer: float = 0.0

@onready var navigation_agent: NavigationAgent2D = $NavigationAgent2D
@onready var vehicle_sprite: Sprite2D = $Sprite2D
@onready var health_bar: Node2D = $HealthBar
@onready var agent_brain: AgentBrain = get_node_or_null("AgentBrain") as AgentBrain


func _ready() -> void:
	avatar_id = archetype_id
	super._ready()
	add_to_group("selectable")

	if vehicle_sprite != null:
		vehicle_sprite.visible = false
	if health_bar != null:
		health_bar.visible = false

	if agent_brain != null:
		agent_brain.brain_enabled = autonomous_brain and not auto_patrol
		var chosen_key: String = archetype_id
		if team_id == 2 and chosen_key == "architect" and vehicle_type == "Police":
			chosen_key = "dynamo"
			archetype_id = chosen_key
			avatar_id = chosen_key
		agent_brain.archetype_key = chosen_key
		agent_brain.set_avatar_profile(
			AvatarProfile.load_from_json(agent_brain.archetypes_json_path, chosen_key)
		)

	_refresh_sync_visuals()
	if auto_patrol:
		_initialize_patrol()
	if auto_resource_transport:
		combat_enabled = false
	queue_redraw()


func _process(_delta: float) -> void:
	if visual_renderer != null:
		visual_renderer.is_selected = _selected
		visual_renderer.carried_data = carried_resources
	queue_redraw()


func _initialize_patrol() -> void:
	if patrol_waypoints.is_empty():
		patrol_waypoints = PackedVector2Array(
			[
				_clamp_to_navigation_bounds(global_position + Vector2(264.0, 132.0)),
				_clamp_to_navigation_bounds(global_position - Vector2(264.0, 132.0)),
			]
		)
	_patrol_index = 0
	_patrol_paused = false
	_patrol_timer = maxf(patrol_move_duration, 0.2)
	target_position = _clamp_to_navigation_bounds(patrol_waypoints[_patrol_index])
	_last_navigation_target = Vector2(INF, INF)
	_set_navigation_target(target_position)
	current_state = State.MOVE


func _physics_process(delta: float) -> void:
	_process_chassis_timers(delta)
	if is_benched:
		_process_bench(delta)
		return
	if is_in_standby:
		_process_standby(delta)
		_update_visual_rotation(delta)
		return

	if is_in_tennis_mode:
		var target_pos_clamped: Vector2 = Vector2(global_position.x, tennis_target_position.y)
		var tennis_dir: Vector2 = global_position.direction_to(target_pos_clamped)
		var tennis_dist: float = global_position.distance_to(target_pos_clamped)
		if tennis_dist > 4.0:
			velocity = velocity.move_toward(tennis_dir * get_effective_speed(), acceleration * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, acceleration * delta)
		move_and_slide()
		_update_visual_rotation(delta)
		return

	if attack_timer > 0.0:
		attack_timer -= delta

	if auto_patrol and current_state in [State.IDLE, State.MOVE]:
		_process_auto_patrol(delta)
		_update_visual_rotation(delta)
		return

	if auto_resource_transport and current_state == State.IDLE:
		_process_auto_resource_transport(delta)

	var brain_active: bool = agent_brain != null and agent_brain.brain_enabled
	if combat_enabled and current_state == State.IDLE and not brain_active and not _has_navigation_order:
		scan_timer -= delta
		if scan_timer <= 0.0:
			scan_timer = SCAN_INTERVAL
			target_enemy = _find_nearest_enemy()
			if is_instance_valid(target_enemy):
				current_state = State.ATTACK
	elif not combat_enabled and current_state == State.ATTACK:
		target_enemy = null
		velocity = Vector2.ZERO
		current_state = State.IDLE

	match current_state:
		State.IDLE:
			if _has_navigation_order:
				_process_chassis_navigation(delta)
			else:
				velocity = _repulsion_velocity
				if velocity.length_squared() > 1.0:
					move_and_slide()
		State.MOVE:
			_process_movement()
		State.ATTACK:
			_process_combat()
		State.GATHERING:
			_process_gathering(delta)
		State.RETURNING_TO_BASE:
			_process_returning_to_base()

	_update_visual_rotation(delta)


func _process_auto_patrol(delta: float) -> void:
	if patrol_waypoints.is_empty():
		_initialize_patrol()
		return

	_patrol_timer -= delta
	if _patrol_paused:
		velocity = Vector2.ZERO
		current_state = State.IDLE
		if _patrol_timer <= 0.0:
			_patrol_paused = false
			_patrol_timer = maxf(patrol_move_duration, 0.2)
			target_position = _clamp_to_navigation_bounds(patrol_waypoints[_patrol_index])
			_last_navigation_target = Vector2(INF, INF)
			_set_navigation_target(target_position)
			current_state = State.MOVE
		return

	current_state = State.MOVE
	var waypoint: Vector2 = _clamp_to_navigation_bounds(patrol_waypoints[_patrol_index])
	if global_position.distance_to(waypoint) <= 28.0:
		_patrol_index = (_patrol_index + 1) % patrol_waypoints.size()
		_patrol_paused = true
		_patrol_timer = maxf(patrol_stop_duration, 0.2)
		velocity = Vector2.ZERO
		current_state = State.IDLE
		return

	if _patrol_timer <= 0.0:
		_patrol_paused = true
		_patrol_timer = maxf(patrol_stop_duration, 0.2)
		velocity = Vector2.ZERO
		current_state = State.IDLE
		return

	_move_toward_navigation_target(waypoint)


func _process_auto_resource_transport(delta: float) -> void:
	_resource_scan_timer -= delta
	if _resource_scan_timer > 0.0:
		return
	_resource_scan_timer = 1.0

	var nearest_cave: Node2D
	var nearest_distance: float = INF
	for cave: Node in get_tree().get_nodes_in_group("caves"):
		if (
			not cave is Node2D
			or not cave.has_method("get_remaining_amount")
			or not cave.has_method("gather")
			or int(cave.call("get_remaining_amount")) <= 0
		):
			continue

		var cave_node: Node2D = cave as Node2D
		var distance: float = global_position.distance_squared_to(cave_node.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_cave = cave_node

	if is_instance_valid(nearest_cave):
		command_gather(nearest_cave)


func set_benched(
	benched: bool,
	target_bench_pos: Vector2 = Vector2.ZERO,
	ring_entry_pos: Vector2 = Vector2.ZERO
) -> void:
	super.set_benched(benched, target_bench_pos, ring_entry_pos)
	current_state = State.IDLE
	target_enemy = null
	target_resource = null
	target_base = null
	_last_navigation_target = Vector2(INF, INF)
	if benched:
		set_selected(false)
	if agent_brain != null:
		agent_brain.set_manual_override(false)
		agent_brain.brain_enabled = (not benched) and autonomous_brain and not auto_patrol


func notify_manual_order() -> void:
	if agent_brain != null:
		agent_brain.set_manual_override(true)


func is_gathering_node(node: Node2D) -> bool:
	return current_state == State.GATHERING and target_resource == node


func is_returning_data() -> bool:
	return current_state == State.RETURNING_TO_BASE


func apply_avatar_profile(profile: AvatarProfile) -> void:
	super.apply_avatar_profile(profile)
	if profile != null:
		archetype_id = profile.archetype_id
		avatar_id = profile.archetype_id
		var colors: Dictionary = TeamPalette.get_team_colors(team_id)
		unit_color = colors["primary"] as Color
		_refresh_sync_visuals()
		queue_redraw()
	if agent_brain != null and profile != null:
		agent_brain.avatar_profile = profile
		agent_brain.archetype_key = profile.archetype_id
		var profile_tick: float = profile.get_base_stat("decision_tick_rate", agent_brain.tick_interval)
		agent_brain.tick_interval = clampf(profile_tick, 0.05, 1.0)
		agent_brain.sync_tick_timer()


func command_move(pos: Vector2) -> void:
	if is_in_standby:
		return
	_has_navigation_order = false
	auto_patrol = false
	target_enemy = null
	target_resource = null
	target_base = null
	_last_navigation_target = Vector2(INF, INF)
	target_position = _clamp_to_navigation_bounds(pos)
	_set_navigation_target(target_position)
	current_state = State.MOVE


func move_to(pos: Vector2) -> void:
	command_move(pos)


func move_to_target(target_pos: Vector2) -> void:
	if is_in_standby:
		return
	target_enemy = null
	target_resource = null
	target_base = null
	current_state = State.IDLE
	super.move_to_target(target_pos)


func command_attack(enemy: Node2D) -> void:
	if is_in_standby or not combat_enabled:
		return
	if not is_instance_valid(enemy) or (not enemy.has_method("modify_sync") and not enemy.has_method("take_damage")):
		return
	if int(enemy.get("team_id")) == team_id or enemy.get("is_in_standby") == true:
		return

	_has_navigation_order = false
	auto_patrol = false
	target_enemy = enemy
	target_resource = null
	target_base = null
	_last_navigation_target = Vector2(INF, INF)
	current_state = State.ATTACK


func command_gather(resource: Node2D) -> void:
	if is_in_standby:
		return
	if not is_instance_valid(resource):
		return
	if not resource.is_in_group("resources") and not resource.is_in_group("data_nodes"):
		return
	if not resource.has_method("gather") or not resource.has_method("get_remaining_amount"):
		return

	_has_navigation_order = false
	auto_patrol = false
	target_enemy = null
	target_resource = resource
	target_base = null
	gather_timer = 0.0
	_last_navigation_target = Vector2(INF, INF)
	_set_navigation_target(_get_resource_gather_position(resource))
	current_state = State.GATHERING


func set_selected(selected: bool) -> void:
	_selected = selected
	if visual_renderer != null:
		visual_renderer.is_selected = selected
	queue_redraw()


func get_selection_rect() -> Rect2:
	return Rect2(global_position - unit_size * 0.5, unit_size)


func get_resource_interaction_rect() -> Rect2:
	return get_selection_rect()


func get_navigation_bounds() -> Rect2:
	return get_selection_rect()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var colors: Dictionary = TeamPalette.get_team_colors(team_id)
	var label_color: Color = colors["glow"] as Color
	if is_in_standby:
		label_color = Color(1.0, 0.78, 0.25)

	var bus: Node = _get_telemetry_bus()
	var is_ar: bool = bus != null and bool(bus.call("is_arabic"))
	var tag: String = ""
	if is_benched:
		tag = ("احتياط" if is_ar else "BENCH") if not is_in_standby else (
			("شحن %.1fث" if is_ar else "RECOVER %.1fs") % standby_timer
		)
	elif is_in_standby:
		tag = ("سكون %.1fث" if is_ar else "STANDBY %.1fs") % standby_timer
	elif agent_brain != null:
		var state_name: String = agent_brain.get_state_name()
		tag = _localize_state_name(state_name, is_ar)
	else:
		tag = avatar_id.to_upper()

	var full_tag: String = "%s • Lv.%d" % [tag, bot_level]
	draw_string(font, Vector2(-60.0, 36.0), full_tag, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 10, label_color)


func _localize_state_name(state_name: String, is_ar: bool) -> String:
	if not is_ar:
		return state_name
	match state_name:
		"IDLE":
			return "خامل"
		"COLLECT_DATA", "SEEK_DATA_NODE":
			return "جمع بيانات"
		"CONTROL_MIRROR", "CONTROL_PRISM":
			return "ضبط منشور"
		"RECHARGE_SYNC":
			return "شحن التزامن"
		"EVADE_HAZARD":
			return "مراوغة"
		"STANDBY":
			return "إعادة معايرة"
		_:
			return state_name


func _process_movement() -> void:
	if navigation_agent.is_navigation_finished():
		velocity = Vector2.ZERO
		current_state = State.IDLE
		if agent_brain != null:
			agent_brain.set_manual_override(false)
		return

	var next_position: Vector2 = navigation_agent.get_next_path_position()
	var direction: Vector2 = global_position.direction_to(next_position)
	velocity = direction * get_effective_speed() + _repulsion_velocity
	move_and_slide()


func _process_combat() -> void:
	if (
		not is_instance_valid(target_enemy)
		or int(target_enemy.get("team_id")) == team_id
		or target_enemy.get("is_in_standby") == true
	):
		target_enemy = _find_nearest_enemy()
		if not is_instance_valid(target_enemy):
			current_state = State.IDLE
			velocity = Vector2.ZERO
			if agent_brain != null:
				agent_brain.set_manual_override(false)
			return

	var distance: float = _get_distance_to_node(target_enemy)
	if distance > attack_range:
		_move_toward_navigation_target(target_enemy.global_position)
	elif attack_timer <= 0.0:
		velocity = Vector2.ZERO
		attack_target()
		attack_timer = attack_cooldown
	else:
		velocity = Vector2.ZERO


func _process_gathering(delta: float) -> void:
	if not is_instance_valid(target_resource):
		_return_or_idle()
		return

	var gather_position: Vector2 = _get_resource_gather_position(target_resource)
	if global_position.distance_to(gather_position) > gather_range:
		_move_toward_navigation_target(gather_position)
		return

	velocity = Vector2.ZERO
	gather_timer -= delta
	if gather_timer > 0.0:
		return

	gather_timer = gather_interval
	var gathered: int = int(
		target_resource.call("gather", mini(gather_amount, carry_capacity - carried_resources))
	)
	carried_resources += gathered

	if (
		carried_resources >= carry_capacity
		or int(target_resource.call("get_remaining_amount")) <= 0
	):
		_return_or_idle()


func _get_resource_gather_position(resource: Node2D) -> Vector2:
	if resource.has_method("get_gather_position"):
		return resource.call("get_gather_position")
	return resource.global_position


func _return_or_idle() -> void:
	if is_instance_valid(target_resource) and int(target_resource.call("get_remaining_amount")) <= 0:
		target_resource = null

	if carried_resources > 0:
		target_base = _find_nearest_friendly_building()
		if is_instance_valid(target_base):
			current_state = State.RETURNING_TO_BASE
			_last_navigation_target = Vector2(INF, INF)
			_set_navigation_target(target_base.global_position)
			return

	target_resource = null
	current_state = State.IDLE
	if agent_brain != null:
		agent_brain.set_manual_override(false)


func _process_returning_to_base() -> void:
	if not is_instance_valid(target_base):
		target_base = _find_nearest_friendly_building()
		if not is_instance_valid(target_base):
			velocity = Vector2.ZERO
			current_state = State.IDLE
			if agent_brain != null:
				agent_brain.set_manual_override(false)
			return

	var distance: float = _get_distance_to_node(target_base)
	if distance <= deposit_range:
		velocity = Vector2.ZERO
		var uploaded_points: int = carried_resources
		var manager: Node = get_tree().get_first_node_in_group("game_manager")
		if is_instance_valid(manager) and manager.has_method("add_resources") and team_id == 1:
			manager.call("add_resources", uploaded_points)

		var bus: Node = _get_telemetry_bus()
		if bus != null and uploaded_points > 0:
			bus.emit_signal("data_node_captured", team_id, uploaded_points)
			bus.emit_signal("score_updated", team_id, uploaded_points)

		carried_resources = 0
		target_base = null
		if is_instance_valid(target_resource) and int(target_resource.call("get_remaining_amount")) > 0:
			gather_timer = 0.0
			_last_navigation_target = Vector2(INF, INF)
			_set_navigation_target(_get_resource_gather_position(target_resource))
			current_state = State.GATHERING
		else:
			target_resource = null
			current_state = State.IDLE
			if agent_brain != null:
				agent_brain.set_manual_override(false)
		return

	_move_toward_navigation_target(target_base.global_position)


func _get_distance_to_node(node: Node2D) -> float:
	if not is_instance_valid(node):
		return INF

	var rect: Rect2 = Rect2(node.global_position, Vector2.ZERO)
	if node.has_method("get_selection_rect"):
		rect = node.call("get_selection_rect")
	elif node.has_method("get_navigation_bounds"):
		rect = node.call("get_navigation_bounds")
	elif node.has_method("get_interaction_rect"):
		rect = node.call("get_interaction_rect")
	else:
		return global_position.distance_to(node.global_position)

	var closest_point: Vector2 = Vector2(
		clampf(global_position.x, rect.position.x, rect.end.x),
		clampf(global_position.y, rect.position.y, rect.end.y)
	)
	return global_position.distance_to(closest_point)


func _find_nearest_friendly_building() -> Node2D:
	var nearest_building: Node2D
	var nearest_distance: float = INF

	var candidates: Array[Node] = []
	candidates.append_array(get_tree().get_nodes_in_group("energy_pads"))
	candidates.append_array(get_tree().get_nodes_in_group("recharge_stations"))
	candidates.append_array(get_tree().get_nodes_in_group("buildings"))

	for building: Node in candidates:
		if not building is Node2D:
			continue
		var b_team: Variant = building.get("team_id")
		if b_team != null and int(b_team) != team_id and int(b_team) >= 0:
			continue
		if building.get("is_in_standby") == true:
			continue

		var b_node: Node2D = building as Node2D
		var distance: float = global_position.distance_squared_to(b_node.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_building = b_node

	return nearest_building


func _move_toward_navigation_target(target: Vector2) -> void:
	_set_navigation_target(target)
	var next_position: Vector2 = target
	if not navigation_agent.is_navigation_finished():
		next_position = navigation_agent.get_next_path_position()

	var direction: Vector2 = global_position.direction_to(next_position)
	if direction.length_squared() < 0.001:
		velocity = _repulsion_velocity
		if velocity.length_squared() > 1.0:
			move_and_slide()
		return

	velocity = direction * get_effective_speed() + _repulsion_velocity
	move_and_slide()


func _set_navigation_target(target: Vector2) -> void:
	if _last_navigation_target.distance_squared_to(target) > 16.0:
		_last_navigation_target = target
		navigation_agent.target_position = target


func _clamp_to_navigation_bounds(candidate: Vector2) -> Vector2:
	var margin: Vector2 = unit_size * 0.5
	return Vector2(
		clampf(
			candidate.x,
			navigation_bounds.position.x + margin.x,
			navigation_bounds.end.x - margin.x
		),
		clampf(
			candidate.y,
			navigation_bounds.position.y + margin.y,
			navigation_bounds.end.y - margin.y
		)
	)


func _find_nearest_enemy() -> Node2D:
	var nearest_enemy: Node2D
	var nearest_distance: float = INF

	var candidates: Array[Node] = []
	candidates.append_array(get_tree().get_nodes_in_group("selectable"))
	candidates.append_array(get_tree().get_nodes_in_group("buildings"))

	for candidate: Node in candidates:
		if not candidate is Node2D or candidate == self:
			continue
		if not candidate.has_method("modify_sync") and not candidate.has_method("take_damage"):
			continue

		var enemy: Node2D = candidate as Node2D
		var enemy_team: int = int(enemy.get("team_id"))
		if (
			enemy_team < 0
			or enemy_team == team_id
			or enemy.get("auto_patrol") == true
			or enemy.get("is_in_standby") == true
			or enemy.get("is_benched") == true
		):
			continue

		var distance: float = global_position.distance_squared_to(enemy.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_enemy = enemy

	return nearest_enemy


func attack_target() -> void:
	if not combat_enabled or is_in_standby:
		return
	if is_instance_valid(target_enemy):
		if target_enemy.has_method("modify_sync"):
			target_enemy.call("modify_sync", -attack_damage)
		elif target_enemy.has_method("take_damage"):
			target_enemy.call("take_damage", attack_damage)


func _update_health_bar() -> void:
	_refresh_sync_visuals()
