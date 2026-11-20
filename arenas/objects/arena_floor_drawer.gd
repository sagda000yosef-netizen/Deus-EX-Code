class_name ArenaFloorDrawer
extends Node2D

## Minimal, calm matte obsidian Cyber-Olympics court renderer for Stage 1.
## Draws only a clean arena perimeter, subtle center divider line, and single center circle.

const STADIUM_BG_COLOR: Color = Color("#0A0E17")

@export var arena_center: Vector2 = Vector2(0.0, 620.0)
@export var arena_bounds: Rect2 = Rect2(-1400.0, -100.0, 2800.0, 1500.0)
@export var stadium_rect: Rect2 = Rect2(-480.0, 390.0, 960.0, 460.0)


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	# Clean matte obsidian arena surface
	draw_rect(arena_bounds.grow(600.0), STADIUM_BG_COLOR, true)

	# 2.5D extruded arena slab bottom wall & drop shadow
	var slab_shadow: Rect2 = Rect2(stadium_rect.position + Vector2(6.0, 18.0), stadium_rect.size)
	draw_rect(slab_shadow, Color(0.01, 0.02, 0.05, 0.72), true)
	var slab_extrude: Rect2 = Rect2(
		Vector2(stadium_rect.position.x, stadium_rect.end.y),
		Vector2(stadium_rect.size.x, 16.0)
	)
	draw_rect(slab_extrude, Color("#0E1D34"), true)
	draw_rect(slab_extrude, Color(0.0, 0.85, 1.0, 0.25), false, 1.5)

	# 2.5D arena top surface + perspective depth grid
	draw_rect(stadium_rect, Color("#0B1424"), true)
	var grid_col: Color = Color(0.14, 0.48, 0.76, 0.10)
	for col_i: int in range(1, 8):
		var t: float = float(col_i) / 8.0
		var top_x: float = lerpf(stadium_rect.position.x + 28.0, stadium_rect.end.x - 28.0, t)
		var bot_x: float = lerpf(stadium_rect.position.x, stadium_rect.end.x, t)
		draw_line(Vector2(top_x, stadium_rect.position.y), Vector2(bot_x, stadium_rect.end.y), grid_col, 1.2, true)
	for row_i: int in range(1, 5):
		var row_y: float = lerpf(stadium_rect.position.y, stadium_rect.end.y, float(row_i) / 5.0)
		draw_line(Vector2(stadium_rect.position.x, row_y), Vector2(stadium_rect.end.x, row_y), grid_col, 1.2, true)

	# 2.5D beveled outer court perimeter
	draw_rect(stadium_rect, Color(0.18, 0.68, 0.92, 0.42), false, 2.5)

	# Subtle center court divider line
	draw_line(
		Vector2(arena_center.x, stadium_rect.position.y),
		Vector2(arena_center.x, stadium_rect.end.y),
		Color(0.20, 0.62, 0.84, 0.20),
		1.8,
		true
	)

	# 2.5D foreshortened Olympic center ring
	_draw_25d_ellipse_arc(arena_center + Vector2(0.0, 4.0), 70.0, 50.0, Color(0.0, 0.45, 0.65, 0.16), 2.5)
	_draw_25d_ellipse_arc(arena_center, 68.0, 48.0, Color(0.0, 0.94, 1.0, 0.30), 2.0)
	draw_circle(arena_center, 4.5, Color(0.55, 0.92, 1.0, 0.55))


func _draw_25d_ellipse_arc(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(49):
		var a: float = float(i) / 48.0 * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width, true)
