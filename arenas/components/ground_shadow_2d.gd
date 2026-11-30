extends Node2D
class_name GroundShadow2D

@export_range(4.0, 64.0, 1.0) var radius: float = 20.0
@export_range(0.1, 0.6, 0.01) var squash: float = 0.28
@export_range(0.05, 0.8, 0.01) var opacity: float = 0.38


func _ready() -> void:
	z_index = -1
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, squash))
	draw_circle(Vector2.ZERO, radius, Color(0.005, 0.012, 0.025, opacity))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
