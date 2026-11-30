class_name DepthBackground
extends Node2D

## طبقة خلفية 2.5D تتجاوب مع عمق الشخصية عبر DepthScaler.
## عندما تبتعد الشخصية (t -> 0)، تتقارب الطبقات بتكبير تدريجي يتناسب مع zoom_strength.

@export var scaler: DepthScaler
@export var zoom_strength: float = 0.7   # القيمة الافتراضية للتكبير (الخلفية الرئيسية 0.7)
@export var tween_time: float = 0.35
@export var camera: Camera2D
@export_range(0.0, 1.0, 0.01) var parallax_follow: float = 0.0

var _tween: Tween
var _base_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	_base_position = position
	if scaler != null:
		bind_scaler(scaler)


func bind_camera(cam: Camera2D, follow_amount: float = 0.0) -> void:
	camera = cam
	parallax_follow = clampf(follow_amount, 0.0, 1.0)
	_base_position = position


func _process(_delta: float) -> void:
	if camera != null and is_instance_valid(camera) and parallax_follow > 0.0:
		var cam_center: Vector2 = camera.get_screen_center_position()
		position.x = _base_position.x + (cam_center.x - _base_position.x) * parallax_follow


func bind_scaler(depth_scaler: DepthScaler) -> void:
	if scaler != null and is_instance_valid(scaler):
		if scaler.stage_changed.is_connected(_on_stage_changed):
			scaler.stage_changed.disconnect(_on_stage_changed)
	scaler = depth_scaler
	if scaler == null:
		return
	if not scaler.stage_changed.is_connected(_on_stage_changed):
		scaler.stage_changed.connect(_on_stage_changed)
	_set_zoom(scaler.stage, false)


func _on_stage_changed(s: int) -> void:
	_set_zoom(s, true)


func _set_zoom(s: int, animate: bool) -> void:
	if scaler == null:
		return
	var denom: float = float(maxi(scaler.stages - 1, 1))
	# t = 0 للأبعد ، 1 للأقرب
	var t: float = clampf(float(s) / denom, 0.0, 1.0)
	# الشخصية بتبعد = الخلفية تكبر
	var sc: float = 1.0 + zoom_strength * (1.0 - t)
	var v: Vector2 = Vector2(sc, sc)
	if _tween != null and _tween.is_running():
		_tween.kill()
	if animate:
		_tween = create_tween()
		_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tween.tween_property(self, "scale", v, tween_time)
	else:
		scale = v
