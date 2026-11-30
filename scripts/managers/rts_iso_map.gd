class_name RTSIsoMap
extends Node2D

## خريطة إيزومترية 2D مبنية على TileMapLayer (Godot 4.7.2) مع تضاريس خيال علمي،
## قاعدة DEUS، عقد الموارد، وعوائق فيزيائية للوحدات.

const ISO_GRID := preload("res://scripts/core/iso_grid.gd")
const NAV_GRID := preload("res://scripts/core/rts_navigation_grid.gd")

enum TerrainType {
	FLOOR = 0,
	CONDUIT = 1,
	DEUS_PAD = 2,
	ALLOY_NODE = 3,
	BLOCKED_PILLAR = 4,
	OUTER_FLOOR = 5,
}

@export var map_size: Vector2i = Vector2i(48, 48)
@export var skirt_margin: int = 42

var tile_layer: TileMapLayer = null
var nav_grid: RTSNavigationGrid = null
var _terrain_grid: Dictionary = {}
var _obstacles_root: Node2D = null
var _world_bounds: Rect2 = Rect2()


func _ready() -> void:
	z_index = -10
	add_to_group("rts_nav_map")
	_build_map()


func _build_map() -> void:
	if tile_layer != null:
		tile_layer.queue_free()
	if _obstacles_root != null:
		_obstacles_root.queue_free()

	_terrain_grid.clear()

	tile_layer = TileMapLayer.new()
	tile_layer.name = "IsoTileMapLayer"
	tile_layer.tile_set = _create_isometric_tileset()
	add_child(tile_layer)

	_obstacles_root = Node2D.new()
	_obstacles_root.name = "BlockedObstacles"
	add_child(_obstacles_root)

	for y: int in range(-skirt_margin, map_size.y + skirt_margin):
		for x: int in range(-skirt_margin, map_size.x + skirt_margin):
			var cell := Vector2i(x, y)
			if x < 0 or x >= map_size.x or y < 0 or y >= map_size.y:
				tile_layer.set_cell(cell, 0, Vector2i(TerrainType.OUTER_FLOOR, 0))
				continue
			var t_type: int = _determine_terrain(cell)
			_terrain_grid[cell] = t_type
			tile_layer.set_cell(cell, 0, Vector2i(t_type, 0))
			if t_type == TerrainType.BLOCKED_PILLAR:
				_spawn_pillar_collider(cell)

	_compute_world_bounds()
	_rebuild_navigation()
	queue_redraw()


func _determine_terrain(cell: Vector2i) -> int:
	# قطاع قاعدة DEUS الموسّع (يتسع لمركز القيادة والمحطات والمصانع والبنك والأبحاث والسوق وبرج الخارجية)
	if cell.x >= 2 and cell.x <= 11 and cell.y >= 2 and cell.y <= 11:
		return TerrainType.DEUS_PAD

	# شبكة طرق وممرات طاقة استراتيجية تربط قطاعات الخريطة الأربعة
	if cell.x == 14 or cell.x == 32 or cell.y == 14 or cell.y == 32:
		return TerrainType.CONDUIT

	# حقول موارد ALLOYS وتعدين استراتيجية موزعة على أرجاء الخريطة
	var alloy_cells: Array[Vector2i] = [
		Vector2i(4, 17), Vector2i(5, 17), Vector2i(4, 18), Vector2i(5, 18),
		Vector2i(18, 5), Vector2i(19, 5), Vector2i(18, 6), Vector2i(19, 6),
		Vector2i(23, 22), Vector2i(24, 22), Vector2i(23, 23), Vector2i(24, 23),
		Vector2i(36, 8), Vector2i(37, 8), Vector2i(36, 9), Vector2i(37, 9),
		Vector2i(9, 36), Vector2i(10, 36), Vector2i(9, 37), Vector2i(10, 37),
		Vector2i(38, 38), Vector2i(39, 38), Vector2i(38, 39), Vector2i(39, 39),
	]
	if cell in alloy_cells:
		return TerrainType.ALLOY_NODE

	# عوائق تكتيكية متباعدة لا تعيق التمدد ولا تتداخل مع مواقع البناء أو المهام
	var pillars: Array[Vector2i] = [
		Vector2i(20, 12), Vector2i(21, 12),
		Vector2i(12, 24), Vector2i(12, 25),
		Vector2i(26, 18), Vector2i(27, 18),
		Vector2i(28, 28), Vector2i(29, 28),
		Vector2i(35, 22), Vector2i(35, 23),
		Vector2i(22, 36), Vector2i(23, 36),
	]
	if cell in pillars:
		return TerrainType.BLOCKED_PILLAR

	return TerrainType.FLOOR


