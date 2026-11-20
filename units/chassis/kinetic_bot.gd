class_name KineticBot
extends CharacterBody2D

## Physics, navigation, sync-level recalibration, and gadget execution chassis.
## Automatically attaches a procedural BotVisualRenderer child and aligns its rotation
## smoothly with movement velocity.

const DEFAULT_STANDBY_DURATION: float = 5.0
const ROTATION_LERP_SPEED: float = 12.0

signal sync_changed(current_sync: float, max_sync: float)
signal entered_standby(duration: float)
signal recalibrated

@export var unit_id: String = "bot_01"
@export var team_id: int = 0
@export var avatar_id: String = "architect"
@export var is_player_controlled_ai: bool = false
@export var direct_player_control: bool = false
@export_range(0.5, 2.5, 0.25) var power_throttle: float = 1.0
@export var max_sync: float = 100.0
@export var speed: float = 65.0
@export var acceleration: float = 210.0
@export var sync_recovery_rate: float = 6.0
@export var energy_efficiency: float = 1.0
@export var standby_duration: float = DEFAULT_STANDBY_DURATION
@export var navigation_bounds: Rect2 = Rect2(-1400.0, -100.0, 2800.0, 1500.0)
@export var gadget_params: Dictionary = {
	"cooldown": 2.0,
	"range": 165.0,
	"sync_drain": 16.0,
	"sync_boost": 14.0,
	"push_force": 220.0,
}

var sync_level: float = 100.0
# Compatibility aliases kept synchronized with sync_level/max_sync for existing save schemas.
var max_health: float = 100.0
var current_health: float = 100.0

var is_in_standby: bool = false
var is_benched: bool = false
var bench_position: Vector2 = Vector2.ZERO
var xp_points: int = 0
var bot_level: int = 1
var standby_timer: float = 0.0
var speed_multiplier: float = 1.0
var gadget_cooldown_timer: float = 0.0
var external_push_velocity: Vector2 = Vector2.ZERO
var visual_renderer: BotVisualRenderer
var gadget_controller: GadgetController
var motion_trail: MotionRibbonTrail
var tennis_baton: Node2D
## متغيرات حركة التنس
var tennis_target_position: Vector2 = Vector2.ZERO
var is_in_tennis_mode: bool = false

var _overclock_timer: float = 0.0
var _shield_timer: float = 0.0
var _scramble_timer: float = 0.0
var _scramble_speed_factor: float = 0.55
var _repulsion_velocity: Vector2 = Vector2.ZERO
var _has_navigation_order: bool = false
var _last_bot_nav_target: Vector2 = Vector2(INF, INF)
var _manual_move_input: Vector2 = Vector2.ZERO
var _last_manual_aim: Vector2 = Vector2.RIGHT

@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D") as NavigationAgent2D
@onready var sync_bar: Node2D = get_node_or_null("HealthBar") as Node2D


func _ready() -> void:
	add_to_group("kinetic_bots")
	max_sync = maxf(max_sync, 1.0)
	max_health = max_sync
	sync_level = clampf(sync_level, 0.0, max_sync)
	current_health = sync_level

	_ensure_visual_renderer()
	_ensure_gadget_controller()
	_ensure_motion_trail()
	_ensure_tennis_baton()
	_refresh_sync_visuals()
	_emit_unit_registered()
	_emit_sync_telemetry()


func _emit_unit_registered() -> void:
	var bus: Node = _get_telemetry_bus()
	if bus != null:
		bus.emit_signal("unit_registered", get_unit_id(), team_id, avatar_id)


func _ensure_visual_renderer() -> void:
	if visual_renderer == null:
		visual_renderer = get_node_or_null("BotVisualRenderer") as BotVisualRenderer
	if visual_renderer == null:
		visual_renderer = BotVisualRenderer.new()
		visual_renderer.name = "BotVisualRenderer"
		add_child(visual_renderer)
	visual_renderer.set_render_state(avatar_id, team_id, sync_level, max_sync, is_in_standby)


