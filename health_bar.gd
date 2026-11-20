extends Node2D

@export var bar_size := Vector2(40.0, 5.0)
@export var fill_color := Color(0.15, 0.92, 0.95)
@export var low_sync_color := Color(0.95, 0.25, 0.65)
@export var standby_color := Color(1.0, 0.72, 0.15)

var sync_ratio := 1.0
var is_standby := false


func set_sync(current_sync: float, max_sync: float) -> void:
	sync_ratio = clampf(current_sync / max_sync, 0.0, 1.0) if max_sync > 0.0 else 0.0
	queue_redraw()


func set_health(current_health: float, max_health: float) -> void:
	set_sync(current_health, max_health)


func set_standby(in_standby: bool) -> void:
	if is_standby != in_standby:
		is_standby = in_standby
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(-bar_size * 0.5, bar_size)
	draw_rect(rect, Color(0.08, 0.10, 0.14, 0.95), true)
	var fill_width := bar_size.x * (1.0 if is_standby else sync_ratio)
	var fill_rect := Rect2(rect.position, Vector2(fill_width, bar_size.y))
	var bar_color := standby_color if is_standby else low_sync_color.lerp(fill_color, sync_ratio)
	draw_rect(fill_rect, bar_color, true)
	draw_rect(rect, Color(0.05, 0.07, 0.10), false, 1.0)
