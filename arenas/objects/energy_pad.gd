class_name ArenaEnergyPad
extends Area2D

## Cyber-Olympics Concentric Ripple Energy Pad (#00FFA3).
## Recharges sync_level for any overlapping KineticBot at 25.0 units/sec.

signal sync_pulse_applied(unit_id: String, amount: float)

const PAD_COLOR: Color = Color(0.0, 1.0, 0.639)

@export var pad_radius: float = 68.0
@export var recharge_per_second: float = 25.0
@export var team_id: int = -1

var is_in_standby: bool = false
var _ripple_time: float = 0.0
var _active_charging: bool = false
var _feedback_cooldown: float = 0.0


func _ready() -> void:
	add_to_group("energy_pads")
	add_to_group("recharge_stations")
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = true

	if get_node_or_null("CollisionShape2D") == null:
		var shape_node: CollisionShape2D = CollisionShape2D.new()
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = pad_radius
		shape_node.shape = circle
		add_child(shape_node)

	queue_redraw()


func _process(delta: float) -> void:
	_active_charging = false
	if _feedback_cooldown > 0.0:
		_feedback_cooldown = maxf(_feedback_cooldown - delta, 0.0)
	var pulse_amount: float = recharge_per_second * delta
	var bus: Node = get_node_or_null("/root/TelemetryBus")

	for body: Node2D in get_overlapping_bodies():
		if not body is KineticBot:
			continue
		var bot: KineticBot = body as KineticBot
		if bot.is_in_standby:
			continue
		if team_id >= 0 and bot.team_id != team_id:
			continue
		_active_charging = true
		bot.apply_sync_pulse(pulse_amount)
		sync_pulse_applied.emit(bot.get_unit_id(), pulse_amount)
		if bus != null:
			bus.emit_signal("stat_energy_recharged", bot.team_id, pulse_amount)
			if _feedback_cooldown <= 0.0:
				_feedback_cooldown = 0.85
				bus.emit_signal(
					"world_feedback_requested",
					bot.global_position + Vector2(0.0, -20.0),
					"+SYNC 🔋",
					PAD_COLOR,
					"recharge_tick"
				)

	_ripple_time += delta * (1.25 if _active_charging else 0.55)
	queue_redraw()


func _draw() -> void:
	var glow_boost: float = 1.0 if _active_charging else 0.62

	# 2.5D extruded platform shadow & beveled rim
	draw_circle(Vector2(3.0, 7.0), pad_radius + 2.0, Color(0.01, 0.02, 0.05, 0.52))
	draw_arc(Vector2(0.0, 4.0), pad_radius, 0.0, PI, 32, Color(PAD_COLOR.r * 0.35, PAD_COLOR.g * 0.35, PAD_COLOR.b * 0.35, 0.72), 4.0, true)

	# Translucent circular pad floor
	draw_circle(Vector2.ZERO, pad_radius, Color(PAD_COLOR.r, PAD_COLOR.g, PAD_COLOR.b, 0.08 * glow_boost))
	draw_arc(Vector2.ZERO, pad_radius, 0.0, TAU, 56, Color(PAD_COLOR.r, PAD_COLOR.g, PAD_COLOR.b, 0.55 * glow_boost), 2.5, true)
	draw_arc(Vector2.ZERO, pad_radius * 0.58, 0.0, TAU, 40, Color(PAD_COLOR.r, PAD_COLOR.g, PAD_COLOR.b, 0.35 * glow_boost), 1.8, true)

	# Expanding concentric Olympic energy ripples
	for i in range(3):
		var frac: float = fposmod(_ripple_time + float(i) / 3.0, 1.0)
		var r: float = lerpf(10.0, pad_radius, frac)
		var alpha: float = (1.0 - frac) * 0.72 * glow_boost
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(PAD_COLOR.r, PAD_COLOR.g, PAD_COLOR.b, alpha), 2.2, true)

	# Central emitter sphere
	draw_circle(Vector2.ZERO, 9.0, Color(PAD_COLOR.r, PAD_COLOR.g, PAD_COLOR.b, 0.85))
	draw_circle(Vector2.ZERO, 4.0, Color.WHITE)
