class_name RTSCamera
extends Camera2D

## كاميرا استراتيجية حرة (1998 RTS Free-Roaming 2D Scrolling):
## - تمرير بحواف الشاشة (Edge Scrolling) بـ 8 اتجاهات + WASD/الأسهم + السحب بالزر الأوسط
## - تقريب نحو مؤشر الماوس (Zoom-to-Cursor) وتنعيم الحركة + تقييد حسب حجم الشاشة
## - إشارات مرجعية (Ctrl+F1..F4 للحفظ و F1..F4 للاستدعاء) وإعادة التمركز بـ Home.

@export var pan_speed: float = 1180.0
@export var zoom_step: float = 0.12
@export var min_zoom: float = 0.36
@export var max_zoom: float = 1.65
@export var zoom_smoothing: float = 16.0
@export var pan_smoothing: float = 22.0
@export var fast_pan_multiplier: float = 1.65
@export var edge_scroll_enabled: bool = true
@export var edge_scroll_margin: float = 18.0
@export var zoom_to_cursor: bool = true
@export var auto_calibrate_stage_zoom: bool = true

var map_bounds: Rect2 = Rect2(-1200.0, -200.0, 2400.0, 1400.0)
var home_position: Vector2 = Vector2.ZERO
var follow_target: Node2D = null

var _target_zoom: float = 0.78
var _desired_position: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO
var _bookmarks: Dictionary = {}


func _ready() -> void:
	enabled = true
	zoom = Vector2(_target_zoom, _target_zoom)
	_desired_position = global_position


func configure_bounds(bounds: Rect2, focus_pos: Vector2) -> void:
	map_bounds = bounds.grow(160.0)
	if auto_calibrate_stage_zoom:
		if bounds.size.y <= 1850.0:
			_target_zoom = 0.94
		elif bounds.size.y <= 2650.0:
			_target_zoom = 0.84
		else:
			_target_zoom = 0.72
		zoom = Vector2(_target_zoom, _target_zoom)
	home_position = _clamp_pos(focus_pos)
	_desired_position = home_position
	global_position = home_position


func focus_on(world_pos: Vector2) -> void:
	follow_target = null
	_desired_position = _clamp_pos(world_pos)
	global_position = _desired_position


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_apply_zoom_delta(zoom_step)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_apply_zoom_delta(-zoom_step)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_dragging = mb.pressed
			_last_mouse_pos = mb.position
			if mb.pressed:
				follow_target = null
	elif event is InputEventMouseMotion and _is_dragging:
		var mm := event as InputEventMouseMotion
		var delta: Vector2 = (mm.position - _last_mouse_pos) / maxf(zoom.x, 0.1)
		_desired_position = _clamp_pos(_desired_position - delta)
		global_position = _desired_position
		_last_mouse_pos = mm.position
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_HOME:
				focus_on(home_position)
			else:
				var bm_idx: int = _bookmark_index(key.keycode)
				if bm_idx > 0:
					if key.ctrl_pressed:
						_bookmarks[bm_idx] = global_position
					elif _bookmarks.has(bm_idx):
						focus_on(_bookmarks[bm_idx] as Vector2)


func _apply_zoom_delta(step: float) -> void:
	var old_z: float = _target_zoom
	var new_z: float = clampf(old_z + step, min_zoom, max_zoom)
	if is_equal_approx(old_z, new_z):
		return
	if zoom_to_cursor and is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var mouse_offset: Vector2 = vp.get_mouse_position() - vp.get_visible_rect().size * 0.5
			var shift: Vector2 = mouse_offset * (1.0 / old_z - 1.0 / new_z)
			_desired_position = _clamp_pos(_desired_position + shift)
	_target_zoom = new_z


func _bookmark_index(keycode: int) -> int:
	match keycode:
		KEY_F1: return 1
		KEY_F2: return 2
		KEY_F3: return 3
		KEY_F4: return 4
		_: return 0


func _get_edge_scroll_vector() -> Vector2:
	if not edge_scroll_enabled or _is_dragging or not is_inside_tree():
		return Vector2.ZERO
	if DisplayServer.get_name().to_lower().contains("headless"):
		return Vector2.ZERO
	var vp: Viewport = get_viewport()
	if vp == null:
		return Vector2.ZERO
	var win: Window = vp.get_window()
	if win != null and not win.has_focus():
		return Vector2.ZERO
	var vrect: Rect2 = vp.get_visible_rect()
	if vrect.size.x < 64.0 or vrect.size.y < 64.0:
		return Vector2.ZERO
	var mpos: Vector2 = vp.get_mouse_position()
	if not vrect.has_point(mpos):
		return Vector2.ZERO
	var ev := Vector2.ZERO
	if mpos.x <= edge_scroll_margin:
		ev.x -= 1.0
	elif mpos.x >= vrect.size.x - edge_scroll_margin:
		ev.x += 1.0
	if mpos.y <= edge_scroll_margin:
		ev.y -= 1.0
	elif mpos.y >= vrect.size.y - edge_scroll_margin:
		ev.y += 1.0
	return ev


func _process(delta: float) -> void:
	var move_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_vec.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_vec.x += 1.0

	if move_vec == Vector2.ZERO:
		move_vec = _get_edge_scroll_vector()

	if move_vec != Vector2.ZERO:
		follow_target = null
		var speed_adj: float = pan_speed / maxf(zoom.x, 0.35)
		if Input.is_key_pressed(KEY_SHIFT):
			speed_adj *= fast_pan_multiplier
		_desired_position = _clamp_pos(_desired_position + move_vec.normalized() * speed_adj * delta)
	elif follow_target != null and is_instance_valid(follow_target):
		_desired_position = _clamp_pos(follow_target.global_position)

	if global_position.distance_squared_to(_desired_position) > 0.01:
		var pan_t: float = 1.0 - exp(-pan_smoothing * delta)
		global_position = _clamp_pos(global_position.lerp(_desired_position, pan_t))
	elif global_position != _desired_position:
		global_position = _desired_position

	if absf(zoom.x - _target_zoom) > 0.0005:
		var zoom_t: float = 1.0 - exp(-zoom_smoothing * delta)
		var next_z: float = lerpf(zoom.x, _target_zoom, zoom_t)
		zoom = Vector2(next_z, next_z)


func _clamp_pos(pos: Vector2) -> Vector2:
	var allowed: Rect2 = map_bounds.grow(420.0)
	if is_inside_tree() and get_viewport() != null:
		var vp_half: Vector2 = (get_viewport_rect().size * 0.5) / maxf(zoom.x, 0.2)
		var inset_x: float = minf(vp_half.x * 0.35, allowed.size.x * 0.4)
		var inset_y: float = minf(vp_half.y * 0.35, allowed.size.y * 0.4)
		allowed = allowed.grow_individual(-inset_x, -inset_y, -inset_x, -inset_y)
	if allowed.size.x <= 0.0 or allowed.size.y <= 0.0:
		return map_bounds.get_center()
	return Vector2(
		clampf(pos.x, allowed.position.x, allowed.end.x),
		clampf(pos.y, allowed.position.y, allowed.end.y)
	)
