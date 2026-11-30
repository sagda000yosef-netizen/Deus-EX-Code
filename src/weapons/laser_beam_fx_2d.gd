class_name LaserBeamFX2D
extends Node2D

## تأثير بصري لشعاع الليزر التكتيكي — يُرسم مرة واحدة ويتلاشى عبر Tween دون حلقات _process.

var start_pos: Vector2 = Vector2.ZERO
var end_pos: Vector2 = Vector2(200.0, 0.0)
var beam_color: Color = Color("#38BDF8")
var duration: float = 0.18


func _ready() -> void:
	z_index = 15
	queue_redraw()
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, maxf(duration, 0.05))
	tw.finished.connect(queue_free)


func _draw() -> void:
	var outer := Color(beam_color.r, beam_color.g, beam_color.b, 0.35)
	draw_line(start_pos, end_pos, outer, 12.0, true)
	draw_line(start_pos, end_pos, beam_color, 5.0, true)
	draw_line(start_pos, end_pos, Color.WHITE, 2.0, true)
	draw_circle(start_pos, 7.0, beam_color)
	draw_circle(start_pos, 3.5, Color.WHITE)
	draw_circle(end_pos, 10.0, outer)
	draw_circle(end_pos, 5.0, Color.WHITE)
