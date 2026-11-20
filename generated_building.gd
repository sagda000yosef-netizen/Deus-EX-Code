extends StaticBody2D

@export var footprint_size := Vector2(54.0, 22.0)


func _ready() -> void:
	add_to_group("navigation_obstacles")


func get_navigation_bounds() -> Rect2:
	return Rect2(global_position - footprint_size * 0.5, footprint_size)
