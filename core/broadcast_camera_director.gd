extends Node

## محرك إخراج الكاميرات التلفزيوني الذكي (Broadcast Camera Director Autoload).
## يدير الانتقالات السلسة بين زوايا الاستاد واللقطات البطيئة (Slow-Mo) وتتبع اللاعب.

enum CamMode {
	TACTICAL_TOP_DOWN, # كاميرا علوية واسعة للمهندس (مراقبة الاستاد والجمهور)
	BROADCAST_SIDE,    # كاميرا جانبية تلفزيونية كلاسيكية (تتبع مسار الكرة واللاعبين)
	PLAYER_FOLLOW,     # كاميرا مقربة تتبع روبوت اللاعب أثناء الاشتباك
	REPLAY_SLOW_MO     # كاميرا حركة سحرية بطيئة (Slow-Mo) عند تسجيل النقاط القوية
}

var current_mode: CamMode = CamMode.BROADCAST_SIDE
var active_camera: Camera2D = null
var target_node: Node2D = null
var _active_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_resolve_active_camera()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if not is_instance_valid(active_camera):
		_resolve_active_camera()
		if not is_instance_valid(active_camera):
			return

	if current_mode == CamMode.PLAYER_FOLLOW and is_instance_valid(target_node):
		active_camera.global_position = active_camera.global_position.lerp(
			target_node.global_position,
			clampf(delta * 6.0, 0.0, 1.0)
		)


func _resolve_active_camera() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		active_camera = vp.get_camera_2d()


func is_transitioning() -> bool:
	return _active_tween != null and _active_tween.is_running()


## تبديل وضع الكاميرا مع تأثير انتقال سلس (Smooth Interpolation / Tween)
func switch_camera_mode(new_mode: CamMode, custom_target: Node2D = null) -> void:
	current_mode = new_mode
	if custom_target != null:
		target_node = custom_target
	_resolve_active_camera()

	match current_mode:
		CamMode.TACTICAL_TOP_DOWN:
			_tween_to_position(_get_arena_center(), 0.78, 0.85) # رؤية كاملة للاستاد والجمهور
		CamMode.BROADCAST_SIDE:
			_tween_to_position(_get_arena_center(), 0.85, 1.0)  # منظور البث الرياضي القياسي
		CamMode.PLAYER_FOLLOW:
			if is_instance_valid(target_node):
				_tween_to_position(target_node.global_position, 1.05, 0.45)
				print("Camera Director: Locked to Player / Ball action.")
		CamMode.REPLAY_SLOW_MO:
			Engine.time_scale = 0.35 # إبطاء الزمن للحظات الإثارة (Cinematic Slow-Mo)
			await get_tree().create_timer(1.2, true, false, true).timeout
			Engine.time_scale = 1.0  # استعادة السرعة الطبيعية
			switch_camera_mode(CamMode.BROADCAST_SIDE)


func _get_arena_center() -> Vector2:
	var tree: SceneTree = get_tree()
	if tree != null:
		var gm: Node = tree.get_first_node_in_group("game_manager")
		if gm != null and int(gm.get("active_stage")) == 1:
			return Vector2(0.0, 620.0)
	return Vector2(576.0, 324.0)


func _tween_to_position(pos: Vector2, zoom_val: float, duration: float) -> void:
	if not is_instance_valid(active_camera):
		return
	if _active_tween != null and _active_tween.is_running():
		_active_tween.kill()

	var target_zoom_vec: Vector2 = Vector2(zoom_val, zoom_val)
	if "target_zoom" in active_camera:
		active_camera.set("target_zoom", target_zoom_vec)

	_active_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween.tween_property(active_camera, "global_position", pos, duration)
	_active_tween.tween_property(active_camera, "zoom", target_zoom_vec, duration)
