class_name ArenaDataNode
extends Area2D

## Cyber-Olympics Glowing Gyro-Sphere Data Node.
## Grants +10 team points via TelemetryBus.score_updated when entered by an active
## KineticBot, then enters a 4-second visual cooldown.

const COOLDOWN_SECONDS: float = 4.0
const ORBIT_SEGMENTS: int = 36
const CYBERFORGE_ASSETS := preload("res://core/cyberforge_assets.gd")

signal node_captured(team_id: int, points: int)

@export var points_value: int = 10
@export var cooldown_duration: float = COOLDOWN_SECONDS
@export var capture_radius: float = 30.0
@export var core_color: Color = Color(1.0, 0.86, 0.25)

var _is_on_cooldown: bool = false
var _cooldown_timer: float = 0.0
var _spin_phase: float = 0.0
var _chip_texture: Texture2D


func _ready() -> void:
	_chip_texture = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_NEURAL_CHIP)
	add_to_group("data_nodes")
	add_to_group("resources")
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = true

	if get_node_or_null("CollisionShape2D") == null:
		var shape_node: CollisionShape2D = CollisionShape2D.new()
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = capture_radius
		shape_node.shape = circle
		add_child(shape_node)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	queue_redraw()


func _process(delta: float) -> void:
	_spin_phase += delta * (0.8 if _is_on_cooldown else 2.2)
	if _is_on_cooldown:
		_cooldown_timer -= delta
		if _cooldown_timer <= 0.0:
			_is_on_cooldown = false
			_cooldown_timer = 0.0
			if not is_in_group("data_nodes"):
				add_to_group("data_nodes")
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _is_on_cooldown:
		return
	if not body is KineticBot:
		return
	var bot: KineticBot = body as KineticBot
	if bot.is_in_standby or bot.is_benched:
		return
	_trigger_capture(bot.team_id)


func _trigger_capture(team_id: int) -> void:
	if _is_on_cooldown:
		return

	_is_on_cooldown = true
	_cooldown_timer = maxf(cooldown_duration, 0.5)
	if is_in_group("data_nodes"):
		remove_from_group("data_nodes")

	node_captured.emit(team_id, points_value)
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("score_updated", team_id, points_value)
		bus.emit_signal("data_node_captured", team_id, points_value)
		bus.emit_signal("stat_node_collected", team_id, points_value)
		var palette: Dictionary = TeamPalette.get_team_colors(team_id)
		var team_color: Color = palette.get("primary", core_color) as Color
		bus.emit_signal(
			"world_feedback_requested",
			global_position,
			"+%d ⚡ DATA" % points_value,
			team_color,
			"data_collect"
		)

	if team_id == 1:
		var manager: Node = get_tree().get_first_node_in_group("game_manager")
		if is_instance_valid(manager) and manager.has_method("add_resources"):
			manager.call("add_resources", points_value)

	queue_redraw()


func get_remaining_amount() -> int:
	return 0 if _is_on_cooldown else points_value


func gather(_requested_amount: int) -> int:
	if _is_on_cooldown:
		return 0
	return points_value


func get_gather_position() -> Vector2:
	return global_position


func get_interaction_rect() -> Rect2:
	var r: float = capture_radius
	return Rect2(global_position - Vector2(r, r), Vector2(r * 2.0, r * 2.0))


func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.005)
	var alpha_scale: float = 0.28 if _is_on_cooldown else (0.78 + 0.22 * pulse)

	# 2.5D grounded drop shadow & extruded emitter pad underneath floating gyro-sphere
	draw_set_transform(Vector2(0.0, 11.0), 0.0, Vector2(1.0, 0.58))
	draw_circle(Vector2.ZERO, 20.0, Color(0.01, 0.02, 0.05, 0.55))
	draw_circle(Vector2.ZERO, 13.0, Color(0.08, 0.14, 0.24, 0.90))
	draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 24, Color(core_color.r, core_color.g, core_color.b, 0.35 * alpha_scale), 1.8, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Outer soft aura (elevated slightly by hover bobbing)
	var hover_y: float = -4.0 - 2.5 * pulse
	draw_circle(Vector2(0.0, hover_y), 22.0 + 4.0 * pulse, Color(core_color.r, core_color.g, core_color.b, 0.14 * alpha_scale))

	# Two intersecting smooth elliptical orbits
	_draw_elliptical_orbit(24.0, 9.5, _spin_phase * 0.65, Color(1.0, 0.92, 0.55, 0.72 * alpha_scale))
	_draw_elliptical_orbit(24.0, 9.5, -_spin_phase * 0.65 + PI * 0.5, Color(0.45, 0.96, 1.0, 0.65 * alpha_scale))

	# Central Glowing Gyro-Sphere / CyberForge Neural Chip
	var sphere_r: float = 8.5 + 1.5 * pulse if not _is_on_cooldown else 6.0
	draw_circle(Vector2.ZERO, sphere_r, Color(core_color.r, core_color.g, core_color.b, alpha_scale))
	draw_circle(Vector2.ZERO, sphere_r * 0.52, Color(1.0, 1.0, 1.0, alpha_scale))
	if _chip_texture != null:
		draw_texture_rect(_chip_texture, Rect2(Vector2(-15.0, hover_y - 15.0), Vector2(30.0, 30.0)), false, Color(1.0, 1.0, 1.0, alpha_scale))

	# Cooldown recovery arc when recharging
	if _is_on_cooldown and cooldown_duration > 0.0:
		var progress: float = 1.0 - clampf(_cooldown_timer / cooldown_duration, 0.0, 1.0)
		draw_arc(
			Vector2.ZERO,
			29.0,
			-PI * 0.5,
			-PI * 0.5 + TAU * progress,
			40,
			Color(core_color.r, core_color.g, core_color.b, 0.75),
			2.2,
			true
		)


func _draw_elliptical_orbit(rx: float, ry: float, tilt: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(ORBIT_SEGMENTS + 1):
		var a: float = float(i) / float(ORBIT_SEGMENTS) * TAU
		var p: Vector2 = Vector2(cos(a) * rx, sin(a) * ry).rotated(tilt)
		pts.append(p)
	draw_polyline(pts, col, 1.8, true)
