class_name PulseBolt2D
extends Area2D

## مقذوف البندقية سريعة الطلقات (غير مميت — يخفض sync_level للخصم دون عنف).

var direction: Vector2 = Vector2.RIGHT
var speed: float = 880.0
var sync_drain: float = 11.0
var knockback: float = 70.0
var max_range: float = 580.0
var accent_color: Color = Color("#00FFA3")
var owner_body: Node2D = null

var _traveled: float = 0.0
var _hit: bool = false


func _ready() -> void:
	collision_layer = 0
	if collision_mask == 1 or collision_mask == 0:
		collision_mask = 3
	monitoring = true
	monitorable = false
	z_index = 12

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(18.0, 6.0)
		col.shape = rect
		add_child(col)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	rotation = direction.angle()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _hit:
		return
	var step: Vector2 = direction * speed * delta
	global_position += step
	_traveled += step.length()
	if _traveled >= max_range:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _hit or body == null or body == owner_body:
		return
	_hit = true
	if body.has_method("apply_sync_impact"):
		var dir_sign: float = signf(direction.x)
		if is_zero_approx(dir_sign):
			dir_sign = 1.0
		body.call("apply_sync_impact", sync_drain, Vector2(dir_sign * knockback, -30.0))
	queue_free()


func _draw() -> void:
	draw_line(Vector2(-10.0, 0.0), Vector2(8.0, 0.0), Color(accent_color.r, accent_color.g, accent_color.b, 0.55), 7.0, true)
	draw_line(Vector2(-6.0, 0.0), Vector2(8.0, 0.0), Color.WHITE, 2.6, true)
	draw_circle(Vector2(8.0, 0.0), 3.2, accent_color)
