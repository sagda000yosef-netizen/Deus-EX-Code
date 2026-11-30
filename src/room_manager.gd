class_name RoomManager
extends Node

## مدير الغرف المقفل (Room-Gated Progression Manager).
## يقرأ البيانات من LevelData (.tres) أو من مصفوفات @export مباشرة للحفاظ على التوافق الكامل.

signal room_entered(room_id: int, room_rect: Rect2, room_name: String)
signal room_progress_changed(room_id: int, solved: int, required: int)
signal door_opened(room_id: int)
signal stage_completed(level_title: String, next_scene_path: String)

const DEFAULT_ROOMS: Array[Rect2] = [
	Rect2(0.0, 0.0, 1024.0, 768.0),
	Rect2(1024.0, 0.0, 1024.0, 768.0),
	Rect2(2048.0, 0.0, 1024.0, 768.0),
	Rect2(3072.0, 0.0, 1024.0, 768.0),
]

@export var level_data: LevelData
@export var ROOMS: Array[Rect2] = [
	Rect2(0.0, 0.0, 1024.0, 768.0),
	Rect2(1024.0, 0.0, 1024.0, 768.0),
	Rect2(2048.0, 0.0, 1024.0, 768.0),
	Rect2(3072.0, 0.0, 1024.0, 768.0),
]
@export var CHALLENGES_PER_ROOM: Array[int] = [1, 1, 1, 1]
@export var doors: Array[NodePath] = []
@export var camera_path: NodePath
@export var stage_complete_panel_path: NodePath
@export var stage_title: String = "Stage 01 — Calibration Corridor"
@export var next_scene_path: String = "res://scenes/level_02.tscn"

var current_room: int = -1
var _room_names: Array[String] = []
var _solved_per_room: Array[int] = []
var _room_cleared: Array[bool] = []
var _camera_node: Node = null
var _stage_finished: bool = false
var _initialized: bool = false


func _ready() -> void:
	add_to_group("room_manager")
	_apply_level_data_if_present()
	_ensure_room_arrays()
	_resolve_camera()
	call_deferred("_initialize_progression")


func _apply_level_data_if_present() -> void:
	_room_names.clear()
	if level_data != null and not level_data.rooms.is_empty():
		var loaded_rooms: Array[Rect2] = []
		var loaded_counts: Array[int] = []
		for r_data: RoomData in level_data.rooms:
			if r_data == null:
				continue
			loaded_rooms.append(r_data.bounds)
			loaded_counts.append(maxi(r_data.required_challenges, 1))
			_room_names.append(r_data.room_name)
		if not loaded_rooms.is_empty():
			ROOMS = loaded_rooms
			CHALLENGES_PER_ROOM = loaded_counts
		if not level_data.level_title.is_empty():
			stage_title = level_data.level_title
		if not level_data.next_scene_path.is_empty():
			next_scene_path = level_data.next_scene_path
	else:
		if ROOMS.is_empty():
			ROOMS = DEFAULT_ROOMS.duplicate()
		for i: int in range(ROOMS.size()):
			_room_names.append("Sector %02d" % (i + 1))


func _ensure_room_arrays() -> void:
	var count: int = ROOMS.size()
	while CHALLENGES_PER_ROOM.size() < count:
		CHALLENGES_PER_ROOM.append(1)
	_solved_per_room.clear()
	_room_cleared.clear()
	for i: int in range(count):
		_solved_per_room.append(0)
		_room_cleared.append(false)


func _resolve_camera() -> void:
	if not camera_path.is_empty():
		_camera_node = get_node_or_null(camera_path)
	if _camera_node == null:
		var tree: SceneTree = get_tree()
		if tree != null:
			_camera_node = tree.get_first_node_in_group("game_camera")


func _initialize_progression() -> void:
	_connect_challenges()
	if not _initialized and not ROOMS.is_empty():
		_initialized = true
		enter_room(0)


func _connect_challenges() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for ch: Node in tree.get_nodes_in_group("challenges"):
		if ch != null and ch.has_signal("challenge_solved"):
			if not ch.is_connected("challenge_solved", _on_challenge_solved):
				ch.connect("challenge_solved", _on_challenge_solved)


