class_name EnergyDoor
extends StaticBody2D

## بوابة طاقة تكتيكية تفصل بين الغرف وتُفتح بتعطيل التصادم وتلاشي عقدة $Visual.

signal opened(door_id: int)

@export var door_id: int = 0
@export var fade_duration: float = 0.45

var is_open: bool = false

@onready var _collision: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
@onready var _visual: CanvasItem = get_node_or_null("Visual") as CanvasItem

var _fade_tween: Tween = null


func open() -> void:
	if is_open:
		return
	is_open = true

	if _collision != null:
		_collision.set_deferred("disabled", true)

	if _visual != null:
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		_fade_tween = create_tween()
		_fade_tween.set_trans(Tween.TRANS_QUAD)
		_fade_tween.set_ease(Tween.EASE_OUT)
		_fade_tween.tween_property(_visual, "modulate:a", 0.0, fade_duration)
		_fade_tween.finished.connect(_on_fade_finished)

	opened.emit(door_id)


func close() -> void:
	is_open = false
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _collision != null:
		_collision.set_deferred("disabled", false)
	if _visual != null:
		_visual.visible = true
		_visual.modulate.a = 1.0


func _on_fade_finished() -> void:
	if is_open and _visual != null and is_instance_valid(_visual):
		_visual.visible = false