func _ensure_gadget_controller() -> void:
	if gadget_controller == null:
		gadget_controller = get_node_or_null("GadgetController") as GadgetController
	if gadget_controller == null:
		gadget_controller = GadgetController.new()
		gadget_controller.name = "GadgetController"
		add_child(gadget_controller)
	gadget_controller.bot = self


func _ensure_motion_trail() -> void:
	if motion_trail == null:
		motion_trail = get_node_or_null("MotionRibbonTrail") as MotionRibbonTrail
	if motion_trail == null:
		motion_trail = MotionRibbonTrail.new()
		motion_trail.name = "MotionRibbonTrail"
		add_child(motion_trail)
	motion_trail.bot = self
	motion_trail.update_trail_palette()


func _ensure_tennis_baton() -> void:
	if tennis_baton == null:
		tennis_baton = get_node_or_null("TennisRacketBaton") as Node2D
	if tennis_baton == null:
		var baton_script: Script = load("res://units/gadgets/tennis_racket_baton.gd") as Script
		if baton_script != null:
			tennis_baton = baton_script.new() as Node2D
			tennis_baton.name = "TennisRacketBaton"
			add_child(tennis_baton)


func set_tennis_baton_enabled(enabled: bool) -> void:
	_ensure_tennis_baton()
	if tennis_baton != null:
		tennis_baton.set("baton_enabled", enabled)
	if not enabled:
		is_in_tennis_mode = false


func _physics_process(delta: float) -> void:
	_process_chassis_timers(delta)
	if is_benched:
		_process_bench(delta)
		return
	if is_in_standby:
		_process_standby(delta)
		return

	if direct_player_control:
		if _manual_move_input.length_squared() > 0.01:
			_has_navigation_order = false
			var manual_speed: float = maxf(
				get_effective_speed() * (1.25 if is_in_tennis_mode else 2.2),
				(240.0 if is_in_tennis_mode else 175.0) * power_throttle
			)
			velocity = velocity.move_toward(
				_manual_move_input * manual_speed + _repulsion_velocity,
				maxf(acceleration * 4.5, 900.0) * delta
			)
			move_and_slide()
			global_position = _clamp_pos_to_bounds(global_position)
			_update_visual_rotation(delta)
			return
		elif not _has_navigation_order:
			velocity = velocity.move_toward(_repulsion_velocity, maxf(acceleration * 5.0, 1000.0) * delta)
			move_and_slide()
			global_position = _clamp_pos_to_bounds(global_position)
			_update_visual_rotation(delta)
			return

	if is_in_tennis_mode:
		# حساب الاتجاه نحو نقطة التنس المستهدفة (محور الحركة غالباً عمودي Y في التنس)
		var target_pos_clamped: Vector2 = Vector2(global_position.x, tennis_target_position.y)
		var direction: Vector2 = global_position.direction_to(target_pos_clamped)
		var distance: float = global_position.distance_to(target_pos_clamped)

		# إذا كان الروبوت بعيداً عن الهدف، يتحرك بسرعة محسوبة، وإذا اقترب يهدأ ليتجنب الاهتزاز
		if distance > 4.0:
			var effective_speed: float = get_effective_speed()
			velocity = velocity.move_toward(direction * effective_speed, acceleration * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, acceleration * delta)

		move_and_slide()
		_update_visual_rotation(delta)
		return

	if _repulsion_velocity.length_squared() > 4.0 and not _has_navigation_order:
		velocity = _repulsion_velocity
		move_and_slide()
		_update_visual_rotation(delta)
		return

	if _has_navigation_order:
		_process_chassis_navigation(delta)
	_update_visual_rotation(delta)


