class_name RTSNavigationGrid
extends RefCounted

## شبكة ملاحة (A*) للخريطة الإيزومترية.
##
## - تُبنى فوق نفس إحداثيات `IsoGrid`/`RTSIsoMap` (خلايا Vector2i).
## - الخلايا المحظورة = أعمدة التضاريس + أي خلية تُسجّلها المباني.
## - تُعيد مسارًا بنقاط عالمية `Array[Vector2]` جاهزة للتتبع.
## - إن كان الهدف محظورًا تُعيد مسارًا إلى أقرب خلية قابلة للمشي حوله.
##
## الأداء: تُبنى الشبكة مرة واحدة ثم يتم "خبز" (bake) الأوزان فقط عند تغيير
## العوائق — لا إعادة إنشاء في كل طلب مسار.

const ISO_GRID := preload("res://scripts/core/iso_grid.gd")

## تكلفة الخطوة القطرية (≈ √2) — تُستخدم لجعل الحركة القطرية طبيعية.
const DIAGONAL_COST: float = 1.41421356

## حد أقصى لعدد النقاط في المسار (حماية من مسارات طويلة بشكل غير متوقع).
const MAX_WAYPOINTS: int = 96

var _astar: AStarGrid2D = null
var _map_size: Vector2i = Vector2i(0, 0)
var _is_baked: bool = false

## خلايا محظورة إضافية من المباني (Vector2i -> عدد المباني التي تحتلها)
var _dynamic_blocks: Dictionary = {}


func _init(size: Vector2i = Vector2i(48, 48)) -> void:
	_map_size = Vector2i(maxi(size.x, 1), maxi(size.y, 1))
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(Vector2i.ZERO, _map_size)
	# cell_size = (1,1) يضمن أن get_point_path تُعيد إحداثيات خلايا (وليس بكسلات).
	# عرض/ارتفاع البلاطة يُعالَج في RTSIsoMap.cell_to_world وليس هنا.
	_astar.cell_size = Vector2(1.0, 1.0)
	_astar.offset = Vector2.ZERO
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.update()


func get_map_size() -> Vector2i:
	return _map_size


## يخبز الحالة الثابتة من الخريطة (كل خلية غير قابلة للمشي = محظورة).
## استدعِها بعد بناء الـ TileMap.
func bake_from_map(iso_map: Node) -> void:
	if _astar == null or iso_map == null:
		return
	# مزامنة الحجم لو تغيّر
	var m_size: Variant = iso_map.get("map_size")
	if m_size is Vector2i and m_size != _map_size:
		set_map_size(m_size)
	for y: int in range(_map_size.y):
		for x: int in range(_map_size.x):
			var c := Vector2i(x, y)
			var walkable: bool = bool(iso_map.call("is_cell_walkable", c))
			_astar.set_point_solid(c, not walkable)
	# إعادة تطبيق عوائق المباني الحالية بعد الـ rebake
	for cell_key: Variant in _dynamic_blocks.keys():
		var sc: Vector2i = cell_key as Vector2i
		if _astar.is_in_boundsv(sc):
			_astar.set_point_solid(sc, true)
	_is_baked = true


func set_map_size(new_size: Vector2i) -> void:
	_map_size = Vector2i(maxi(new_size.x, 1), maxi(new_size.y, 1))
	if _astar == null:
		return
	_astar.region = Rect2i(Vector2i.ZERO, _map_size)
	_astar.update()
	_is_baked = false


## تسجيل عائق ديناميكي (مبنى). مرجع إحصائي: عدة مباني قد تتقارض بلا ضرر.
func add_dynamic_block(cell: Vector2i) -> void:
	var count: int = int(_dynamic_blocks.get(cell, 0)) + 1
	_dynamic_blocks[cell] = count
	if _astar != null and _astar.is_in_boundsv(cell):
		_astar.set_point_solid(cell, true)


