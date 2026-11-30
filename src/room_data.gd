class_name RoomData
extends Resource

## بيانات غرفة واحدة ضمن نظام التقدّم المقفل بالغرف (Data-Driven Room Configuration).

@export var room_id: int = 0
@export var room_name: String = "Sector 01"
@export var bounds: Rect2 = Rect2(0.0, 0.0, 1024.0, 768.0)
@export var required_challenges: int = 1
@export var accent_color: Color = Color("#00F0FF")
@export var background_path: String = "res://assets/cyberforge/concepts/concept-arena.jpg"
