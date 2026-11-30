class_name RTSCamera
extends Camera2D

## كاميرا استراتيجية (RTS) تدعم التحريك بـ WASD / الأسهم، السحب بالزر الأوسط،
## والتقريب/التبعيد بعجلة الماوس مع حدود الخريطة وإعادة التمركز بـ Home.

@export var pan_speed: float = 780.0
@export var zoom_step: float = 0.12
@export var min_zoom: float = 0.24
@export var max_zoom: float = 1.75
@export var zoom_smoothing: float = 12.0

var map_bounds: Rect2 = Rect2(-1200.0, -200.0, 2400.0, 1400.0)
var home_position: Vector2 = Vector2.ZERO
var follow_target: Node2D = null

var _target_zoom: float = 0.78
var _is_dragging: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	enabled = true
	zoom = Vector2(_target_zoom, _target_zoom)


func configure_bounds(bounds: Rect2, focus_pos: Vector2) -> void:
	# هامش إضافي حول الخريطة وإزاحة التركيز الابتدائية للأسفل بحيث ترتفع ساحة اللعب للأعلى وتملأ الشاشة
	map_bounds = bounds.grow(280.0)
	var shifted := Vector2(focus_pos.x, focus_pos.y + 180.0)
	home_position = _clamp_pos(shifted)
	global_position = home_position


func focus_on(world_pos: Vector2) -> void:
	global_position = _clamp_pos(world_pos)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_zoom = clampf(_target_zoom + zoom_step, min_zoom, max_zoom)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_zoom = clampf(_target_zoom - zoom_step, min_zoom, max_zoom)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_dragging = mb.pressed
			_last_mouse_pos = mb.position
	elif event is InputEventMouseMotion and _is_dragging:
		var mm := event as InputEventMouseMotion
		var delta: Vector2 = (mm.position - _last_mouse_pos) / maxf(zoom.x, 0.1)
		global_position = _clamp_pos(global_position - delta)
		_last_mouse_pos = mm.position
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_HOME:
			focus_on(home_position)


func _process(delta: float) -> void:
	if follow_target != null and is_instance_valid(follow_target):
		global_position = _clamp_pos(global_position.lerp(follow_target.global_position, clampf(delta * 8.0, 0.0, 1.0)))
	else:
		var move_vec := Vector2.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			move_vec.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			move_vec.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move_vec.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move_vec.x += 1.0

		if move_vec != Vector2.ZERO:
			var speed_adj: float = pan_speed / maxf(zoom.x, 0.35)
			global_position = _clamp_pos(global_position + move_vec.normalized() * speed_adj * delta)

	var next_z: float = lerpf(zoom.x, _target_zoom, clampf(delta * zoom_smoothing, 0.0, 1.0))
	zoom = Vector2(next_z, next_z)


func _clamp_pos(pos: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, map_bounds.position.x, map_bounds.end.x),
		clampf(pos.y, map_bounds.position.y, map_bounds.end.y)
	)