func _create_isometric_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = Vector2i(int(ISO_GRID.TILE_WIDTH), int(ISO_GRID.TILE_HEIGHT))

	var tile_w: int = int(ISO_GRID.TILE_WIDTH)
	var tile_h: int = int(ISO_GRID.TILE_HEIGHT)
	var count: int = 6
	var img := Image.create(tile_w * count, tile_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var fills: Array[Color] = [
		Color("#111B2E"), # FLOOR
		Color("#1A2942"), # CONDUIT
		Color("#103252"), # DEUS_PAD
		Color("#2A2418"), # ALLOY_NODE
		Color("#26334D"), # BLOCKED_PILLAR
		Color("#0A1120"), # OUTER_FLOOR
	]
	var borders: Array[Color] = [
		Color("#1E3A5F"),
		Color("#38BDF8"),
		Color("#00D4FF"),
		Color("#F59E0B"),
		Color("#64748B"),
		Color("#142540"),
	]

	for idx: int in range(count):
		_paint_iso_diamond(img, idx * tile_w, tile_w, tile_h, fills[idx], borders[idx], idx)

	var tex := ImageTexture.create_from_image(img)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = tex
	atlas.texture_region_size = Vector2i(tile_w, tile_h)
	for idx: int in range(count):
		atlas.create_tile(Vector2i(idx, 0))

	ts.add_source(atlas, 0)
	return ts


func _paint_iso_diamond(img: Image, x_offset: int, w: int, h: int, fill_c: Color, border_c: Color, t_idx: int) -> void:
	var hw: float = float(w) * 0.5
	var hh: float = float(h) * 0.5
	for py: int in range(h):
		for px: int in range(w):
			var dx: float = absf(float(px) + 0.5 - hw) / hw
			var dy: float = absf(float(py) + 0.5 - hh) / hh
			var dist: float = dx + dy
			if dist <= 1.0:
				var col: Color = fill_c
				if dist >= 0.90:
					col = border_c
				elif t_idx == TerrainType.CONDUIT and absf(dx - dy) < 0.08:
					col = Color("#00D4FF").lerp(fill_c, 0.55)
				elif t_idx == TerrainType.DEUS_PAD and dist < 0.35:
					col = Color("#00D4FF").lerp(fill_c, 0.65)
				elif t_idx == TerrainType.ALLOY_NODE and dist < 0.42:
					col = Color("#F59E0B") if dist < 0.20 else Color("#B45309")
				elif t_idx == TerrainType.BLOCKED_PILLAR:
					col = fill_c.lightened(0.22) if py < int(hh) else fill_c.darkened(0.25)
				img.set_pixel(x_offset + px, py, col)


func _spawn_pillar_collider(cell: Vector2i) -> void:
	var body := StaticBody2D.new()
	body.name = "Pillar_%d_%d" % [cell.x, cell.y]
	body.position = cell_to_world(cell)
	body.collision_layer = 1
	body.collision_mask = 0

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 15.0
	shape.shape = circle
	body.add_child(shape)
	_obstacles_root.add_child(body)


func _compute_world_bounds() -> void:
	var top: Vector2 = cell_to_world(Vector2i(0, 0))
	var right: Vector2 = cell_to_world(Vector2i(map_size.x - 1, 0))
	var left: Vector2 = cell_to_world(Vector2i(0, map_size.y - 1))
	var bottom: Vector2 = cell_to_world(Vector2i(map_size.x - 1, map_size.y - 1))
	var min_x: float = left.x - ISO_GRID.TILE_WIDTH
	var max_x: float = right.x + ISO_GRID.TILE_WIDTH
	var min_y: float = top.y - ISO_GRID.TILE_HEIGHT
	var max_y: float = bottom.y + ISO_GRID.TILE_HEIGHT
	_world_bounds = Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))


func cell_to_world(cell: Vector2i) -> Vector2:
	if tile_layer != null:
		return tile_layer.map_to_local(cell)
	return ISO_GRID.grid_to_world(cell)


func world_to_cell(world_pos: Vector2) -> Vector2i:
	if tile_layer != null:
		return tile_layer.local_to_map(tile_layer.to_local(world_pos))
	return ISO_GRID.world_to_grid(world_pos)


