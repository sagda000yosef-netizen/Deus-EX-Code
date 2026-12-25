extends Node

## مركز إدخال اللاعب الموحّد (PlayerInputHub Autoload).
## يوحّد التحكم الكامل للاعب عبر الكيبورد والماوس، الهاتف باللمس، وذراع التحكم (GamePad)
## في جميع مراحل اللعبة، مع الكشف التلقائي عن جهاز الإدخال النشط واحترام حالة الإيقاف المؤقت.

signal input_mode_changed(mode_id: String)
signal manual_control_changed(enabled: bool)
signal control_guide_toggled()
signal primary_action_triggered()
signal jump_triggered()
signal back_requested()
signal touch_controls_mode_changed(mode: String)
signal quick_slot_triggered(slot_index: int)
signal throttle_step_triggered(delta_step: float)

const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")

var active_input_mode: String = "keyboard"
var manual_control_enabled: bool = true
var mobile_controls_forced: bool = false
var virtual_move_vector: Vector2 = Vector2.ZERO
var virtual_aim_vector: Vector2 = Vector2.ZERO
var virtual_interact_held: bool = false
var virtual_fire_held: bool = false
var virtual_stance: int = 0

var _lt_down: bool = false
var _rt_down: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if PLATFORM.is_android() and get_tree() != null:
		get_tree().set_quit_on_go_back(false)
	if PLATFORM.is_mobile():
		active_input_mode = "mobile"
		mobile_controls_forced = true
	elif not Input.get_connected_joypads().is_empty():
		active_input_mode = "gamepad"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back_requested.emit()


func _input(event: InputEvent) -> void:
	if event == null:
		return

	_detect_input_mode(event)

	var text_focused: bool = _is_text_input_focused()
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			# F1 فقط: H محجوز لأمر "إيقاف الوحدات" (Hold) في الساحة الاستراتيجية
			if ke.keycode == KEY_F1:
				control_guide_toggled.emit()
				return
			var is_alt_enter: bool = (
				ke.alt_pressed
				and (ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER)
			)
			if ke.keycode == KEY_F11 or is_alt_enter:
				toggle_fullscreen()
				var vp: Viewport = get_viewport()
				if vp != null:
					vp.set_input_as_handled()
				return
	elif event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_BACK:
			control_guide_toggled.emit()
			return

	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return

	if event is InputEventKey:
		if text_focused:
			return
		var key_ev: InputEventKey = event as InputEventKey
		if not key_ev.pressed or key_ev.echo:
			return
		match key_ev.keycode:
			KEY_F1:
				pass # معالج في الأعلى
			KEY_F2:
				quick_slot_triggered.emit(1)
			KEY_F3:
				quick_slot_triggered.emit(2)
			KEY_F4:
				quick_slot_triggered.emit(3)
			KEY_F5:
				quick_slot_triggered.emit(4)
			KEY_F6:
				quick_slot_triggered.emit(5)
			KEY_F7:
				quick_slot_triggered.emit(6)
			KEY_SPACE:
				primary_action_triggered.emit()
			KEY_BRACKETRIGHT, KEY_EQUAL:
				throttle_step_triggered.emit(0.25)
			KEY_BRACKETLEFT, KEY_MINUS:
				throttle_step_triggered.emit(-0.25)
	elif event is InputEventJoypadButton:
		var pad_ev: InputEventJoypadButton = event as InputEventJoypadButton
		if not pad_ev.pressed:
			return
		match pad_ev.button_index:
			JOY_BUTTON_A:
				primary_action_triggered.emit()
			JOY_BUTTON_LEFT_SHOULDER:
				quick_slot_triggered.emit(1)
			JOY_BUTTON_RIGHT_SHOULDER:
				quick_slot_triggered.emit(2)
			JOY_BUTTON_Y:
				quick_slot_triggered.emit(3)
			JOY_BUTTON_B:
				quick_slot_triggered.emit(4)
			JOY_BUTTON_X:
				quick_slot_triggered.emit(6)
			JOY_BUTTON_LEFT_STICK:
				throttle_step_triggered.emit(0.25)


func _process(_delta: float) -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		_lt_down = false
		_rt_down = false
		virtual_move_vector = Vector2.ZERO
		virtual_aim_vector = Vector2.ZERO
		virtual_interact_held = false
		virtual_fire_held = false
		return

	var lt_now: bool = false
	var rt_now: bool = false
	for pad_id: int in Input.get_connected_joypads():
		if Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_LEFT) > 0.55:
			lt_now = true
		if Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_RIGHT) > 0.55:
			rt_now = true

	if lt_now and not _lt_down:
		set_input_mode("gamepad")
		quick_slot_triggered.emit(5)
	if rt_now and not _rt_down:
		set_input_mode("gamepad")
		primary_action_triggered.emit()
	_lt_down = lt_now
	_rt_down = rt_now