func set_benched(
	benched: bool,
	target_bench_pos: Vector2 = Vector2.ZERO,
	ring_entry_pos: Vector2 = Vector2.ZERO
) -> void:
	var was_benched: bool = is_benched
	is_benched = benched
	if is_benched:
		bench_position = target_bench_pos
		stop_movement()
		_repulsion_velocity = Vector2.ZERO
		collision_layer = 0
		collision_mask = 0
	else:
		collision_layer = 2
		collision_mask = 1
		if ring_entry_pos != Vector2.ZERO:
			global_position = ring_entry_pos
		if was_benched:
			_overclock_timer = maxf(_overclock_timer, 1.5)
	_refresh_sync_visuals()


func grant_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp_points += amount
	var target_level: int = 1 + int(float(xp_points) / 100.0)
	while bot_level < target_level:
		bot_level += 1
		max_sync += 10.0
		max_health = max_sync
		sync_level = max_sync
		current_health = sync_level
		speed += 12.0
	_refresh_sync_visuals()
	_emit_sync_telemetry()


func _process_bench(delta: float) -> void:
	velocity = Vector2.ZERO
	if bench_position != Vector2.ZERO and global_position.distance_squared_to(bench_position) > 4.0:
		global_position = global_position.lerp(bench_position, clampf(delta * 8.0, 0.0, 1.0))
	if is_in_standby:
		standby_timer -= delta * 1.5
		if standby_timer <= 0.0:
			is_in_standby = false
			standby_timer = 0.0
			sync_level = max_sync
			current_health = sync_level
			_refresh_sync_visuals()
			_emit_sync_telemetry()
			recalibrated.emit()
			var bus: Node = _get_telemetry_bus()
			if bus != null:
				bus.emit_signal("unit_standby_toggled", get_unit_id(), false)
				bus.emit_signal("unit_recalibrated", get_unit_id())
	elif sync_level < max_sync:
		var prev_sync: float = sync_level
		sync_level = clampf(sync_level + 18.0 * delta, 0.0, max_sync)
		current_health = sync_level
		if not is_equal_approx(prev_sync, sync_level):
			_refresh_sync_visuals()
			_emit_sync_telemetry()


func _process_chassis_timers(delta: float) -> void:
	if gadget_cooldown_timer > 0.0:
		gadget_cooldown_timer = maxf(gadget_cooldown_timer - delta, 0.0)
	if _overclock_timer > 0.0:
		_overclock_timer = maxf(_overclock_timer - delta, 0.0)
	if _shield_timer > 0.0:
		_shield_timer = maxf(_shield_timer - delta, 0.0)
	if _scramble_timer > 0.0:
		_scramble_timer = maxf(_scramble_timer - delta, 0.0)
	if external_push_velocity.length_squared() > 1.0:
		external_push_velocity = external_push_velocity.move_toward(Vector2.ZERO, 650.0 * delta)
	else:
		external_push_velocity = Vector2.ZERO
	_repulsion_velocity = external_push_velocity

	if visual_renderer != null:
		visual_renderer.is_shielded = _shield_timer > 0.0
		visual_renderer.is_overclocked = _overclock_timer > 0.0 or power_throttle > 1.25

	if not is_in_standby and not is_benched and velocity.length_squared() > 4.0 and power_throttle > 1.0:
		var energy_drain_per_sec: float = 1.8 * pow(power_throttle, 2.2)
		modify_sync(-energy_drain_per_sec * delta)


func _update_visual_rotation(delta: float) -> void:
	if visual_renderer == null:
		return
	if velocity.length_squared() > 25.0:
		var target_angle: float = velocity.angle()
		visual_renderer.rotation = lerp_angle(
			visual_renderer.rotation,
			target_angle,
			clampf(delta * ROTATION_LERP_SPEED * get_turn_efficiency(), 0.0, 1.0)
		)


func get_unit_id() -> String:
	if unit_id.is_empty():
		return "%s_%d" % [name, get_instance_id()]
	if unit_id == "bot_01":
		return "%s_%s" % [unit_id, name]
	return unit_id


