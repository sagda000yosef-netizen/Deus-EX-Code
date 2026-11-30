extends Node2D
class_name DepthScaler

signal stage_changed(new_stage: int)
signal depth_move_started(dir: int)   # +1 اقتراب ، -1 ابتعاد
signal depth_move_finished

@export var target: Node2D
@export_range(0.1, 1.0, 0.01) var min_scale: float = 0.4
@export_range(0.1, 2.0, 0.01) var max_scale: float = 1.0
@export_range(2, 8, 1) var stages: int = 4
@export var tween_time: float = 0.35
@export var far_color: Color = Color(0.6, 0.65, 0.8)
@export var far_y_offset: float = -60.0
@export var collision_body: CollisionObject2D
@export var world_layer_mask: int = 1 # الطبقة 1 للأرضية والجدران (تعمل على كل الطبقات)
@export_range(1, 24, 1) var depth_layer_offset: int = 4 # طبقات العمق تبدأ من bit 4 (الطبقة 5)

var stage: int = 3
var _base_scale: Vector2 = Vector2.ONE
var _base_y: float = 0.0
var _base_z_index: int = 0
var _tween: Tween


func _ready() -> void:
	if target == null:
		push_error("DepthScaler requires a target Node2D.")
		return
	_base_scale = target.scale
	_base_y = target.position.y
	_base_z_index = target.z_index
	_apply(stage, false)


func scale_for_stage(stage_index: int) -> float:
	var last_stage: int = maxi(stages - 1, 1)
	var progress: float = float(clampi(stage_index, 0, last_stage)) / float(last_stage)
	var safe_min: float = maxf(min_scale, 0.01)
	var safe_max: float = maxf(max_scale, safe_min)
	return safe_min * pow(safe_max / safe_min, progress)


func color_for_stage(stage_index: int) -> Color:
	return far_color.lerp(Color.WHITE, _stage_progress(stage_index))


func y_for_stage(stage_index: int) -> float:
	return _base_y + far_y_offset * (1.0 - _stage_progress(stage_index))


func speed_factor() -> float:
	if target == null or not is_instance_valid(target):
		return 1.0
	return absf(target.scale.x) / maxf(absf(_base_scale.x), 0.01)


func go_nearer() -> void:
	set_stage(stage + 1)


func go_farther() -> void:
	set_stage(stage - 1)


func set_stage(new_stage: int) -> void:
	var clamped_stage: int = clampi(new_stage, 0, maxi(stages - 1, 1))
	if clamped_stage == stage:
		return
	var dir: int = signi(clamped_stage - stage)
	stage = clamped_stage
	_apply(stage, true)
	stage_changed.emit(stage)
	depth_move_started.emit(dir)


func _apply(stage_index: int, animate: bool) -> void:
	if target == null or not is_instance_valid(target):
		return
	if _tween != null and _tween.is_running():
		_tween.kill()

	var target_scale: Vector2 = _base_scale * scale_for_stage(stage_index)
	var target_color: Color = color_for_stage(stage_index)
	var target_y: float = y_for_stage(stage_index)
	target.z_index = _base_z_index + stage_index
	if collision_body != null and is_instance_valid(collision_body):
		var depth_bit: int = depth_layer_bit(stage_index)
		collision_body.collision_layer = depth_bit
		collision_body.collision_mask = world_layer_mask | depth_bit

	if animate:
		_tween = create_tween().set_parallel(true)
		_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tween.tween_property(target, "scale", target_scale, tween_time)
		_tween.tween_property(target, "self_modulate", target_color, tween_time)
		_tween.tween_property(target, "position:y", target_y, tween_time)
		_tween.finished.connect(func() -> void: depth_move_finished.emit())
	else:
		target.scale = target_scale
		target.self_modulate = target_color
		target.position.y = target_y


func depth_layer_bit(stage_index: int) -> int:
	var last_stage: int = maxi(stages - 1, 1)
	return 1 << (depth_layer_offset + clampi(stage_index, 0, last_stage))


func _stage_progress(stage_index: int) -> float:
	var last_stage: int = maxi(stages - 1, 1)
	return float(clampi(stage_index, 0, last_stage)) / float(last_stage)

