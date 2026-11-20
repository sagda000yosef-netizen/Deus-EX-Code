class_name BroadcastCamera3D
extends Camera3D

## Orthographic 2.5D camera with isometric, tactical, and side views.

const MIN_ORTHOGRAPHIC_SIZE: float = 12.0
const MAX_ORTHOGRAPHIC_SIZE: float = 48.0
const WHEEL_ZOOM_FACTOR: float = 1.12

enum ViewAngle { ISOMETRIC, TOP_TACTICAL, DYNAMIC_COURT_SIDE }

var current_angle: ViewAngle = ViewAngle.ISOMETRIC
var desired_position: Vector3 = Vector3(16.0, 20.0, 16.0)
var _target_size: float = 24.0


func _ready() -> void:
	add_to_group("broadcast_cameras_3d")
	# تفعيل إجباري للكاميرا ثلاثية الأبعاد
	current = true
	make_current()
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = 24.0
	_target_size = size
	global_position = desired_position
	look_at(Vector3(0.0, 0.5, 0.0), Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var button_event: InputEventMouseButton = event as InputEventMouseButton
		if button_event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_adjust_zoom(1.0 / WHEEL_ZOOM_FACTOR)
		elif button_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_adjust_zoom(WHEEL_ZOOM_FACTOR)
	elif event is InputEventMagnifyGesture:
		var magnify_event: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		_adjust_zoom(1.0 / magnify_event.factor)


func _process(delta: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null or not is_inside_tree():
		return

	size = lerpf(size, _target_size, clampf(delta * 10.0, 0.0, 1.0))

	var ball_pos: Vector3 = Vector3.ZERO
	var balls: Array[Node] = tree.get_nodes_in_group("tennis_balls_3d")
	if not balls.is_empty() and is_instance_valid(balls[0]) and balls[0] is Node3D:
		ball_pos = (balls[0] as Node3D).global_position

	match current_angle:
		ViewAngle.ISOMETRIC:
			desired_position = Vector3(16.0, 20.0, 16.0)
		ViewAngle.TOP_TACTICAL:
			desired_position = Vector3(0.0, 28.0, 2.5)
		ViewAngle.DYNAMIC_COURT_SIDE:
			desired_position = Vector3(-22.0, 10.0, ball_pos.z * 0.5)

	# تحريك موقع الكاميرا بنعومة فائقة
	global_position = global_position.lerp(desired_position, clampf(5.0 * delta, 0.0, 1.0))

	var look_target: Vector3 = Vector3(0.0, 0.5, 0.0)
	if global_position.distance_squared_to(look_target) > 0.01:
		look_at(look_target, Vector3.UP)


func _adjust_zoom(size_factor: float) -> void:
	if size_factor <= 0.0:
		return
	_target_size = clampf(
		_target_size * size_factor,
		MIN_ORTHOGRAPHIC_SIZE,
		MAX_ORTHOGRAPHIC_SIZE
	)


## دالة لتبديل زاوية التصوير السينمائية (يمكن ربطها بزر الكاميرا أو تسجيل النقاط)
func cycle_camera_angle() -> void:
	current_angle = ((int(current_angle) + 1) % 3) as ViewAngle