func enter_room(room_id: int) -> void:
	if room_id < 0 or room_id >= ROOMS.size():
		return
	if current_room == room_id:
		return

	var is_first_entry: bool = current_room == -1
	current_room = room_id

	if _camera_node == null or not is_instance_valid(_camera_node):
		_resolve_camera()
	if _camera_node != null and _camera_node.has_method("set_room_bounds"):
		_camera_node.call("set_room_bounds", ROOMS[room_id], is_first_entry)

	room_entered.emit(room_id, ROOMS[room_id], get_room_name(room_id))
	var req: int = CHALLENGES_PER_ROOM[room_id] if room_id < CHALLENGES_PER_ROOM.size() else 1
	var solved: int = _solved_per_room[room_id] if room_id < _solved_per_room.size() else 0
	room_progress_changed.emit(room_id, solved, req)


func complete_challenge(room_id: int) -> void:
	_on_challenge_solved(room_id)


func _on_challenge_solved(room_id: int) -> void:
	if room_id < 0 or room_id >= ROOMS.size():
		return
	if _room_cleared[room_id]:
		return

	_solved_per_room[room_id] += 1
	var required: int = maxi(CHALLENGES_PER_ROOM[room_id], 1)
	room_progress_changed.emit(room_id, _solved_per_room[room_id], required)

	if _solved_per_room[room_id] >= required:
		_room_cleared[room_id] = true
		_open_door(room_id)
		if room_id == ROOMS.size() - 1 and not _stage_finished:
			_trigger_stage_complete()


func _open_door(room_id: int) -> void:
	if room_id >= 0 and room_id < doors.size():
		var door_path: NodePath = doors[room_id]
		if not door_path.is_empty():
			var door_node: Node = get_node_or_null(door_path)
			if door_node != null and door_node.has_method("open"):
				door_node.call("open")
	door_opened.emit(room_id)


func _trigger_stage_complete() -> void:
	_stage_finished = true

	var tree: SceneTree = get_tree()
	var stage_id: String = ""
	if tree != null and tree.current_scene != null and not tree.current_scene.scene_file_path.is_empty():
		var matched: Dictionary = RTSCampaignFlow.get_stage_by_scene(tree.current_scene.scene_file_path)
		stage_id = str(matched.get("id", ""))
	if stage_id.is_empty() and level_data != null:
		if level_data.level_id == "level_01":
			stage_id = "level_01_calibration"
		elif level_data.level_id == "level_02":
			stage_id = "level_02_neural_grid"

	if not stage_id.is_empty():
		var cs: Node = tree.root.get_node_or_null("CampaignState") if tree != null else null
		if cs != null and cs.has_method("complete_stage"):
			cs.call("complete_stage", stage_id)

	var resolved_next: String = next_scene_path
	if not stage_id.is_empty():
		var next_stage: Dictionary = RTSCampaignFlow.get_next_stage(stage_id)
		var next_from_flow: String = str(next_stage.get("scene_path", ""))
		if not next_from_flow.is_empty():
			resolved_next = next_from_flow

	stage_completed.emit(stage_title, resolved_next)

	var panel: Node = null
	if not stage_complete_panel_path.is_empty():
		panel = get_node_or_null(stage_complete_panel_path)
	if panel == null and tree != null:
		panel = tree.get_first_node_in_group("stage_complete_panel")

	if panel != null and panel.has_method("show_stage_complete"):
		panel.call("show_stage_complete", stage_title, resolved_next)


func get_room_name(room_id: int) -> String:
	if room_id >= 0 and room_id < _room_names.size():
		return _room_names[room_id]
	return "Sector %02d" % (room_id + 1)


func get_room_count() -> int:
	return ROOMS.size()


func get_room_progress(room_id: int) -> Vector2i:
	if room_id < 0 or room_id >= ROOMS.size():
		return Vector2i.ZERO
	return Vector2i(_solved_per_room[room_id], CHALLENGES_PER_ROOM[room_id])