func get_sync_ratio() -> float:
	if max_sync <= 0.0:
		return 0.0
	return clampf(sync_level / max_sync, 0.0, 1.0)


func set_power_throttle(new_throttle: float) -> void:
	power_throttle = clampf(new_throttle, 0.5, 2.5)
	_refresh_sync_visuals()


## دالة تحديث السرعة وقوة الأداء بناءً على اختيار اللابتوب السفلي
func set_throttle(new_throttle: float) -> void:
	set_power_throttle(new_throttle)
	print("KineticBot: Power Throttle updated to: %.2fx" % power_throttle)


## دالة استقبال وتنفيذ الأوامر اللاسلكية المباشرة القادمة من أزرار اللمس
func execute_wireless_command(cmd_name: String) -> void:
	var brain: Node = get_node_or_null("AgentBrain")
	match cmd_name:
		"collect_data":
			print("Command Received: Collect Data Nodes")
			navigate_to_nearest_group("data_nodes")
			if brain != null and brain.has_method("issue_wireless_order"):
				brain.call("issue_wireless_order", "collect_data", 6.0)
		"control_mirror":
			print("Command Received: Align Prism Mirror")
			navigate_to_nearest_group("prism_mirrors")
			if brain != null and brain.has_method("issue_wireless_order"):
				brain.call("issue_wireless_order", "control_mirror", 6.0)
		"recharge_sync":
			print("Command Received: Retreat to Energy Pad")
			navigate_to_nearest_group("energy_pads")
			if brain != null and brain.has_method("issue_wireless_order"):
				brain.call("issue_wireless_order", "recharge_sync", 6.0)
		"virtual_weapon_push":
			print("Command Received: Virtual Weapon Push")
			if has_node("GadgetController"):
				var gadget_ctrl: Node = get_node("GadgetController")
				if gadget_ctrl.has_method("trigger_wireless_push"):
					gadget_ctrl.call("trigger_wireless_push")
		# أمر نشر الجدار الهولوجرامي الجديد
		"deploy_light_barrier":
			print("Command Received: Deploy Light Barrier")
			if has_node("GadgetController"):
				var gadget_ctrl: Node = get_node("GadgetController")
				if gadget_ctrl.has_method("trigger_light_barrier"):
					gadget_ctrl.call("trigger_light_barrier")
				elif gadget_ctrl.has_method("deploy_light_barrier"):
					gadget_ctrl.call("deploy_light_barrier")
		# أمر التشويش المنطقي الجديد
		"trigger_logic_scramble":
			print("Command Received: Trigger Logic Scramble")
			if has_node("GadgetController"):
				var gadget_ctrl: Node = get_node("GadgetController")
				if gadget_ctrl.has_method("trigger_logic_scramble"):
					gadget_ctrl.call("trigger_logic_scramble")
				elif gadget_ctrl.has_method("use_logic_scramble"):
					var target_bot: KineticBot = get_nearest_opponent(260.0)
					if target_bot != null:
						gadget_ctrl.call("use_logic_scramble", target_bot)
		_:
			if brain != null and brain.has_method("issue_wireless_order"):
				brain.call("issue_wireless_order", cmd_name, 6.0)


func navigate_to_nearest_group(group_name: String) -> void:
	var tree: SceneTree = get_tree()
	if tree == null or is_in_standby or is_benched:
		return

	var nearest: Node2D = null
	var nearest_dist_sq: float = INF
	for node: Node in tree.get_nodes_in_group(group_name):
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		var candidate: Node2D = node as Node2D
		var dist_sq: float = global_position.distance_squared_to(candidate.global_position)
		if dist_sq < nearest_dist_sq:
			nearest_dist_sq = dist_sq
			nearest = candidate

	if nearest != null:
		move_to_target(nearest.global_position)


func get_turn_efficiency() -> float:
	return clampf(1.0 / pow(maxf(power_throttle, 0.5), 0.85), 0.35, 1.35)


func get_virtual_weapon_power(base_power: float = 1.0) -> float:
	return base_power * maxf(power_throttle, 0.5)


