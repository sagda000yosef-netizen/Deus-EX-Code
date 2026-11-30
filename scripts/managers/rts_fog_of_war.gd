class_name RTSFogOfWar
extends Node2D

## نظام ضباب الحرب الإيزومتري (Fog of War) بثلاث حالات لكل خلية:
## UNEXPLORED (مخفية) | EXPLORED (مستكشفة مظللة) | VISIBLE (مرئية حاليًا).

const ISO_GRID := preload("res://scripts/core/iso_grid.gd")

enum VisState {
	UNEXPLORED = 0,
	EXPLORED = 1,
	VISIBLE = 2,
}

var iso_map: Node2D = null
var map_size: Vector2i = Vector2i(22, 22)

var _states: Dictionary = {} # Vector2i -> int (VisState)
var _update_timer: float = 0.0
var _vision_sources: Array[Dictionary] = [] # {"cell": Vector2i, "radius": int}


func _ready() -> void:
	z_index = 18


func initialize(target_map: Node2D) -> void:
	iso_map = target_map
	if iso_map != null:
		map_size = iso_map.get("map_size")
	_states.clear()
	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			_states[Vector2i(x, y)] = VisState.UNEXPLORED
	queue_redraw()


func refresh_visibility(sources: Array[Dictionary]) -> void:
	_vision_sources = sources
	# خفض الخلايا المرئية سابقًا إلى مستكشفة
	for cell_key in _states.keys():
		if int(_states[cell_key]) == VisState.VISIBLE:
			_states[cell_key] = VisState.EXPLORED

	for src: Dictionary in sources:
		var center: Vector2i = src.get("cell", Vector2i.ZERO)
		var rad: int = int(src.get("radius", 4))
		var r2: int = rad * rad
		for dy: int in range(-rad, rad + 1):
			for dx: int in range(-rad, rad + 1):
				if dx * dx + dy * dy <= r2:
					var c := Vector2i(center.x + dx, center.y + dy)
					if ISO_GRID.is_in_bounds(c, map_size):
						_states[c] = VisState.VISIBLE

	queue_redraw()


func get_cell_state(cell: Vector2i) -> int:
	return int(_states.get(cell, VisState.UNEXPLORED))


func is_world_visible(world_pos: Vector2) -> bool:
	if iso_map == null:
		return true
	var c: Vector2i = iso_map.call("world_to_cell", world_pos)
	return get_cell_state(c) == VisState.VISIBLE


func is_world_explored(world_pos: Vector2) -> bool:
	if iso_map == null:
		return true
	var c: Vector2i = iso_map.call("world_to_cell", world_pos)
	return get_cell_state(c) >= VisState.EXPLORED


func get_explored_ratio() -> float:
	if _states.is_empty():
		return 0.0
	var count: int = 0
	for v in _states.values():
		if int(v) >= VisState.EXPLORED:
			count += 1
	return float(count) / float(_states.size())


func _draw() -> void:
	if iso_map == null:
		return
	var hw: float = ISO_GRID.HALF_W
	var hh: float = ISO_GRID.HALF_H
	var col_unexplored := Color(0.02, 0.04, 0.09, 0.86)
	var col_explored := Color(0.02, 0.05, 0.11, 0.42)

	for cell_key in _states.keys():
		var st: int = int(_states[cell_key])
		if st == VisState.VISIBLE:
			continue
		var c: Vector2i = cell_key as Vector2i
		var center: Vector2 = iso_map.call("cell_to_world", c)
		var poly := PackedVector2Array([
			center + Vector2(0.0, -hh),
			center + Vector2(hw, 0.0),
			center + Vector2(0.0, hh),
			center + Vector2(-hw, 0.0),
		])
		draw_colored_polygon(poly, col_unexplored if st == VisState.UNEXPLORED else col_explored)
