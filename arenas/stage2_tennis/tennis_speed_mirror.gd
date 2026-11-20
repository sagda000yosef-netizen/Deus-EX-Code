class_name TennisSpeedMirror
extends Area2D

## Stage 2 Dynamic Electromagnetic Speed Mirror positioned above/below the center net.
## Randomly switches every 4 seconds (or after ball contact) between Accelerator (1.65x)
## and Decelerator Drop-Shot (0.45x) modes to test robot reflexes and forward timing.

enum MirrorMode { ACCELERATOR, DECELERATOR }

const ACCEL_COLOR: Color = Color("#FF9100")
const DECEL_COLOR: Color = Color("#00E5FF")

@export var current_mode: MirrorMode = MirrorMode.ACCELERATOR
@export var switch_interval: float = 4.0
@export var mirror_radius: float = 34.0

var _switch_timer: float = 4.0
var _retrigger_cooldown: float = 0.0
var _pulse_phase: float = 0.0


func _ready() -> void:
	add_to_group("tennis_speed_mirrors")
	collision_layer = 4
	collision_mask = 8
	monitoring = true
	monitorable = true
	z_index = 3
	_switch_timer = switch_interval

	if get_node_or_null("CollisionShape2D") == null:
		var shape_node: CollisionShape2D = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = mirror_radius
		shape_node.shape = circle
		add_child(shape_node)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

	queue_redraw()


func _process(delta: float) -> void:
	_pulse_phase += delta * 3.5
	if _retrigger_cooldown > 0.0:
		_retrigger_cooldown = maxf(_retrigger_cooldown - delta, 0.0)

	_switch_timer -= delta
	if _switch_timer <= 0.0:
		_switch_timer = switch_interval
		_randomize_mode()

	queue_redraw()


func _randomize_mode() -> void:
	current_mode = MirrorMode.ACCELERATOR if (randi() % 2 == 0) else MirrorMode.DECELERATOR
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _retrigger_cooldown > 0.0:
		return
	if not body.is_in_group("tennis_balls") or not body.has_method("apply_speed_modifier"):
		return
	if body.get("is_waiting_serve") == true:
		return

	_retrigger_cooldown = 0.45
	var active_color: Color = ACCEL_COLOR if current_mode == MirrorMode.ACCELERATOR else DECEL_COLOR
	var bus: Node = get_node_or_null("/root/TelemetryBus")

	if current_mode == MirrorMode.ACCELERATOR:
		var jitter_deg: float = randf_range(-8.0, 8.0)
		body.call("apply_speed_modifier", 1.65, jitter_deg)
		if bus != null:
			bus.emit_signal("world_feedback_requested", global_position, ">> 1.65x BOOST", active_color, "mirror_score")
			var hit_team: int = int(body.get("last_hit_team"))
			if hit_team == 0 or hit_team == 1:
				bus.emit_signal("stat_mirror_tick_scored", hit_team, 3)
	else:
		body.call("apply_speed_modifier", 0.45, 0.0)
		if bus != null:
			bus.emit_signal("world_feedback_requested", global_position, "<< 0.45x DROP", active_color, "recharge_tick")

	_switch_timer = switch_interval
	_randomize_mode()


func _draw() -> void:
	var col: Color = ACCEL_COLOR if current_mode == MirrorMode.ACCELERATOR else DECEL_COLOR
	var pulse: float = 0.72 + 0.28 * sin(_pulse_phase)

	draw_circle(Vector2.ZERO, mirror_radius, Color(col.r, col.g, col.b, 0.11 * pulse))
	draw_arc(Vector2.ZERO, mirror_radius, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.55), 2.0, true)
	draw_arc(Vector2.ZERO, mirror_radius - 7.0, -0.8, 0.8, 16, col, 3.5, true)
	draw_arc(Vector2.ZERO, mirror_radius - 7.0, PI - 0.8, PI + 0.8, 16, col, 3.5, true)

	# Draw chevron vector symbol: >> for Accelerator, << for Decelerator
	var dir_sign: float = 1.0 if current_mode == MirrorMode.ACCELERATOR else -1.0
	for offset_x: float in [-7.0, 4.0]:
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(offset_x - 4.0 * dir_sign, -7.0),
			Vector2(offset_x + 4.0 * dir_sign, 0.0),
			Vector2(offset_x - 4.0 * dir_sign, 7.0),
		])
		draw_polyline(pts, Color.WHITE, 2.4, true)