func get_effective_speed() -> float:
	var overclock_factor: float = 1.40 if _overclock_timer > 0.0 else 1.0
	var scramble_factor: float = _scramble_speed_factor if _scramble_timer > 0.0 else 1.0
	return speed * speed_multiplier * power_throttle * overclock_factor * scramble_factor


func get_nearest_opponent(max_range: float = 600.0) -> KineticBot:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null

	var max_range_sq: float = max_range * max_range if max_range > 0.0 else INF
	var nearest: KineticBot = null
	var nearest_dist_sq: float = max_range_sq

	for node: Node in tree.get_nodes_in_group("kinetic_bots"):
		if not (node is KineticBot) or not is_instance_valid(node) or node == self:
			continue
		var candidate: KineticBot = node as KineticBot
		if candidate.team_id < 0 or candidate.team_id == team_id:
			continue
		if candidate.is_in_standby or candidate.is_benched:
			continue
		if candidate.get("auto_patrol") == true:
			continue

		var dist_sq: float = global_position.distance_squared_to(candidate.global_position)
		if dist_sq <= nearest_dist_sq:
			nearest_dist_sq = dist_sq
			nearest = candidate

	return nearest


func apply_avatar_profile(profile: AvatarProfile) -> void:
	if profile == null:
		return

	avatar_id = profile.archetype_id
	var prev_max: float = max_sync
	var profile_max_sync: float = profile.get_base_stat("max_sync_level", max_sync)
	if profile_max_sync > 0.0:
		max_sync = profile_max_sync
		max_health = max_sync
		var ratio: float = clampf(sync_level / prev_max, 0.0, 1.0) if prev_max > 0.0 else 1.0
		sync_level = clampf(max_sync * ratio, 0.0, max_sync)
		current_health = sync_level

	var profile_speed: float = profile.get_base_stat("base_speed", 0.0)
	if profile_speed > 0.0:
		speed = profile_speed
		speed_multiplier = 1.0
	else:
		speed_multiplier = maxf(profile.speed_multiplier, 0.1)

	acceleration = maxf(profile.get_base_stat("acceleration", acceleration), 100.0)
	standby_duration = maxf(profile.get_base_stat("standby_recovery_seconds", standby_duration), 0.5)
	energy_efficiency = maxf(profile.get_base_stat("energy_efficiency", energy_efficiency), 0.25)
	sync_recovery_rate = maxf(profile.sync_recovery_rate, 0.0)

	if not profile.gadget_params.is_empty():
		gadget_params = profile.gadget_params.duplicate(true)

	_refresh_sync_visuals()
	_emit_unit_registered()
	_emit_sync_telemetry()


func apply_kinetic_push(force: Vector2) -> void:
	if is_in_standby or is_benched:
		return
	external_push_velocity = (external_push_velocity + force).limit_length(720.0)
	_repulsion_velocity = external_push_velocity


func apply_repulsion(impulse: Vector2) -> void:
	apply_kinetic_push(impulse)


func apply_scramble(duration: float = 2.5, speed_factor: float = 0.55) -> void:
	if is_in_standby or is_benched:
		return
	_scramble_timer = maxf(_scramble_timer, duration)
	_scramble_speed_factor = clampf(speed_factor, 0.2, 1.0)


func move_to_target(target_pos: Vector2) -> void:
	if is_in_standby:
		return
	is_in_tennis_mode = false
	var clamped_pos: Vector2 = _clamp_pos_to_bounds(target_pos)
	_has_navigation_order = true
	_set_bot_navigation_target(clamped_pos)


## دالة تلقي إحداثيات التنبؤ من AgentBrain وتوجيه الروبوت بسلاسة
func move_toward_target(target_pos: Vector2) -> void:
	if is_in_standby or is_benched:
		return
	is_in_tennis_mode = true
	tennis_target_position = _clamp_pos_to_bounds(target_pos)


