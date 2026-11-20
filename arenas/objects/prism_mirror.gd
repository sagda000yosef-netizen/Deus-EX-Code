class_name ArenaPrismMirror
extends Area2D

## Cyber-Olympics Electromagnetic Prism Mirror.
## Captures team control on KineticBot contact, smoothly tracks the nearest
## Data Node with a glowing dual-layer optical laser via RayCast2D, awards +3 pts
## every 2s (+6 pts when hitting a Data Node or friendly KineticBot), and boosts
## friendly KineticBot sync regeneration when touched by the beam.

signal prism_captured(team_id: int, prism: ArenaPrismMirror)
signal beam_retargeted(data_node: Node2D)

@export var capture_radius: float = 36.0
@export var beam_length: float = 600.0
@export var rotation_speed: float = 2.6
@export var score_interval: float = 2.0
@export var base_score_points: int = 3
@export var boosted_score_points: int = 6
@export var friendly_sync_recharge_rate: float = 14.0
@export var controlling_team_id: int = -1

# Compatibility mirrors for existing AI/HUD inspections
var owner_team_id: int = 0
var control_progress: float = 0.0
var linked_data_node: Node2D

var _raycast: RayCast2D
var _beam_angle: float = 0.0
var _beam_end_local: Vector2 = Vector2(600.0, 0.0)
var _score_timer: float = 0.0
var _pulse_phase: float = 0.0
var _is_hitting_data_node: bool = false
var _hitting_friendly_bot: KineticBot


func _ready() -> void:
	add_to_group("prism_mirrors")
	add_to_group("strategic_points")

	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = true

	if get_node_or_null("CollisionShape2D") == null:
		var shape_node: CollisionShape2D = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		var circle_shape: CircleShape2D = CircleShape2D.new()
		circle_shape.radius = capture_radius
		shape_node.shape = circle_shape
		add_child(shape_node)

	_raycast = get_node_or_null("LaserRayCast") as RayCast2D
	if _raycast == null:
		_raycast = RayCast2D.new()
		_raycast.name = "LaserRayCast"
		add_child(_raycast)

	_raycast.target_position = Vector2(beam_length, 0.0)
	_raycast.enabled = true
	_raycast.collide_with_areas = true
	_raycast.collide_with_bodies = true
	_raycast.collision_mask = 1 | 2 | 4

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

	_beam_end_local = Vector2.RIGHT.rotated(_beam_angle) * beam_length
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_phase += delta * 3.0

	var nearest_data: Node2D = _find_nearest_data_node()
	if nearest_data != linked_data_node:
		linked_data_node = nearest_data
		if linked_data_node != null:
			beam_retargeted.emit(linked_data_node)

	if is_instance_valid(nearest_data):
		var to_target: Vector2 = nearest_data.global_position - global_position
		if to_target.length_squared() > 1.0:
			var target_angle: float = to_target.angle()
			_beam_angle = rotate_toward(_beam_angle, target_angle, rotation_speed * delta)
	else:
		_beam_angle = wrapf(_beam_angle + delta * 0.65, -PI, PI)

	if _raycast != null:
		_raycast.rotation = _beam_angle
		_raycast.target_position = Vector2(beam_length, 0.0)
		_raycast.force_raycast_update()

	_evaluate_beam_intersection(delta)
	_process_team_scoring(delta)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if not (body is KineticBot):
		return
	var bot: KineticBot = body as KineticBot
	if bot.is_in_standby or bot.is_benched or bot.team_id < 0:
		return
	_claim_control(bot.team_id)


func tune_prism(team: int, amount: float) -> bool:
	if team < 0 or amount <= 0.0:
		return false
	if controlling_team_id != team:
		_claim_control(team)
	return controlling_team_id == team


func _claim_control(team_id: int) -> void:
	if controlling_team_id == team_id:
		return
	controlling_team_id = team_id
	owner_team_id = team_id
	control_progress = 100.0
	_score_timer = 0.0
	prism_captured.emit(controlling_team_id, self)
	queue_redraw()


func _evaluate_beam_intersection(delta: float) -> void:
	_is_hitting_data_node = false
	_hitting_friendly_bot = null

	if _raycast != null and _raycast.is_colliding():
		_beam_end_local = to_local(_raycast.get_collision_point())
		var collider: Object = _raycast.get_collider()
		if collider is Node:
			var collider_node: Node = collider as Node
			if collider_node.is_in_group("data_nodes") or collider_node is ArenaDataNode:
				_is_hitting_data_node = true
			elif collider is KineticBot:
				var hit_bot: KineticBot = collider as KineticBot
				if (
					controlling_team_id >= 0
					and hit_bot.team_id == controlling_team_id
					and not hit_bot.is_in_standby
					and not hit_bot.is_benched
				):
					_hitting_friendly_bot = hit_bot
					_hitting_friendly_bot.recharge_sync(friendly_sync_recharge_rate * delta)
	else:
		_beam_end_local = Vector2.RIGHT.rotated(_beam_angle) * beam_length


