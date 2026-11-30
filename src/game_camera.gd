class_name GameCamera
extends Camera2D

## كاميرا المرحلة الجانبية 2D (Street Fighter / Room-Gated Camera).
## تقفل الكاميرا على منتصف الغرفة تلقائياً عندما يساوي عرض الغرفة عرض العرض (1024 بكسل).

@export var target_path: NodePath
@export var viewport_width: float = 1024.0
@export var viewport_height: float = 768.0
@export var transition_duration: float = 0.35
@export var follow_smooth_speed: float = 10.0

var _target: Node2D = null
var _current_room_rect: Rect2 = Rect2(0.0, 0.0, 1024.0, 768.0)
var _locked_to_center: bool = true
var _move_tween: Tween = null


func _ready() -> void:
	add_to_group("game_camera")
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	enabled = true
	make_current()
	_resolve_target()


func _resolve_target() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node2D
	if _target == null:
		var tree: SceneTree = get_tree()
		if tree != null:
			_target = tree.get_first_node_in_group("player") as Node2D


func _physics_process(delta: float) -> void:
	if _locked_to_center:
		return
	if _target == null or not is_instance_valid(_target):
		_resolve_target()
		return

	var half_w: float = viewport_width * 0.5
	var half_h: float = viewport_height * 0.5
	var min_x: float = _current_room_rect.position.x + half_w
	var max_x: float = maxf(_current_room_rect.end.x - half_w, min_x)
	var min_y: float = _current_room_rect.position.y + half_h
	var max_y: float = maxf(_current_room_rect.end.y - half_h, min_y)

	var desired_pos := Vector2(
		clampf(_target.global_position.x, min_x, max_x),
		clampf(_target.global_position.y, min_y, max_y)
	)
	global_position = global_position.lerp(desired_pos, clampf(delta * follow_smooth_speed, 0.0, 1.0))


func set_room_bounds(room_rect: Rect2, instant: bool = false) -> void:
	_current_room_rect = room_rect
	limit_left = int(roundf(room_rect.position.x))
	limit_top = int(roundf(room_rect.position.y))
	limit_right = int(roundf(room_rect.end.x))
	limit_bottom = int(roundf(room_rect.end.y))

	_locked_to_center = is_equal_approx(room_rect.size.x, viewport_width)
	var destination: Vector2 = room_rect.get_center()
	if not _locked_to_center and _target != null and is_instance_valid(_target):
		var half_w: float = viewport_width * 0.5
		var half_h: float = viewport_height * 0.5
		destination = Vector2(
			clampf(_target.global_position.x, room_rect.position.x + half_w, maxf(room_rect.end.x - half_w, room_rect.position.x + half_w)),
			clampf(_target.global_position.y, room_rect.position.y + half_h, maxf(room_rect.end.y - half_h, room_rect.position.y + half_h))
		)

	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()

	if instant or transition_duration <= 0.01:
		global_position = destination
		return

	_move_tween = create_tween()
	_move_tween.set_trans(Tween.TRANS_CUBIC)
	_move_tween.set_ease(Tween.EASE_OUT)
	_move_tween.tween_property(self, "global_position", destination, transition_duration)
