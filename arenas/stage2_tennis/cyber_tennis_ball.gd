class_name CyberTennisBall
extends CharacterBody2D

## High-precision Cyber-Tennis Ball for Stage 2 Reflex Arena.
## Reflects smoothly off top and bottom sidelines, interacts with TennisSpeedMirrors,
## and scores points via TelemetryBus when crossing the Left or Right baseline.

signal ball_scored(scoring_team_id: int)

const BALL_COLOR: Color = Color("#CCFF00")
const TRAIL_MAX_POINTS: int = 10
const GRAVITY_2D: float = 155.0

@export var court_rect: Rect2 = Rect2(Vector2(60.0, 60.0), Vector2(1032.0, 520.0))
@export var base_speed: float = 310.0
@export var ball_radius: float = 10.0

var current_speed: float = 310.0
var move_direction: Vector2 = Vector2.RIGHT
var last_hit_team: int = -1
var is_waiting_serve: bool = false
var ball_height: float = 16.0
var current_court_side: int = 0
var bounces_on_current_side: int = 0

var _vertical_vel: float = 0.0
var _prev_x: float = 576.0
var _bounce_ring_timer: float = 0.0
var _bounce_ring_pos: Vector2 = Vector2.ZERO
var _serve_timer: float = 0.0
var _next_serve_dir_x: float = -1.0
var _trail_points: Array[Vector2] = []


func _ready() -> void:
	add_to_group("tennis_balls")
	collision_layer = 8
	collision_mask = 0
	z_index = 10

	if get_node_or_null("CollisionShape2D") == null:
		var shape_node: CollisionShape2D = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = ball_radius
		shape_node.shape = circle
		add_child(shape_node)

	_reset_for_serve(0.8)


func _physics_process(delta: float) -> void:
	if _bounce_ring_timer > 0.0:
		_bounce_ring_timer = maxf(_bounce_ring_timer - delta, 0.0)

	if is_waiting_serve:
		_serve_timer -= delta
		if _serve_timer <= 0.0:
			_launch_serve()
		queue_redraw()
		return

	_prev_x = global_position.x
	global_position += move_direction * current_speed * delta

	# Reflect off top & bottom court lines
	var top_wall: float = court_rect.position.y + ball_radius
	var bottom_wall: float = court_rect.end.y - ball_radius
	if global_position.y <= top_wall:
		global_position.y = top_wall
		move_direction.y = absf(move_direction.y)
		move_direction = move_direction.normalized()
	elif global_position.y >= bottom_wall:
		global_position.y = bottom_wall
		move_direction.y = -absf(move_direction.y)
		move_direction = move_direction.normalized()

	# Reset bounce counter when ball crosses center net
	var center_x: float = court_rect.get_center().x
	var new_side: int = 0 if global_position.x < center_x else 1
	if (_prev_x < center_x and global_position.x >= center_x) or (_prev_x >= center_x and global_position.x < center_x):
		current_court_side = new_side
		bounces_on_current_side = 0
	else:
		current_court_side = new_side

	# Simulate 2.5D vertical arc & enforce 1-bounce tennis rule
	_vertical_vel -= GRAVITY_2D * delta
	ball_height += _vertical_vel * delta
	if ball_height <= 0.0:
		ball_height = 0.0
		bounces_on_current_side += 1
		_bounce_ring_pos = global_position
		_bounce_ring_timer = 0.42
		if bounces_on_current_side >= 2:
			_score_baseline_point(1 - current_court_side)
			return
		_vertical_vel = clampf(absf(_vertical_vel) * 0.78, 56.0, 96.0)

	_trail_points.push_front(global_position + Vector2(0.0, -ball_height * 0.65))
	while _trail_points.size() > TRAIL_MAX_POINTS:
		_trail_points.pop_back()

	# Baseline scoring checks
	if global_position.x < court_rect.position.x:
		_score_baseline_point(1)
	elif global_position.x > court_rect.end.x:
		_score_baseline_point(0)

	queue_redraw()


func can_be_hit_by_team(team_id: int) -> bool:
	if is_waiting_serve:
		return false
	return current_court_side == team_id and bounces_on_current_side == 1


func strike_ball(team_id: int, new_direction: Vector2, new_speed: float) -> void:
	if new_direction.length_squared() < 0.001:
		new_direction = Vector2.RIGHT if team_id == 0 else Vector2.LEFT
	move_direction = new_direction.normalized()
	current_speed = clampf(new_speed, 130.0, 960.0)
	last_hit_team = team_id
	is_waiting_serve = false
	bounces_on_current_side = 0
	# Calculate parabolic arc so the ball clears the center net and lands in the opponent half
	var center_x: float = court_rect.get_center().x
	var target_landing_x: float = (center_x + 220.0) if team_id == 0 else (center_x - 220.0)
	var dx: float = absf(target_landing_x - global_position.x)
	var travel_dist: float = maxf(dx / maxf(absf(move_direction.x), 0.35), 240.0)
	var flight_time: float = clampf(travel_dist / maxf(current_speed, 180.0), 0.50, 1.65)
	_vertical_vel = clampf((0.5 * GRAVITY_2D * flight_time * flight_time - ball_height) / flight_time, 58.0, 155.0)
	queue_redraw()


