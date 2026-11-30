class_name BroadcastCamera2D
extends Camera2D

## كاميرا الإخراج التلفزيوني الذكية (Broadcast Camera2D).
## تتكامل مع BroadcastCameraDirector للتتبع التلقائي للكرة واللاعبين مع الحفاظ على دعم التكبير والتحكم اليدوي.

@export var follow_speed: float = 8.0
@export var speed: float = 300.0
@export var zoom_speed: float = 0.1
@export var min_zoom: float = 0.5
@export var max_zoom: float = 2.0
@export var bounds: Rect2 = Rect2(-1400.0, -100.0, 2800.0, 1500.0)

var current_target: Node2D = null
var target_zoom: Vector2 = Vector2(1.15, 1.15)
var _manual_override_timer: float = 0.0


func _ready() -> void:
	# إجبار المحرك على اعتماد هذه الكاميرا ككاميرا وحيدة نشطة
	enabled = true
	make_current()

	# تفعيل التنعيم التلقائي لحركة الكاميرا
	position_smoothing_enabled = true
	position_smoothing_speed = 6.0

	# عمل تقريب مبدئي (Zoom) لكي تلاحظ حركة الكاميرا بوضوح داخل الاستاد
	zoom = Vector2(1.15, 1.15)
	target_zoom = zoom

	# تسجيل هذه الكاميرا لدى مدير البث التلفزيوني تلقائياً
	var director: Node = _get_director()
	if director != null:
		director.set("active_camera", self)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_zoom = (target_zoom * (1.0 + zoom_speed)).clamp(Vector2.ONE * min_zoom, Vector2.ONE * max_zoom)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_zoom = (target_zoom * (1.0 - zoom_speed)).clamp(Vector2.ONE * min_zoom, Vector2.ONE * max_zoom)


func _process(delta: float) -> void:
	# تكبير وتصغير سلس
	zoom = zoom.lerp(target_zoom, clampf(delta * 10.0, 0.0, 1.0))

	var direction: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_L):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_J):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_K):
		direction.y += 1.0
	if Input.is_key_pressed(KEY_I):
		direction.y -= 1.0

	if direction != Vector2.ZERO:
		position += direction.normalized() * (speed / maxf(zoom.x, 0.1)) * delta
		_manual_override_timer = 1.5
		_clamp_to_bounds()
		return

	if _manual_override_timer > 0.0:
		_manual_override_timer = maxf(_manual_override_timer - delta, 0.0)
		_clamp_to_bounds()
		return

	var director: Node = _get_director()
	if director == null:
		return
	if director.has_method("is_transitioning") and director.call("is_transitioning") == true:
		return

	var mode_val: int = int(director.get("current_mode"))
	var director_target: Node2D = director.get("target_node") as Node2D
	if not is_instance_valid(director_target):
		director_target = current_target

	# تحديد الهدف بناءً على وضع الكاميرا الحالي
	match mode_val:
		BroadcastCameraDirector.CamMode.BROADCAST_SIDE:
			global_position = global_position.lerp(_get_stage_center(), clampf(follow_speed * delta, 0.0, 1.0))
		BroadcastCameraDirector.CamMode.PLAYER_FOLLOW:
			if is_instance_valid(director_target):
				var target_pos: Vector2 = director_target.global_position
				global_position = global_position.lerp(target_pos, clampf(follow_speed * delta, 0.0, 1.0))
		BroadcastCameraDirector.CamMode.TACTICAL_TOP_DOWN:
			# تثبيت الكاميرا في منتصف الاستاد لرؤية الملعب والجمهور بالكامل
			global_position = global_position.lerp(_get_stage_center(), clampf(follow_speed * delta, 0.0, 1.0))

	_clamp_to_bounds()


func _get_stage_center() -> Vector2:
	var tree: SceneTree = get_tree()
	if tree != null:
		var gm: Node = tree.get_first_node_in_group("game_manager")
		if gm != null and int(gm.get("active_stage")) == 1:
			return Vector2(0.0, 620.0)
	return Vector2(576.0, 324.0)


func _clamp_to_bounds() -> void:
	if bounds.size.x > 0.0 and bounds.size.y > 0.0:
		var half_view: Vector2 = (get_viewport_rect().size / zoom) * 0.5
		if bounds.size.x > half_view.x * 2.0:
			position.x = clampf(position.x, bounds.position.x + half_view.x, bounds.end.x - half_view.x)
		if bounds.size.y > half_view.y * 2.0:
			position.y = clampf(position.y, bounds.position.y + half_view.y, bounds.end.y - half_view.y)


func _get_director() -> Node:
	return get_node_or_null("/root/BroadcastCameraDirector")