func _process_team_scoring(delta: float) -> void:
	if controlling_team_id < 0:
		return

	_score_timer += delta
	if _score_timer < score_interval:
		return

	_score_timer = 0.0
	var is_boosted: bool = _is_hitting_data_node or (_hitting_friendly_bot != null)
	var awarded_points: int = boosted_score_points if is_boosted else base_score_points

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("score_updated", controlling_team_id, awarded_points)
		bus.emit_signal("stat_mirror_tick_scored", controlling_team_id, awarded_points)
		var palette: Dictionary = _get_beam_colors()
		var team_color: Color = palette.get("primary", Color("#00F0FF")) as Color
		var badge_label: String = "+6 💠✨ PRISM" if is_boosted else "+%d 💠 PRISM" % awarded_points
		bus.emit_signal(
			"world_feedback_requested",
			global_position,
			badge_label,
			team_color,
			"mirror_score"
		)


func _find_nearest_data_node() -> Node2D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null

	var nearest: Node2D = null
	var nearest_dist_sq: float = INF
	for item: Node in tree.get_nodes_in_group("data_nodes"):
		if not (item is Node2D) or not is_instance_valid(item):
			continue
		var node2d: Node2D = item as Node2D
		var dist_sq: float = global_position.distance_squared_to(node2d.global_position)
		if dist_sq < nearest_dist_sq:
			nearest_dist_sq = dist_sq
			nearest = node2d
	return nearest


func _get_beam_colors() -> Dictionary:
	if controlling_team_id >= 0:
		return TeamPalette.get_team_colors(controlling_team_id)
	return {
		"primary": Color(0.55, 0.80, 0.98),
		"secondary": Color(0.25, 0.45, 0.72),
		"glow": Color(0.76, 0.92, 1.0),
	}


func get_interaction_rect() -> Rect2:
	return Rect2(global_position - Vector2(capture_radius, capture_radius), Vector2(capture_radius * 2.0, capture_radius * 2.0))


func _draw() -> void:
	var palette: Dictionary = _get_beam_colors()
	var primary_color: Color = palette.get("primary", Color(0.55, 0.80, 0.98)) as Color
	var glow_color: Color = palette.get("glow", primary_color) as Color
	var pulse: float = 0.72 + 0.28 * sin(_pulse_phase)
	var is_active: bool = controlling_team_id >= 0

	# Two-layered glowing optical beam (outer translucent team color + bright white core)
	var outer_alpha: float = (0.42 * pulse) if is_active else 0.16
	var core_alpha: float = (0.95 * pulse) if is_active else 0.40
	var outer_width: float = 11.0 if (_is_hitting_data_node or _hitting_friendly_bot != null) else 8.5

	draw_line(
		Vector2.ZERO,
		_beam_end_local,
		Color(primary_color.r, primary_color.g, primary_color.b, outer_alpha),
		outer_width,
		true
	)
	draw_line(
		Vector2.ZERO,
		_beam_end_local,
		Color(1.0, 1.0, 1.0, core_alpha),
		2.6,
		true
	)

	# Soft circular lens flare at beam termination point
	draw_circle(_beam_end_local, 7.5 if is_active else 4.5, Color(glow_color.r, glow_color.g, glow_color.b, outer_alpha * 1.15))
	draw_circle(_beam_end_local, 3.0, Color(1.0, 1.0, 1.0, core_alpha))

	# 2.5D extruded cylindrical pedestal & drop shadow beneath mirror base
	draw_circle(Vector2(4.0, 10.0), 30.0, Color(0.01, 0.02, 0.05, 0.62))
	draw_circle(Vector2(0.0, 6.0), 28.0, Color(0.04, 0.07, 0.14, 0.96))
	draw_arc(Vector2(0.0, 6.0), 28.0, 0.0, PI, 28, Color(primary_color.r, primary_color.g, primary_color.b, 0.28), 2.0, true)

	# Futuristic circular mirror base (zero angular pentagons/hexagons)
	draw_circle(Vector2.ZERO, 28.0, Color(0.05, 0.08, 0.14, 0.92))
	draw_circle(Vector2.ZERO, 22.0, Color(primary_color.r * 0.18, primary_color.g * 0.22, primary_color.b * 0.30, 0.94))
	draw_arc(Vector2.ZERO, 29.0, 0.0, TAU, 48, Color(primary_color.r, primary_color.g, primary_color.b, 0.35), 1.8, true)

	# Dual reflective concave lens arcs (4px thick, rotating smoothly with _beam_angle)
	var arc_half_span: float = 0.68
	var arc_color: Color = glow_color if is_active else Color(0.68, 0.85, 0.98, 0.78)
	draw_arc(Vector2.ZERO, 21.0, _beam_angle - arc_half_span, _beam_angle + arc_half_span, 24, arc_color, 4.0, true)
	draw_arc(Vector2.ZERO, 21.0, _beam_angle + PI - arc_half_span, _beam_angle + PI + arc_half_span, 24, arc_color, 4.0, true)

	# Inner emitter core
	draw_circle(Vector2.ZERO, 8.0, primary_color)
	draw_circle(Vector2.ZERO, 3.5, Color(1.0, 1.0, 1.0, 0.96))
