class_name RTSFogOfWar
extends Node2D

## نظام ضباب الحرب الإيزومتري (Fog of War) بثلاث حالات لكل خلية:
## UNEXPLORED (مخفية) | EXPLORED (مستكشفة مظللة) | VISIBLE (مرئية حاليًا).

const ISO_GRID := preload("res://scripts/core/iso_grid.gd")
const VFX := preload("res://scripts/managers/rts_visual_fx.gd")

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
var _fog_mesh: Polygon2D = null
var _fog_img: Image = null
var _fog_tex: ImageTexture = null
var _fog_mat: ShaderMaterial = null
var _texture_updates_count: int = 0


func _ready() -> void:
	z_index = 18


func initialize(target_map: Node2D) -> void:
	iso_map = target_map
	if iso_map != null:
		map_size = iso_map.get("map_size")
	_states.clear()
	_texture_updates_count = 0
	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			_states[Vector2i(x, y)] = VisState.UNEXPLORED
	_setup_fog_mesh()
	_sync_fog_texture()


func _setup_fog_mesh() -> void:
	if iso_map == null or map_size.x <= 0 or map_size.y <= 0:
		return
	_fog_img = Image.create(map_size.x, map_size.y, false, Image.FORMAT_RGBA8)
	_fog_tex = ImageTexture.create_from_image(_fog_img)
	_fog_mat = VFX.create_fog_material(map_size)

	var origin: Vector2 = iso_map.call("cell_to_world", Vector2i(0, 0))
	var step_x: Vector2 = (iso_map.call("cell_to_world", Vector2i(1, 0)) as Vector2) - origin
	var step_y: Vector2 = (iso_map.call("cell_to_world", Vector2i(0, 1)) as Vector2) - origin
	var p_tl: Vector2 = origin - step_x * 0.5 - step_y * 0.5
	var p_tr: Vector2 = p_tl + step_x * float(map_size.x)
	var p_br: Vector2 = p_tr + step_y * float(map_size.y)
	var p_bl: Vector2 = p_tl + step_y * float(map_size.y)

	if _fog_mesh == null:
		_fog_mesh = Polygon2D.new()
		_fog_mesh.name = "FogMesh"
		add_child(_fog_mesh)
	_fog_mesh.texture = _fog_tex
	_fog_mesh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fog_mesh.material = _fog_mat
	_fog_mesh.polygon = PackedVector2Array([p_tl, p_tr, p_br, p_bl])
	_fog_mesh.uv = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(float(map_size.x), 0.0),
		Vector2(float(map_size.x), float(map_size.y)),
		Vector2(0.0, float(map_size.y)),
	])


func _sync_fog_texture() -> void:
	if _fog_img == null or _fog_tex == null:
		return
	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			var st: int = int(_states.get(Vector2i(x, y), VisState.UNEXPLORED))
			var density: float = 0.86
			if st == VisState.VISIBLE:
				density = 0.0
			elif st == VisState.EXPLORED:
				density = 0.42
			_fog_img.set_pixel(x, y, Color(density, 0.0, 0.0, 1.0))
	_fog_tex.update(_fog_img)
	_texture_updates_count += 1


func get_texture_updates_count() -> int:
	return _texture_updates_count


func refresh_visibility(sources: Array[Dictionary]) -> void:
	_vision_sources = sources
	var new_visible: Dictionary = {}
	for src: Dictionary in sources:
		var center: Vector2i = src.get("cell", Vector2i.ZERO)
		var rad: int = int(src.get("radius", 4))
		var r2: int = rad * rad
		for dy: int in range(-rad, rad + 1):
			for dx: int in range(-rad, rad + 1):
				if dx * dx + dy * dy <= r2:
					var c := Vector2i(center.x + dx, center.y + dy)
					if ISO_GRID.is_in_bounds(c, map_size):
						new_visible[c] = true

	var dirty: bool = false
	for cell_key in _states.keys():
		if int(_states[cell_key]) == VisState.VISIBLE and not new_visible.has(cell_key):
			_states[cell_key] = VisState.EXPLORED
			dirty = true

	for c_key in new_visible.keys():
		if int(_states.get(c_key, VisState.UNEXPLORED)) != VisState.VISIBLE:
			_states[c_key] = VisState.VISIBLE
			dirty = true

	if dirty:
		_sync_fog_texture()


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
