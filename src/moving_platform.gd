class_name MovingPlatform
extends AnimatableBody2D

@export var travel_axis: Vector2 = Vector2.RIGHT
@export var travel_distance: float = 120.0
@export var cycle_duration: float = 2.4
@export var platform_size: Vector2 = Vector2(220.0, 20.0)
@export var platform_color: Color = Color("#1E3A5F")
@export var rim_color: Color = Color("#38BDF8")

var _base_position: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0


func _ready() -> void:
	_base_position = global_position
	_build_visuals()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	var phase: float = (_elapsed / maxf(cycle_duration, 0.1)) * TAU
	var offset: Vector2 = travel_axis.normalized() * sin(phase) * travel_distance
	global_position = _base_position + offset


func _build_visuals() -> void:
	collision_layer = 1
	collision_mask = 0

	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = platform_size
	collision.shape = shape
	add_child(collision)

	var body_visual := ColorRect.new()
	body_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_visual.position = -platform_size * 0.5
	body_visual.size = platform_size
	body_visual.color = platform_color
	add_child(body_visual)

	var rim := ColorRect.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.position = Vector2(-platform_size.x * 0.5, -platform_size.y * 0.5)
	rim.size = Vector2(platform_size.x, 3.0)
	rim.color = rim_color
	add_child(rim)