func apply_speed_modifier(multiplier: float, angle_jitter_deg: float = 0.0) -> void:
	current_speed = clampf(current_speed * multiplier, 120.0, 980.0)
	if not is_zero_approx(angle_jitter_deg):
		var rotated: Vector2 = move_direction.rotated(deg_to_rad(angle_jitter_deg)).normalized()
		# Preserve horizontal court crossing direction across the net
		if signf(rotated.x) == signf(move_direction.x) and absf(rotated.x) >= 0.35:
			move_direction = rotated
	queue_redraw()


func _score_baseline_point(scoring_team: int) -> void:
	ball_scored.emit(scoring_team)
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("score_updated", scoring_team, 10)
		bus.emit_signal("stat_node_collected", scoring_team, 10)
		var palette: Dictionary = TeamPalette.get_team_colors(scoring_team)
		var team_color: Color = palette.get("primary", BALL_COLOR) as Color
		bus.emit_signal("world_feedback_requested", global_position, "+10 🎾 POINT", team_color, "data_collect")

	_next_serve_dir_x = -1.0 if scoring_team == 1 else 1.0
	_reset_for_serve(1.0)


func reset_ball_position(serving_team: int) -> void:
	_next_serve_dir_x = 1.0 if serving_team == 0 else -1.0
	_reset_for_serve(1.0)


func _reset_for_serve(delay_seconds: float) -> void:
	is_waiting_serve = true
	_serve_timer = maxf(delay_seconds, 0.25)
	last_hit_team = -1
	current_speed = base_speed
	ball_height = 20.0
	_vertical_vel = 0.0
	bounces_on_current_side = 0
	_trail_points.clear()
	var center: Vector2 = court_rect.get_center()
	var serve_x: float = center.x - 320.0 if _next_serve_dir_x > 0.0 else center.x + 320.0
	global_position = Vector2(serve_x, center.y)
	_prev_x = global_position.x
	current_court_side = 0 if serve_x < center.x else 1
	queue_redraw()


func _launch_serve() -> void:
	is_waiting_serve = false
	last_hit_team = -1
	bounces_on_current_side = 0
	current_speed = base_speed
	var serve_angle_y: float = randf_range(-0.32, 0.32)
	move_direction = Vector2(_next_serve_dir_x, serve_angle_y).normalized()
	_vertical_vel = 88.0
	_next_serve_dir_x *= -1.0


func _draw() -> void:
	# 2.5D bounce ripple on court surface
	if _bounce_ring_timer > 0.0:
		var frac_ring: float = 1.0 - clampf(_bounce_ring_timer / 0.42, 0.0, 1.0)
		var ring_local: Vector2 = to_local(_bounce_ring_pos)
		draw_arc(ring_local, lerpf(6.0, 26.0, frac_ring), 0.0, TAU, 24, Color(BALL_COLOR.r, BALL_COLOR.g, BALL_COLOR.b, (1.0 - frac_ring) * 0.85), 2.2, true)

	# 2.5D ground drop-shadow at court level (0, 0)
	var shadow_scale: float = clampf(1.0 - ball_height * 0.012, 0.45, 1.0)
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(shadow_scale, shadow_scale * 0.6))
	draw_circle(Vector2.ZERO, ball_radius * 1.05, Color(0.0, 0.0, 0.0, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Short direction-indicating kinetic tail
	for i: int in range(_trail_points.size()):
		var frac: float = 1.0 - float(i) / float(TRAIL_MAX_POINTS)
		var pt_local: Vector2 = to_local(_trail_points[i])
		draw_circle(pt_local, ball_radius * (0.28 + 0.55 * frac), Color(BALL_COLOR.r, BALL_COLOR.g, BALL_COLOR.b, frac * 0.28))

	var visual_pos: Vector2 = Vector2(0.0, -ball_height * 0.65)
	# Outer luminous aura
	draw_circle(visual_pos, ball_radius * 1.75, Color(BALL_COLOR.r, BALL_COLOR.g, BALL_COLOR.b, 0.22))

	# Crisp neon lime tennis sphere & bright optical seam arc
	draw_circle(visual_pos, ball_radius, BALL_COLOR)
	draw_arc(visual_pos, ball_radius * 0.72, -0.7, 0.9, 12, Color.WHITE, 1.8, true)
	draw_circle(visual_pos, ball_radius * 0.36, Color(1.0, 1.0, 0.92, 0.95))