func is_cell_walkable(cell: Vector2i) -> bool:
	return _is_cell_walkable_terrain(cell) and not _is_cell_blocked_by_nav(cell)


## المشي حسب التضاريس فقط (بدون عوائق المباني) — تُستعمل عند بناء الملاحة.
func _is_cell_walkable_terrain(cell: Vector2i) -> bool:
	if not ISO_GRID.is_in_bounds(cell, map_size):
		return false
	return int(_terrain_grid.get(cell, TerrainType.FLOOR)) != TerrainType.BLOCKED_PILLAR


func _is_cell_blocked_by_nav(cell: Vector2i) -> bool:
	if nav_grid == null:
		return false
	return nav_grid.is_cell_solid(cell)


## === الملاحة (A*) ===

## يُعيد بناء شبكة الملاحة من التضاريس الحالية ويُبقي عوائق المباني المسجلة.
func _rebuild_navigation() -> void:
	if nav_grid == null:
		nav_grid = NAV_GRID.new(map_size)
	else:
		nav_grid.set_map_size(map_size)
	nav_grid.bake_from_map(self)


## طلب مسار بنقاط عالمية. يُعيد مصفوفة فارغة إن لم يوجد مسار —
## ويُعيد مسارًا إلى أقرب خلية سالكة إن كان الهدف محظورًا.
func find_path_world(from_world: Vector2, to_world: Vector2) -> Array[Vector2]:
	if nav_grid == null:
		return []
	return nav_grid.find_path_world(self, from_world, to_world)


func find_path_cells(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	if nav_grid == null:
		return []
	return nav_grid.find_path_cells(from_cell, to_cell)


## حجز خلايا منشأة (عائق ديناميكي) — تُستدعى عند البناء.
func set_cells_blocked(cells: Array[Vector2i], blocked: bool) -> void:
	if nav_grid == null:
		return
	for c: Vector2i in cells:
		if blocked:
			nav_grid.add_dynamic_block(c)
		else:
			nav_grid.remove_dynamic_block(c)


func clamp_world_position(world_pos: Vector2) -> Vector2:
	var cell: Vector2i = ISO_GRID.clamp_cell(world_to_cell(world_pos), map_size)
	if not is_cell_walkable(cell):
		# ابحث عن أقرب خلية قابلة للمشي حول العائق
		var dirs: Array[Vector2i] = [
			Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)
		]
		for d: Vector2i in dirs:
			var alt: Vector2i = cell + d
			if is_cell_walkable(alt):
				return cell_to_world(alt)
	return Vector2(
		clampf(world_pos.x, _world_bounds.position.x + 48.0, _world_bounds.end.x - 48.0),
		clampf(world_pos.y, _world_bounds.position.y + 48.0, _world_bounds.end.y - 48.0)
	)


func get_map_world_bounds() -> Rect2:
	return _world_bounds


func get_deus_hq_world_pos() -> Vector2:
	return cell_to_world(Vector2i(4, 4))


func _draw() -> void:
	# حدود القطاع القابل للعب (معين مضيء يوضح حافة ساحة العمليات دون قطع بصري للبلاطات)
	var c0: Vector2 = cell_to_world(Vector2i(0, 0)) + Vector2(0.0, -ISO_GRID.TILE_HEIGHT * 0.5)
	var c1: Vector2 = cell_to_world(Vector2i(map_size.x - 1, 0)) + Vector2(ISO_GRID.TILE_WIDTH * 0.5, 0.0)
	var c2: Vector2 = cell_to_world(Vector2i(map_size.x - 1, map_size.y - 1)) + Vector2(0.0, ISO_GRID.TILE_HEIGHT * 0.5)
	var c3: Vector2 = cell_to_world(Vector2i(0, map_size.y - 1)) + Vector2(-ISO_GRID.TILE_WIDTH * 0.5, 0.0)
	draw_polyline(PackedVector2Array([c0, c1, c2, c3, c0]), Color(0.0, 0.83, 1.0, 0.42), 2.5, true)

	# رسم معلم بصري لقطاع قيادة DEUS
	var hq_pos: Vector2 = get_deus_hq_world_pos()
	draw_arc(hq_pos, 42.0, 0.0, TAU, 36, Color(0.0, 0.83, 1.0, 0.55), 2.5)
	draw_circle(hq_pos, 8.0, Color("#00D4FF"))