func remove_dynamic_block(cell: Vector2i) -> void:
	if not _dynamic_blocks.has(cell):
		return
	var count: int = int(_dynamic_blocks[cell]) - 1
	if count <= 0:
		_dynamic_blocks.erase(cell)
		# لا نُعيدها "سالكة" إلا إذا كانت سالكة في الخريطة الثابتة (الخريطة مسؤولة عنها)
		if _astar != null and _astar.is_in_boundsv(cell):
			_astar.set_point_solid(cell, false)
	else:
		_dynamic_blocks[cell] = count


func clear_dynamic_blocks() -> void:
	for cell_key: Variant in _dynamic_blocks.keys():
		var c: Vector2i = cell_key as Vector2i
		if _astar != null and _astar.is_in_boundsv(c):
			_astar.set_point_solid(c, false)
	_dynamic_blocks.clear()


func is_cell_solid(cell: Vector2i) -> bool:
	if _astar == null or not _astar.is_in_boundsv(cell):
		return true
	return _astar.is_point_solid(cell)


func is_baked() -> bool:
	return _is_baked


## يبحث عن أقرب خلية قابلة للمشي حول الخلية المطلوبة (شبكة 8 اتجاهات).
func find_nearest_walkable_cell(cell: Vector2i, max_radius: int = 4) -> Vector2i:
	if _astar == null:
		return cell
	if _astar.is_in_boundsv(cell) and not _astar.is_point_solid(cell):
		return cell
	for radius: int in range(1, max_radius + 1):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var alt := cell + Vector2i(dx, dy)
				if _astar.is_in_boundsv(alt) and not _astar.is_point_solid(alt):
					return alt
	return cell


## يحسب مسارًا بين خليتين، ويُعيد نقاطًا بالخلايا (يشمل نقطة البداية والنهاية).
func find_path_cells(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var empty: Array[Vector2i] = []
	if _astar == null:
		return empty
	var start: Vector2i = find_nearest_walkable_cell(from_cell)
	var goal: Vector2i = find_nearest_walkable_cell(to_cell)
	if not _astar.is_in_boundsv(start) or not _astar.is_in_boundsv(goal):
		return empty
	if start == goal:
		empty.append(start)
		return empty
	if _astar.is_point_solid(start) or _astar.is_point_solid(goal):
		return empty
	var raw: PackedVector2Array = _astar.get_point_path(start, goal)
	if raw.is_empty():
		return empty
	var out: Array[Vector2i] = []
	for p: Vector2 in raw:
		var cell := Vector2i(roundi(p.x), roundi(p.y))
		if out.is_empty() or out[out.size() - 1] != cell:
			out.append(cell)
		if out.size() >= MAX_WAYPOINTS:
			break
	return out


## مسار بنقاط عالمية جاهزة للتتبع (يستخدم `cell_to_world` من الخريطة إن توفّرت).
func find_path_world(iso_map: Node, from_world: Vector2, to_world: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if iso_map == null:
		return out
	var from_cell: Vector2i = iso_map.call("world_to_cell", from_world)
	var to_cell: Vector2i = iso_map.call("world_to_cell", to_world)
	var cells: Array[Vector2i] = find_path_cells(from_cell, to_cell)
	if cells.is_empty():
		return out
	for c: Vector2i in cells:
		out.append(iso_map.call("cell_to_world", c) as Vector2)
	# آخر نقطة: الموضع الهدف الفعلي إن كان سالكًا (أدق من مركز الخلية)
	if not is_cell_solid(to_cell):
		out[out.size() - 1] = to_world
	return out


## نسخة مبسّطة من المسار: تحذف النقاط الوسيطة التي تقع على نفس الخط المستقيم.
static func simplify_path(points: Array[Vector2], tolerance: float = 6.0) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Vector2 in points:
		if out.size() >= 2:
			var a: Vector2 = out[out.size() - 2]
			var b: Vector2 = out[out.size() - 1]
			var ab: Vector2 = b - a
			var bp: Vector2 = p - b
			if ab.length_squared() > 0.001:
				var cross: float = absf(ab.normalized().cross(bp.normalized()))
				if cross * bp.length() <= tolerance:
					out[out.size() - 1] = p
					continue
		out.append(p)
	return out
