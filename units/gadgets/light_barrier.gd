class_name LightBarrier
extends StaticBody2D

## Temporary non-lethal holographic containment wall.
## Blocks rival KineticBots smoothly via rectangular collision shape and fades out
## automatically after 4.5 seconds using a Tween.

@export var team_id: int = 1
@export var duration: float = 4.5
@export var barrier_size: Vector2 = Vector2(16.0, 110.0)

var _wave_phase: float = 0.0


func _ready() -> void:
	add_to_group("light_barriers")
	collision_layer = 1
	collision_mask = 0
	z_index = 4

	if get_node_or_null("CollisionShape2D") == null:
		var shape_node: CollisionShape2D = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		var rect_shape: RectangleShape2D = RectangleShape2D.new()
		rect_shape.size = barrier_size
		shape_node.shape = rect_shape
		add_child(shape_node)

	var hold_time: float = maxf(duration - 0.65, 0.5)
	var fade_tween: Tween = create_tween()
	fade_tween.tween_interval(hold_time)
	fade_tween.tween_property(self, "modulate:a", 0.0, 0.65)
	fade_tween.tween_callback(queue_free)

	queue_redraw()


func _process(delta: float) -> void:
	_wave_phase += delta * 10.0
	queue_redraw()


func _draw() -> void:
	var palette: Dictionary = TeamPalette.get_team_colors(team_id)
	var primary_color: Color = palette.get("primary", Color("#00F0FF")) as Color
	var glow_color: Color = palette.get("glow", Color("#80F8FF")) as Color

	var half_len: float = barrier_size.y * 0.5
	var top_anchor: Vector2 = Vector2(0.0, -half_len)
	var bottom_anchor: Vector2 = Vector2(0.0, half_len)

	# Outer soft holographic energy glow beam
	draw_line(top_anchor, bottom_anchor, Color(primary_color.r, primary_color.g, primary_color.b, 0.28), 14.0, true)

	# Two intertwined sinusoidal laser wave ribbons between the emitter anchors
	var wave_pts_a: PackedVector2Array = PackedVector2Array()
	var wave_pts_b: PackedVector2Array = PackedVector2Array()
	var steps: int = 24
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var y_pos: float = lerpf(-half_len + 6.0, half_len - 6.0, t)
		var envelope: float = sin(t * PI)
		var x_offset_a: float = sin(t * TAU * 2.0 + _wave_phase) * 5.2 * envelope
		var x_offset_b: float = sin(t * TAU * 2.0 - _wave_phase + PI) * 5.2 * envelope
		wave_pts_a.append(Vector2(x_offset_a, y_pos))
		wave_pts_b.append(Vector2(x_offset_b, y_pos))

	draw_polyline(wave_pts_a, Color(primary_color.r, primary_color.g, primary_color.b, 0.88), 2.4, true)
	draw_polyline(wave_pts_b, Color(glow_color.r, glow_color.g, glow_color.b, 0.78), 2.0, true)
	draw_line(top_anchor, bottom_anchor, Color(1.0, 1.0, 1.0, 0.90), 2.0, true)

	# Twin circular emitter capsule anchors at both ends
	for anchor: Vector2 in [top_anchor, bottom_anchor]:
		draw_circle(anchor, 8.5, Color(0.06, 0.10, 0.18, 0.95))
		draw_arc(anchor, 8.5, 0.0, TAU, 24, primary_color, 2.2, true)
		draw_circle(anchor, 4.2, glow_color)
		draw_circle(anchor, 2.0, Color.WHITE)