func stop_movement() -> void:
	is_in_tennis_mode = false
	_has_navigation_order = false
	velocity = Vector2.ZERO


func set_direct_movement_input(dir: Vector2) -> void:
	_manual_move_input = dir.limit_length(1.0)
	if _manual_move_input.length_squared() > 0.01:
		_has_navigation_order = false
		_last_manual_aim = _manual_move_input.normalized()


func get_last_manual_aim() -> Vector2:
	return _last_manual_aim


func trigger_manual_tennis_swing(aim_dir: Vector2 = Vector2.ZERO, is_smash: bool = false) -> bool:
	if is_in_standby or is_benched or tennis_baton == null:
		return false
	var tree: SceneTree = get_tree()
	if tree == null:
		return false

	var best_ball: Node2D = null
	var best_dist: float = INF
	for node: Node in tree.get_nodes_in_group("tennis_balls"):
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		var ball: Node2D = node as Node2D
		if ball.get("is_waiting_serve") == true:
			continue
		if int(ball.get("last_hit_team")) == team_id:
			continue
		# قانون التنس: يجب أن ترتد الكرة في ملعب اللاعب قبل صدها
		if ball.has_method("can_be_hit_by_team") and ball.call("can_be_hit_by_team", team_id) != true:
			continue
		var d: float = global_position.distance_to(ball.global_position)
		if d <= 105.0 and d < best_dist:
			best_dist = d
			best_ball = ball

	if best_ball == null:
		return false

	var aim_vec: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.01 else _last_manual_aim
	var aim_deg: float = clampf(rad_to_deg(atan2(aim_vec.y, absf(aim_vec.x) if absf(aim_vec.x) > 0.15 else 1.0)), -38.0, 38.0)
	tennis_baton.set("aim_angle_deg", aim_deg)
	tennis_baton.set("swing_power", 1.60 if is_smash else 1.25)
	if tennis_baton.has_method("trigger_swing_action"):
		tennis_baton.call("trigger_swing_action", best_ball)
	return true


