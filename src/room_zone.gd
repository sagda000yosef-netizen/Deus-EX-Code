class_name RoomZone
extends Area2D

## منطقة استشعار دخول الغرفة: تُخطر مجموعة "room_manager" برقم الغرفة عند دخول اللاعب.

@export var room_id: int = 0


func _ready() -> void:
	collision_mask |= 0x0FF0
	monitoring = true
	monitorable = false
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body == null or not body.is_in_group("player"):
		return
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.call_group("room_manager", "enter_room", room_id)
