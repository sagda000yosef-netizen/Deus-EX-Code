class_name DepthDirectionalSprite
extends AnimatedSprite2D

## مكون رسوميات اتجاهي 2.5D يربط AnimatedSprite2D مع DepthScaler.
## يبدّل تلقائياً بين: front (اقتراب)، back (ابتعاد)، side (حركة جانبية مع flip_h).

@export var scaler: DepthScaler

var _depth_dir: int = 0   # 0 = واقف في مكانه


func _ready() -> void:
	if scaler != null:
		bind_scaler(scaler)
	if sprite_frames != null and sprite_frames.has_animation(&"side"):
		play(&"side")


func bind_scaler(depth_scaler: DepthScaler) -> void:
	if scaler != null and is_instance_valid(scaler):
		if scaler.depth_move_started.is_connected(_on_start):
			scaler.depth_move_started.disconnect(_on_start)
		if scaler.depth_move_finished.is_connected(_on_finish):
			scaler.depth_move_finished.disconnect(_on_finish)
	scaler = depth_scaler
	if scaler == null:
		return
	if not scaler.depth_move_started.is_connected(_on_start):
		scaler.depth_move_started.connect(_on_start)
	if not scaler.depth_move_finished.is_connected(_on_finish):
		scaler.depth_move_finished.connect(_on_finish)


func _on_start(dir: int) -> void:
	_depth_dir = dir
	flip_h = false
	# الاقتراب = الوش ، الابتعاد = الضهر
	var target_anim: StringName = &"front" if dir > 0 else &"back"
	if sprite_frames != null and sprite_frames.has_animation(target_anim):
		play(target_anim)


func _on_finish() -> void:
	_depth_dir = 0
	if sprite_frames != null and sprite_frames.has_animation(&"side"):
		play(&"side")


## نادي الدالة دي من كود الحركة الأفقية
func face(x_dir: float) -> void:
	if _depth_dir == 0 and x_dir != 0.0:
		flip_h = x_dir < 0.0


func is_moving_in_depth() -> bool:
	return _depth_dir != 0
