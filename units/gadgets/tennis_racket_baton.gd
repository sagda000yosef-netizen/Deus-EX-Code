class_name TennisRacketBaton
extends Node2D

## Stage 2 Cyber-Tennis Smart Racket Baton mounted on a KineticBot.
## Strikes incoming CyberTennisBall inside swing_radius (65px) using programmable
## reaction_delay_ms, swing_power, and aim_angle_deg with a crisp 110-deg arc swing.

@export var reaction_delay_ms: float = 85.0
@export var swing_power: float = 1.15
@export var aim_angle_deg: float = 0.0
@export var swing_radius: float = 65.0
@export var baton_enabled: bool = false

var tactical_shot_mode: String = "AUTO"
var bot: CharacterBody2D

var _swing_cooldown: float = 0.0
var _swing_angle_offset: float = 0.0
var _reaction_timer: float = 0.0
var _waiting_to_strike: bool = false
var _pending_ball: Node2D
var _swing_tween: Tween


func _ready() -> void:
	bot = get_parent() as CharacterBody2D
	z_index = 8
	visible = baton_enabled
	queue_redraw()


func _process(delta: float) -> void:
	if bot == null or not is_instance_valid(bot):
		visible = false
		return

	var is_standby: bool = bot.get("is_in_standby") == true
	var is_benched: bool = bot.get("is_benched") == true
	if not baton_enabled or is_standby or is_benched:
		visible = false
		_waiting_to_strike = false
		_pending_ball = null
		return

	visible = true
	if _swing_cooldown > 0.0:
		_swing_cooldown = maxf(_swing_cooldown - delta, 0.0)

	var bot_team: int = int(bot.get("team_id"))
	var idle_facing: float = -0.35 if bot_team == 0 else PI + 0.35
	rotation = idle_facing + _swing_angle_offset

	if _waiting_to_strike:
		_reaction_timer -= delta
		if _reaction_timer <= 0.0:
			_waiting_to_strike = false
			var ball_to_hit: Node2D = _pending_ball
			_pending_ball = null
			if (
				ball_to_hit != null
				and is_instance_valid(ball_to_hit)
				and (not ball_to_hit.has_method("can_be_hit_by_team") or ball_to_hit.call("can_be_hit_by_team", bot_team) == true)
				and bot.global_position.distance_to(ball_to_hit.global_position) <= swing_radius * 1.35
			):
				_execute_swing(ball_to_hit)
		queue_redraw()
		return

	if _swing_cooldown <= 0.0:
		var incoming_ball: Node2D = _find_strikeable_ball(bot_team)
		if incoming_ball != null:
			var delay_sec: float = clampf(reaction_delay_ms * 0.001, 0.01, 0.14)
			_pending_ball = incoming_ball
			_reaction_timer = delay_sec
			_waiting_to_strike = true

	queue_redraw()


func _find_strikeable_ball(bot_team: int) -> Node2D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null

	var radius_sq: float = swing_radius * swing_radius
	for node: Node in tree.get_nodes_in_group("tennis_balls"):
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		var ball: Node2D = node as Node2D
		if ball.get("is_waiting_serve") == true:
			continue
		if int(ball.get("last_hit_team")) == bot_team:
			continue
		if ball.has_method("can_be_hit_by_team") and ball.call("can_be_hit_by_team", bot_team) != true:
			continue
		if bot.global_position.distance_squared_to(ball.global_position) <= radius_sq:
			return ball
	return null


## Public wrapper to trigger a swing strike on a target ball node.
func trigger_swing_action(ball: Node2D) -> void:
	_execute_swing(ball)


func _execute_swing(ball: Node2D) -> void:
	if bot == null or not is_instance_valid(bot) or ball == null or not is_instance_valid(ball):
		return

	var bot_team: int = int(bot.get("team_id"))
	var throttle_var: Variant = bot.get("power_throttle")
	var throttle: float = float(throttle_var) if throttle_var != null else 1.0

	var effective_power: float = clampf(swing_power * throttle, 0.75, 2.8)
	var base_ball_speed: float = 340.0 * effective_power
	var angle_rad: float = deg_to_rad(aim_angle_deg)
	var launch_dir: Vector2 = Vector2.RIGHT.rotated(angle_rad) if bot_team == 0 else Vector2.LEFT.rotated(-angle_rad)
	launch_dir = launch_dir.normalized()

	if ball.has_method("strike_ball"):
		ball.call("strike_ball", bot_team, launch_dir, base_ball_speed)

	# Consume a moderate tactical energy cost per powerful swing
	var swing_cost: float = 3.5 * clampf(effective_power, 0.8, 2.2)
	if bot.has_method("modify_sync"):
		bot.call("modify_sync", -swing_cost)

	_swing_cooldown = 0.28
	_animate_arc_swing(bot_team)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		var palette: Dictionary = TeamPalette.get_team_colors(bot_team)
		var team_col: Color = palette.get("primary", Color("#00F0FF")) as Color
		var swing_label: String = "⚡ SMASH!" if effective_power >= 1.45 else "🎾 RETURN"
		bus.emit_signal("world_feedback_requested", bot.global_position + Vector2(0.0, -24.0), swing_label, team_col, "gadget_pulse")


func _animate_arc_swing(bot_team: int) -> void:
	if _swing_tween != null and _swing_tween.is_running():
		_swing_tween.kill()

	var arc_rad: float = deg_to_rad(110.0) * (1.0 if bot_team == 0 else -1.0)
	_swing_angle_offset = -arc_rad * 0.45
	_swing_tween = create_tween()
	_swing_tween.tween_property(self, "_swing_angle_offset", arc_rad * 0.55, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(self, "_swing_angle_offset", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	if not baton_enabled:
		return

	var bot_team: int = int(bot.get("team_id")) if bot != null else 0
	var palette: Dictionary = TeamPalette.get_team_colors(bot_team)
	var primary: Color = palette.get("primary", Color("#00F0FF")) as Color
	var glow: Color = palette.get("glow", Color("#80F8FF")) as Color

	# Handle shaft anchored near robot side
	var grip_start: Vector2 = Vector2(14.0, 0.0)
	var head_center: Vector2 = Vector2(38.0, 0.0)
	draw_line(grip_start, Vector2(27.0, 0.0), Color(0.82, 0.90, 1.0, 0.95), 3.2, true)

	# Glowing circular racket head with optical string matrix
	draw_circle(head_center, 11.5, Color(primary.r, primary.g, primary.b, 0.16))
	draw_arc(head_center, 11.5, 0.0, TAU, 28, primary, 2.6, true)
	for offset_val: float in [-5.0, 0.0, 5.0]:
		var span: float = sqrt(maxf(11.5 * 11.5 - offset_val * offset_val, 0.0)) * 0.85
		draw_line(head_center + Vector2(offset_val, -span), head_center + Vector2(offset_val, span), Color(glow.r, glow.g, glow.b, 0.60), 1.0, true)
		draw_line(head_center + Vector2(-span, offset_val), head_center + Vector2(span, offset_val), Color(glow.r, glow.g, glow.b, 0.60), 1.0, true)
	draw_circle(head_center, 2.5, Color.WHITE)
