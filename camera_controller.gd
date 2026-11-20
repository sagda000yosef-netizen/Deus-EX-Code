extends Camera2D

@export var speed: float = 300.0
@export var zoom_speed: float = 0.1
@export var min_zoom: float = 0.5
@export var max_zoom: float = 2.0
@export var bounds: Rect2 = Rect2(-1400.0, -100.0, 2800.0, 1500.0)

var target_zoom: Vector2 = Vector2(0.85, 0.85)

func _ready() -> void:
	zoom = Vector2(0.85, 0.85)
	target_zoom = zoom

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_zoom = (target_zoom * (1.0 + zoom_speed)).clamp(Vector2.ONE * min_zoom, Vector2.ONE * max_zoom)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_zoom = (target_zoom * (1.0 - zoom_speed)).clamp(Vector2.ONE * min_zoom, Vector2.ONE * max_zoom)

func _process(delta: float) -> void:
	# تكبير وتصغير سلس
	zoom = zoom.lerp(target_zoom, delta * 10.0)

	var direction := Vector2.ZERO

	if Input.is_action_pressed("cam_right") or Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D):
		direction.x += 1
	if Input.is_action_pressed("cam_left") or Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A):
		direction.x -= 1
	if Input.is_action_pressed("cam_down") or Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S):
		direction.y += 1
	if Input.is_action_pressed("cam_up") or Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W):
		direction.y -= 1

	if direction != Vector2.ZERO:
		position += direction.normalized() * (speed / zoom.x) * delta

	# تقييد حركة الكاميرا داخل حدود الخريطة
	if bounds.size.x > 0 and bounds.size.y > 0:
		var half_view := (get_viewport_rect().size / zoom) * 0.5
		position.x = clampf(position.x, bounds.position.x + half_view.x, bounds.end.x - half_view.x)
		position.y = clampf(position.y, bounds.position.y + half_view.y, bounds.end.y - half_view.y)