func activate_gadget(gadget_id: String, target: Variant = null) -> bool:
	if is_in_standby or gadget_cooldown_timer > 0.0:
		return false

	var cooldown: float = float(gadget_params.get("cooldown", 2.0)) / maxf(energy_efficiency, 0.5)
	var gadget_range: float = float(gadget_params.get("range", 165.0))
	var sync_drain: float = float(gadget_params.get("sync_drain", 16.0))
	var sync_boost: float = float(gadget_params.get("sync_boost", 14.0))
	var push_force: float = float(gadget_params.get("push_force", 220.0))
	var activated: bool = false

	match gadget_id:
		"light_barrier":
			if gadget_controller != null:
				var pursuer: KineticBot = target as KineticBot if target is KineticBot else get_nearest_opponent(gadget_range)
				return gadget_controller.deploy_light_barrier(pursuer)
			_shield_timer = 3.5
			recharge_sync(sync_boost)
			activated = true
		"sync_shield":
			_shield_timer = 3.5
			recharge_sync(sync_boost)
			activated = true
		"optic_stabilizer":
			_scramble_timer = 0.0
			external_push_velocity = Vector2.ZERO
			_repulsion_velocity = Vector2.ZERO
			recharge_sync(sync_boost)
			activated = true
		"phase_dash", "overclock_boost":
			_overclock_timer = 2.2
			recharge_sync(sync_boost * 0.45)
			activated = true
		"logic_scramble":
			var scramble_target: KineticBot = target as KineticBot if target is KineticBot else get_nearest_opponent(gadget_range)
			if gadget_controller != null and scramble_target != null and global_position.distance_to(scramble_target.global_position) <= gadget_range:
				return gadget_controller.use_logic_scramble(scramble_target)
			if target is Node2D and is_instance_valid(target as Node2D):
				var target_node: Node2D = target as Node2D
				if (
					int(target_node.get("team_id")) != team_id
					and global_position.distance_to(target_node.global_position) <= gadget_range
				):
					if target_node.has_method("apply_scramble"):
						target_node.call("apply_scramble", 2.5, 0.55)
					if target_node.has_method("modify_sync"):
						target_node.call("modify_sync", -sync_drain * 0.85)
						activated = true
					elif target_node.has_method("take_damage"):
						target_node.call("take_damage", sync_drain * 0.85)
						activated = true
		"kinetic_beam":
			var beam_target: KineticBot = target as KineticBot if target is KineticBot else get_nearest_opponent(gadget_range)
			if gadget_controller != null and beam_target != null and global_position.distance_to(beam_target.global_position) <= gadget_range:
				return gadget_controller.use_kinetic_beam(beam_target)
			if target is Node2D and is_instance_valid(target as Node2D):
				var target_node: Node2D = target as Node2D
				if (
					int(target_node.get("team_id")) != team_id
					and global_position.distance_to(target_node.global_position) <= gadget_range
				):
					var push_dir: Vector2 = global_position.direction_to(target_node.global_position)
					if push_dir.length_squared() < 0.001:
						push_dir = Vector2.RIGHT
					if target_node.has_method("apply_kinetic_push"):
						target_node.call("apply_kinetic_push", push_dir * push_force)
					elif target_node.has_method("apply_repulsion"):
						target_node.call("apply_repulsion", push_dir * push_force)
					if target_node.has_method("modify_sync"):
						target_node.call("modify_sync", -sync_drain * 0.8)
					activated = true
		"pulse_disruptor":
			if target is Node2D and is_instance_valid(target as Node2D):
				var target_node: Node2D = target as Node2D
				if (
					int(target_node.get("team_id")) != team_id
					and global_position.distance_to(target_node.global_position) <= gadget_range
				):
					if target_node.has_method("modify_sync"):
						target_node.call("modify_sync", -sync_drain)
						activated = true
					elif target_node.has_method("take_damage"):
						target_node.call("take_damage", sync_drain)
						activated = true
		"data_siphon":
			if target is Node2D and is_instance_valid(target as Node2D):
				var target_node: Node2D = target as Node2D
				if (
					int(target_node.get("team_id")) != team_id
					and global_position.distance_to(target_node.global_position) <= gadget_range
					and target_node.has_method("modify_sync")
				):
					target_node.call("modify_sync", -sync_drain * 0.75)
					recharge_sync(sync_boost)
					activated = true
		_:
			recharge_sync(sync_boost * 0.5)
			activated = true

	if activated:
		gadget_cooldown_timer = maxf(cooldown, 0.25)
		var bus: Node = _get_telemetry_bus()
		if bus != null:
			bus.emit_signal("gadget_activated", get_unit_id(), gadget_id)

	return activated


func apply_sync_pulse(amount: float) -> void:
	modify_sync(amount)


func modify_sync(delta_amount: float) -> void:
	if is_in_standby and delta_amount < 0.0:
		return

	var effective_delta: float = delta_amount
	if effective_delta < 0.0 and _shield_timer > 0.0:
		effective_delta *= 0.45

	var previous_sync: float = sync_level
	sync_level = clampf(sync_level + effective_delta, 0.0, max_sync)
	current_health = sync_level

	if not is_equal_approx(previous_sync, sync_level):
		_refresh_sync_visuals()
		_emit_sync_telemetry()

	if sync_level <= 0.0 and not is_in_standby:
		enter_standby(standby_duration)


func recharge_sync(amount: float) -> void:
	if amount <= 0.0 or is_in_standby:
		return
	modify_sync(amount)


func set_sync_level(new_sync: float) -> void:
	sync_level = clampf(new_sync, 0.0, max_sync)
	current_health = sync_level
	_refresh_sync_visuals()
	_emit_sync_telemetry()
	if sync_level <= 0.0 and not is_in_standby:
		enter_standby(standby_duration)