func get_move_vector() -> Vector2:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return Vector2.ZERO

	var move_vec: Vector2 = Vector2.ZERO
	if not _is_text_input_focused():
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move_vec.x += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move_vec.x -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			move_vec.y += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			move_vec.y -= 1.0

	for pad_id: int in Input.get_connected_joypads():
		var stick_x: float = Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X)
		var stick_y: float = Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_Y)
		var stick_v: Vector2 = Vector2(stick_x, stick_y)
		if stick_v.length() > 0.22:
			move_vec += stick_v
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_RIGHT):
			move_vec.x += 1.0
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_LEFT):
			move_vec.x -= 1.0
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_DOWN):
			move_vec.y += 1.0
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_UP):
			move_vec.y -= 1.0

	if virtual_move_vector.length_squared() > 0.002:
		move_vec += virtual_move_vector

	return move_vec.limit_length(1.0)


func get_aim_vector(fallback_dir: Vector2) -> Vector2:
	if virtual_aim_vector.length_squared() > 0.04:
		return virtual_aim_vector.normalized()
	for pad_id: int in Input.get_connected_joypads():
		var aim_x: float = Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X)
		var aim_y: float = Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y)
		var stick_aim: Vector2 = Vector2(aim_x, aim_y)
		if stick_aim.length() > 0.28:
			return stick_aim.normalized()
	return fallback_dir


func is_interact_held() -> bool:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return false
	if virtual_interact_held:
		return true
	if not _is_text_input_focused() and Input.is_key_pressed(KEY_E):
		return true
	for pad_id: int in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_X):
			return true
	return false


func set_input_mode(mode_id: String, force_mobile: bool = false) -> void:
	if mode_id != "keyboard" and mode_id != "mobile" and mode_id != "gamepad":
		return
	mobile_controls_forced = (mode_id == "mobile") and (force_mobile or DisplayServer.is_touchscreen_available())
	if mode_id != "mobile":
		virtual_move_vector = Vector2.ZERO
		virtual_interact_held = false
	if active_input_mode != mode_id:
		active_input_mode = mode_id
		input_mode_changed.emit(active_input_mode)
	elif mode_id == "mobile":
		input_mode_changed.emit(active_input_mode)


func set_manual_control(enabled: bool) -> void:
	if manual_control_enabled != enabled:
		manual_control_enabled = enabled
		manual_control_changed.emit(manual_control_enabled)


func toggle_manual_control() -> bool:
	set_manual_control(not manual_control_enabled)
	return manual_control_enabled


func set_virtual_move_vector(vec: Vector2) -> void:
	virtual_move_vector = vec.limit_length(1.0)


func set_virtual_aim_vector(vec: Vector2) -> void:
	virtual_aim_vector = vec.limit_length(1.0)


func set_virtual_interact_held(held: bool) -> void:
	virtual_interact_held = held


func set_virtual_fire_held(held: bool) -> void:
	virtual_fire_held = held


func is_virtual_fire_held() -> bool:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return false
	return virtual_fire_held


func set_virtual_stance(stance: int) -> void:
	virtual_stance = clampi(stance, 0, 2)


func get_virtual_stance() -> int:
	return virtual_stance


func emit_virtual_jump() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return
	jump_triggered.emit()


func set_touch_controls_mode(mode: String) -> String:
	var saved: String = PLATFORM.set_touch_controls_mode(mode)
	touch_controls_mode_changed.emit(saved)
	input_mode_changed.emit(active_input_mode)
	return saved


func get_touch_controls_mode() -> String:
	return PLATFORM.get_touch_controls_mode()


func emit_virtual_primary_action() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return
	primary_action_triggered.emit()


func emit_virtual_quick_slot(slot_idx: int) -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return
	quick_slot_triggered.emit(slot_idx)


func request_toggle_guide() -> void:
	control_guide_toggled.emit()


func should_show_mobile_controls() -> bool:
	var mode: String = PLATFORM.get_touch_controls_mode()
	if mode == "hidden":
		return false
	if mode == "always":
		return true
	return active_input_mode == "mobile" or mobile_controls_forced or PLATFORM.is_mobile()


func is_fullscreen() -> bool:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return false
	var mode: int = DisplayServer.window_get_mode()
	return (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)


func toggle_fullscreen() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var next_mode: int = (
		DisplayServer.WINDOW_MODE_MAXIMIZED
		if is_fullscreen()
		else DisplayServer.WINDOW_MODE_FULLSCREEN
	)
	DisplayServer.window_set_mode(next_mode)


func _detect_input_mode(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		set_input_mode("gamepad")
	elif event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(jm.axis_value) > 0.25:
			set_input_mode("gamepad")
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		set_input_mode("mobile", true)
	elif event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not mobile_controls_forced and not _is_text_input_focused():
			if active_input_mode != "keyboard":
				set_input_mode("keyboard", false)


func _is_text_input_focused() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var focus_owner: Control = vp.gui_get_focus_owner()
	return focus_owner is LineEdit or focus_owner is TextEdit
