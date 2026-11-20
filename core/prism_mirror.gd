class_name PrismMirror
extends Area2D

## Cyber-Olympics optical relay node. Teams tune Prism Mirrors to redirect
## laser energy into Data Nodes and earn continuous tactical telemetry bonuses.

signal prism_captured(team_id: int, prism: PrismMirror)
signal beam_retargeted(data_node: Node2D)

@export var prism_size := Vector2(56.0, 56.0)
@export var owner_team_id: int = 0
@export var control_progress: float = 0.0
@export var bonus_interval: float = 2.5
@export var bonus_points: int = 15

var beam_angle: float = 0.0
var linked_data_node: Node2D

var _bonus_timer: float = 0.0
var _pulse_phase: float = 0.0
var _target_index: int = 0
var _claiming_team_id: int = 0


func _ready() -> void:
	add_to_group("prism_mirrors")
	add_to_group("strategic_points")
	input_pickable = true
	if get_node_or_null("CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = prism_size.x * 0.55
		shape.shape = circle
		add_child(shape)
	call_deferred("_link_nearest_data_node")
	queue_redraw()


func _input_event(_viewport: Viewport, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_cycle_linked_data_node()


func _process(delta: float) -> void:
	_pulse_phase += delta * 2.8
	beam_angle = wrapf(beam_angle + delta * (1.8 if owner_team_id > 0 else 0.7), 0.0, TAU)

	if not is_instance_valid(linked_data_node):
		_link_nearest_data_node()

	if owner_team_id > 0 and control_progress >= 100.0 and is_instance_valid(linked_data_node):
		_bonus_timer += delta
		if _bonus_timer >= bonus_interval:
			_bonus_timer = 0.0
			var bus := get_node_or_null("/root/TelemetryBus")
			if bus != null:
				bus.emit_signal("score_updated", owner_team_id, bonus_points)
				bus.emit_signal("data_node_captured", owner_team_id, bonus_points)
			if owner_team_id == 1:
				var manager := get_tree().get_first_node_in_group("game_manager")
				if is_instance_valid(manager) and manager.has_method("add_resources"):
					manager.call("add_resources", bonus_points)

	queue_redraw()


func tune_prism(team: int, amount: float) -> bool:
	if team <= 0 or amount <= 0.0:
		return false

	if owner_team_id > 0 and owner_team_id != team:
		control_progress = maxf(control_progress - amount, 0.0)
		if control_progress <= 0.0:
			owner_team_id = 0
			_claiming_team_id = team
		queue_redraw()
		return false

	if owner_team_id == 0:
		if _claiming_team_id != 0 and _claiming_team_id != team:
			control_progress = maxf(control_progress - amount, 0.0)
			if control_progress <= 0.0:
				_claiming_team_id = team
		else:
			_claiming_team_id = team
			control_progress = minf(control_progress + amount, 100.0)
			if control_progress >= 100.0:
				owner_team_id = team
				_claiming_team_id = 0
				_bonus_timer = 0.0
				_link_nearest_data_node()
				prism_captured.emit(owner_team_id, self)
				var bus := get_node_or_null("/root/TelemetryBus")
				if bus != null:
					bus.emit_signal("score_updated", owner_team_id, 20)
					bus.emit_signal("data_node_captured", owner_team_id, 20)
				queue_redraw()
				return true
		queue_redraw()
		return false

	# Already owned by `team`
	control_progress = minf(control_progress + amount, 100.0)
	queue_redraw()
	return control_progress >= 100.0


func get_interaction_rect() -> Rect2:
	return Rect2(global_position - prism_size * 0.5, prism_size)


func _link_nearest_data_node() -> void:
	var nodes := _get_available_data_nodes()
	if nodes.is_empty():
		linked_data_node = null
		return

	var nearest: Node2D = null
	var nearest_dist_sq := INF
	for node in nodes:
		var d := global_position.distance_squared_to(node.global_position)
		if d < nearest_dist_sq:
			nearest_dist_sq = d
			nearest = node
	linked_data_node = nearest
	if linked_data_node != null:
		beam_retargeted.emit(linked_data_node)


func _cycle_linked_data_node() -> void:
	var nodes := _get_available_data_nodes()
	if nodes.is_empty():
		linked_data_node = null
		return
	_target_index = (_target_index + 1) % nodes.size()
	linked_data_node = nodes[_target_index]
	beam_retargeted.emit(linked_data_node)
	queue_redraw()


func _get_available_data_nodes() -> Array[Node2D]:
	var out: Array[Node2D] = []
	var seen: Dictionary = {}
	var raw: Array[Node] = []
	raw.append_array(get_tree().get_nodes_in_group("data_nodes"))
	raw.append_array(get_tree().get_nodes_in_group("resources"))
	for item in raw:
		if not item is Node2D or not is_instance_valid(item):
			continue
		var node := item as Node2D
		var key := node.get_instance_id()
		if seen.has(key):
			continue
		seen[key] = true
		out.append(node)
	return out


func _get_beam_color() -> Color:
	var team: int = owner_team_id if owner_team_id > 0 else _claiming_team_id
	if team > 0:
		var colors: Dictionary = TeamPalette.get_team_colors(team)
		return colors["primary"] as Color
	return Color(0.55, 0.78, 0.96)


func _draw() -> void:
	var accent: Color = _get_beam_color()
	var pulse: float = 0.72 + 0.28 * sin(_pulse_phase)

	# Optical laser beam linking to active Data Node
	if is_instance_valid(linked_data_node):
		var target_local: Vector2 = to_local(linked_data_node.global_position)
		var beam_alpha: float = 0.85 * pulse if owner_team_id > 0 and control_progress >= 100.0 else 0.24
		draw_line(Vector2.ZERO, target_local, Color(accent.r, accent.g, accent.b, beam_alpha * 0.35), 8.0, true)
		draw_line(Vector2.ZERO, target_local, Color(accent.r, accent.g, accent.b, beam_alpha), 2.5, true)

	# Concentric circular lens rings (zero angular polygons)
	draw_circle(Vector2.ZERO, 18.0, Color(accent.r * 0.22, accent.g * 0.24, accent.b * 0.34, 0.9))
	draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.45), 2.0, true)
	draw_arc(Vector2.ZERO, 15.0, beam_angle, beam_angle + PI * 1.25, 32, accent.lightened(0.2), 2.4, true)
	if control_progress > 0.0:
		var arc_end: float = -PI * 0.5 + TAU * clampf(control_progress / 100.0, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 27.0, -PI * 0.5, arc_end, 40, accent, 3.0, true)

	draw_circle(Vector2.ZERO, 7.0, accent)
	draw_circle(Vector2.ZERO, 3.2, Color(1.0, 1.0, 1.0, 0.95))
