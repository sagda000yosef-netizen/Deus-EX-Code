extends StaticBody2D

## Team Sync Recharge Station rendered with Concentric Ripple Pad geometry
## (zero pentagons/hexagons) and automatic sync recharge pulses.

const PAD_COLOR: Color = Color(0.0, 1.0, 0.639)

@export var team_id: int = 1
@export var building_size: Vector2 = Vector2(100.0, 80.0)
@export var max_sync: float = 500.0
@export var standby_duration: float = 5.0
@export var recharge_radius: float = 125.0
@export var recharge_rate: float = 25.0

var sync_level: float = 500.0
var is_in_standby: bool = false
var _standby_timer: float = 0.0
var _ripple_time: float = 0.0
var _active_charging: bool = false

@onready var health_bar: Node2D = get_node_or_null("HealthBar") as Node2D


func _ready() -> void:
	add_to_group("buildings")
	add_to_group("energy_pads")
	add_to_group("recharge_stations")
	add_to_group("navigation_obstacles")
	sync_level = max_sync
	if health_bar != null:
		health_bar.visible = false
	queue_redraw()


func _process(delta: float) -> void:
	if is_in_standby:
		_standby_timer -= delta
		if _standby_timer <= 0.0:
			is_in_standby = false
			_standby_timer = 0.0
			sync_level = max_sync
		queue_redraw()
		return

	_active_charging = false
	var radius_sq: float = recharge_radius * recharge_radius
	var pulse_amount: float = recharge_rate * delta
	for bot: Node in get_tree().get_nodes_in_group("kinetic_bots"):
		if not bot is KineticBot or not is_instance_valid(bot):
			continue
		var bot_unit: KineticBot = bot as KineticBot
		if bot_unit.team_id != team_id or bot_unit.is_in_standby or bot_unit.is_benched:
			continue
		if global_position.distance_squared_to(bot_unit.global_position) <= radius_sq:
			_active_charging = true
			bot_unit.apply_sync_pulse(pulse_amount)

	_ripple_time += delta * (1.2 if _active_charging else 0.55)
	queue_redraw()


func _draw() -> void:
	var colors: Dictionary = TeamPalette.get_team_colors(team_id)
	var team_primary: Color = colors["primary"] as Color
	var ring_color: Color = Color(1.0, 0.76, 0.25) if is_in_standby else PAD_COLOR
	var glow_boost: float = 1.0 if _active_charging else 0.65

	# Concentric Olympic Recharge Pad rings
	draw_circle(Vector2.ZERO, 52.0, Color(0.05, 0.09, 0.15, 0.94))
	draw_circle(Vector2.ZERO, recharge_radius, Color(ring_color.r, ring_color.g, ring_color.b, 0.06 * glow_boost))
	draw_arc(Vector2.ZERO, recharge_radius, 0.0, TAU, 56, Color(ring_color.r, ring_color.g, ring_color.b, 0.35 * glow_boost), 1.8, true)

	for i in range(3):
		var frac: float = fposmod(_ripple_time + float(i) / 3.0, 1.0)
		var r: float = lerpf(16.0, 56.0, frac)
		var alpha: float = (1.0 - frac) * 0.8 * glow_boost
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(ring_color.r, ring_color.g, ring_color.b, alpha), 2.2, true)

	# Team identity ring & core sphere
	draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 48, team_primary, 2.8, true)
	draw_arc(Vector2.ZERO, 44.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0), 48, ring_color, 2.5, true)
	draw_circle(Vector2.ZERO, 13.0, team_primary)
	draw_circle(Vector2.ZERO, 6.0, Color.WHITE)


func get_navigation_bounds() -> Rect2:
	return Rect2(global_position - building_size * 0.5, building_size)


func get_spawn_position() -> Vector2:
	return global_position + Vector2(99.0, -49.5)


func modify_sync(delta_amount: float) -> void:
	if is_in_standby and delta_amount < 0.0:
		return

	sync_level = clampf(sync_level + delta_amount, 0.0, max_sync)
	if sync_level <= 0.0 and not is_in_standby:
		is_in_standby = true
		_standby_timer = maxf(standby_duration, 0.5)
	queue_redraw()


func take_damage(amount: float) -> void:
	if amount <= 0.0:
		return
	modify_sync(-amount)
