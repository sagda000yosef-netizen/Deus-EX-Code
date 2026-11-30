class_name BaseChallenge
extends Node2D

## الصنف الأساسي لجميع تحديات الغرف (Refactored Challenge Base Class).
## يبعث إشارة challenge_solved(room_id) عند اكتمال التحدي ليستمع لها RoomManager دون تعديل نواته.

signal challenge_solved(room_id: int)
signal progress_updated(room_id: int, status_text: String)

@export var room_id: int = 0
@export var challenge_title: String = "Tactical Objective"

var is_solved: bool = false


func _ready() -> void:
	add_to_group("challenges")


func complete_challenge() -> void:
	if is_solved:
		return
	is_solved = true
	_on_solved()
	progress_updated.emit(room_id, get_status_text())
	challenge_solved.emit(room_id)


func _on_solved() -> void:
	pass


func get_status_text() -> String:
	return "%s: %s" % [challenge_title, "DONE" if is_solved else "ACTIVE"]