func take_damage(amount: float) -> void:
	if amount <= 0.0:
		return
	modify_sync(-amount)


func enter_standby(duration: float = DEFAULT_STANDBY_DURATION) -> void:
	if is_in_standby:
		return
	is_in_standby = true
	standby_timer = maxf(duration, 0.5)
	_has_navigation_order = false
	velocity = Vector2.ZERO
	_refresh_sync_visuals()
	entered_standby.emit(standby_timer)
	var bus: Node = _get_telemetry_bus()
	if bus != null:
		bus.emit_signal("unit_standby_toggled", get_unit_id(), true)
		bus.emit_signal("unit_entered_standby", get_unit_id(), standby_timer)
		bus.emit_signal(
			"world_feedback_requested",
			global_position + Vector2(0.0, -24.0),
			"⚠️ STANDBY",
			Color("#FF5252"),
			"standby_alert"
		)


func _process_standby(delta: float) -> void:
	velocity = Vector2.ZERO
	standby_timer -= delta
	if standby_timer > 0.0:
		return

	is_in_standby = false
	standby_timer = 0.0
	sync_level = max_sync
	current_health = sync_level
	_refresh_sync_visuals()
	_emit_sync_telemetry()
	recalibrated.emit()
	var bus: Node = _get_telemetry_bus()
	if bus != null:
		bus.emit_signal("unit_standby_toggled", get_unit_id(), false)
		bus.emit_signal("unit_recalibrated", get_unit_id())


func _process_chassis_navigation(delta: float = 0.016) -> void:
	var next_position: Vector2 = _last_bot_nav_target
	if nav_agent != null:
		if nav_agent.is_navigation_finished():
			stop_movement()
			return
		next_position = nav_agent.get_next_path_position()
	elif global_position.distance_to(_last_bot_nav_target) <= 16.0:
		stop_movement()
		return

	var direction: Vector2 = global_position.direction_to(next_position)
	if direction.length_squared() < 0.001:
		velocity = _repulsion_velocity
		if velocity.length_squared() > 1.0:
			move_and_slide()
		return

	var desired_velocity: Vector2 = direction * get_effective_speed() + _repulsion_velocity
	velocity = velocity.move_toward(desired_velocity, acceleration * get_turn_efficiency() * maxf(delta, 0.001))
	_on_chassis_motion(velocity)
	move_and_slide()


func _on_chassis_motion(_motion_velocity: Vector2) -> void:
	pass


func _set_bot_navigation_target(target: Vector2) -> void:
	if _last_bot_nav_target.distance_squared_to(target) > 16.0:
		_last_bot_nav_target = target
		if nav_agent != null:
			nav_agent.target_position = target


func _clamp_pos_to_bounds(candidate: Vector2) -> Vector2:
	return Vector2(
		clampf(candidate.x, navigation_bounds.position.x + 20.0, navigation_bounds.end.x - 20.0),
		clampf(candidate.y, navigation_bounds.position.y + 20.0, navigation_bounds.end.y - 20.0)
	)


func _refresh_sync_visuals() -> void:
	if visual_renderer != null:
		visual_renderer.set_render_state(avatar_id, team_id, sync_level, max_sync, is_in_standby)
	if sync_bar != null and not (visual_renderer != null):
		if sync_bar.has_method("set_standby"):
			sync_bar.call("set_standby", is_in_standby)
		if sync_bar.has_method("set_sync"):
			sync_bar.call("set_sync", sync_level, max_sync)
		elif sync_bar.has_method("set_health"):
			sync_bar.call("set_health", sync_level, max_sync)


func _emit_sync_telemetry() -> void:
	sync_changed.emit(sync_level, max_sync)
	var bus: Node = _get_telemetry_bus()
	if bus != null:
		bus.emit_signal("unit_sync_changed", get_unit_id(), sync_level, max_sync)


func _get_telemetry_bus() -> Node:
	return get_node_or_null("/root/TelemetryBus")
