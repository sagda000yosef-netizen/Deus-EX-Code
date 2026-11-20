extends Area2D

## Quantum Data Vault rendered strictly with smooth circles and orbital arcs.

signal resource_amount_changed(current_amount: int, capacity: int)

@export var capacity: int = 1200
@export var starting_amount: int = 900
@export var regeneration_rate: float = 2.0
@export var cave_size: Vector2 = Vector2(112.0, 80.0)
@export var approach_distance: float = 72.0
@export var resource_color: Color = Color(0.0, 0.94, 1.0)

var resource_amount: int = 900
var _regeneration_progress: float = 0.0
var _pulse_phase: float = 0.0


func _ready() -> void:
	if capacity <= 0:
		capacity = 1
	add_to_group("resources")
	add_to_group("data_nodes")
	add_to_group("caves")
	add_to_group("strategic_points")
	add_to_group("navigation_obstacles")
	y_sort_enabled = true
	resource_amount = clampi(starting_amount, 0, capacity)
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_phase += delta * 2.0
	if regeneration_rate > 0.0 and resource_amount < capacity:
		_regeneration_progress += regeneration_rate * delta
		var regenerated: int = floori(_regeneration_progress)
		if regenerated > 0:
			var previous_amount: int = resource_amount
			resource_amount = mini(capacity, resource_amount + regenerated)
			_regeneration_progress -= regenerated
			if resource_amount >= capacity:
				_regeneration_progress = 0.0
			if resource_amount != previous_amount:
				resource_amount_changed.emit(resource_amount, capacity)
	queue_redraw()


func _draw() -> void:
	var pulse: float = 0.65 + 0.35 * sin(_pulse_phase)
	var ratio: float = float(resource_amount) / float(maxi(capacity, 1))

	# Circular concentric Quantum Vault rings (no pentagons/hexagons)
	draw_circle(Vector2.ZERO, 44.0, Color(0.04, 0.09, 0.16, 0.92))
	draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 56, Color(resource_color.r, resource_color.g, resource_color.b, 0.55), 2.5, true)
	draw_arc(Vector2.ZERO, 32.0, _pulse_phase * 0.8, _pulse_phase * 0.8 + PI * 1.4, 40, Color(1.0, 0.86, 0.3, 0.72), 2.2, true)
	draw_arc(Vector2.ZERO, 50.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 56, Color(resource_color.r, resource_color.g, resource_color.b, 0.85), 3.0, true)

	draw_circle(Vector2.ZERO, 14.0 + 2.0 * pulse, Color(resource_color.r, resource_color.g, resource_color.b, 0.88))
	draw_circle(Vector2.ZERO, 7.0, Color(1.0, 1.0, 1.0, 0.95))


func get_interaction_rect() -> Rect2:
	return Rect2(global_position - cave_size * 0.5, cave_size)


func get_navigation_bounds() -> Rect2:
	return get_interaction_rect()


func get_gather_position() -> Vector2:
	return global_position + Vector2(0.0, approach_distance)


func get_remaining_amount() -> int:
	return resource_amount


func gather(requested_amount: int) -> int:
	if requested_amount <= 0 or resource_amount <= 0:
		return 0

	var collected: int = mini(requested_amount, resource_amount)
	resource_amount -= collected
	resource_amount_changed.emit(resource_amount, capacity)
	queue_redraw()
	return collected
