class_name RTSScenarioIsoMap
extends RTSIsoMap

## خريطة إيزومترية متخصصة للسيناريوهات الثلاثة (6 ساحات معارك جديدة كليًا).
## ترث RTSIsoMap وتُضيف لوحات ألوان مخصصة وتضاريس مميزة لكل ساحة مع تحديث ديناميكي لـ A*.

@export var arena_id: String = "bio_dome_sanctuary"
@export var player_accent: Color = Color("#00FFA3")
@export var rival_accent: Color = Color("#38BDF8")

var _dynamic_colliders: Dictionary = {} # Vector2i -> StaticBody2D


func _ready() -> void:
	map_size = Vector2i(28, 28)
	skirt_margin = 16
	super._ready()


func _resolve_biome_id() -> String:
	if not biome_id.is_empty():
		return biome_id
	match arena_id:
		"bio_dome_sanctuary", "cyber_root_citadel":
			return "aoe_grassland"
		"maglev_sky_viaducts":
			return "dune_desert"
		"geothermal_rift_foundry":
			return "volcanic_wastes"
		"orbital_prism_observatory", "silent_vault_catacombs":
			return "tundra_highlands"
		_:
			return "aoe_grassland"


func configure_arena(new_arena_id: String, p_color: Color, r_color: Color) -> void:
	arena_id = new_arena_id
	player_accent = p_color
	rival_accent = r_color
	if is_inside_tree():
		_clear_dynamic_colliders()
		_build_map()


func _clear_dynamic_colliders() -> void:
	for cell_key: Variant in _dynamic_colliders.keys():
		var body: StaticBody2D = _dynamic_colliders[cell_key] as StaticBody2D
		if body != null and is_instance_valid(body):
			body.queue_free()
	_dynamic_colliders.clear()


func _get_palette() -> Dictionary:
	match arena_id:
		"bio_dome_sanctuary":
			return {
				"floor": Color("#0D2622"), "floor_b": Color("#144D41"),
				"conduit": Color("#124438"), "conduit_b": Color("#00FFA3"),
				"pad": Color("#173B30"), "pad_b": Color("#34D399"),
				"alloy": Color("#2E3119"), "alloy_b": Color("#FBBF24"),
				"pillar": Color("#0B3540"), "pillar_b": Color("#38BDF8"),
				"outer": Color("#061412"), "outer_b": Color("#0D2B24"),
				"line": Color("#00FFA3"),
			}
		"orbital_prism_observatory":
			return {
				"floor": Color("#11172E"), "floor_b": Color("#28396B"),
				"conduit": Color("#1D2A52"), "conduit_b": Color("#38BDF8"),
				"pad": Color("#1B2D4E"), "pad_b": Color("#818CF8"),
				"alloy": Color("#26223A"), "alloy_b": Color("#A78BFA"),
				"pillar": Color("#090D1C"), "pillar_b": Color("#475569"),
				"outer": Color("#050814"), "outer_b": Color("#141E38"),
				"line": Color("#38BDF8"),
			}
		"maglev_sky_viaducts":
			return {
				"floor": Color("#1E1B28"), "floor_b": Color("#3F3554"),
				"conduit": Color("#2A2318"), "conduit_b": Color("#F59E0B"),
				"pad": Color("#172C36"), "pad_b": Color("#00FFA3"),
				"alloy": Color("#332316"), "alloy_b": Color("#FB923C"),
				"pillar": Color("#0A0D18"), "pillar_b": Color("#64748B"),
				"outer": Color("#070912"), "outer_b": Color("#1A1828"),
				"line": Color("#F59E0B"),
			}
		"silent_vault_catacombs":
			return {
				"floor": Color("#121024"), "floor_b": Color("#2D2559"),
				"conduit": Color("#1E1A3D"), "conduit_b": Color("#B388FF"),
				"pad": Color("#152A38"), "pad_b": Color("#00D4FF"),
				"alloy": Color("#261C38"), "alloy_b": Color("#E879F9"),
				"pillar": Color("#242038"), "pillar_b": Color("#7C3AED"),
				"outer": Color("#070612"), "outer_b": Color("#16122B"),
				"line": Color("#B388FF"),
			}
		"geothermal_rift_foundry":
			return {
				"floor": Color("#221614"), "floor_b": Color("#4A2B22"),
				"conduit": Color("#361E16"), "conduit_b": Color("#FB923C"),
				"pad": Color("#28211A"), "pad_b": Color("#F59E0B"),
				"alloy": Color("#382312"), "alloy_b": Color("#FBBF24"),
				"pillar": Color("#3D1510"), "pillar_b": Color("#EF4444"),
				"outer": Color("#120A08"), "outer_b": Color("#261410"),
				"line": Color("#FB923C"),
			}
		_: # cyber_root_citadel
			return {
				"floor": Color("#181D16"), "floor_b": Color("#37442B"),
				"conduit": Color("#24301D"), "conduit_b": Color("#FBBF24"),
				"pad": Color("#1B3328"), "pad_b": Color("#4ADE80"),
				"alloy": Color("#302814"), "alloy_b": Color("#F59E0B"),
				"pillar": Color("#2A3022"), "pillar_b": Color("#A3E635"),
				"outer": Color("#0B0E0A"), "outer_b": Color("#1A2216"),
				"line": Color("#FBBF24"),
			}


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

	var pal: Dictionary = _get_palette()
	var fills: Array[Color] = [
		pal["floor"] as Color,
		pal["conduit"] as Color,
		pal["pad"] as Color,
		pal["alloy"] as Color,
		pal["pillar"] as Color,
		pal["outer"] as Color,
	]
	var borders: Array[Color] = [
		pal["floor_b"] as Color,
		pal["conduit_b"] as Color,
		pal["pad_b"] as Color,
		pal["alloy_b"] as Color,
		pal["pillar_b"] as Color,
		pal["outer_b"] as Color,
	]

	for idx: int in range(count):
		_paint_scenario_diamond(img, idx * tile_w, tile_w, tile_h, fills[idx], borders[idx], idx, pal["line"] as Color)

	var tex := ImageTexture.create_from_image(img)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = tex
	atlas.texture_region_size = Vector2i(tile_w, tile_h)
	for idx: int in range(count):
		atlas.create_tile(Vector2i(idx, 0))
	ts.add_source(atlas, 0)
	return ts


func _paint_scenario_diamond(img: Image, x_offset: int, w: int, h: int, fill_c: Color, border_c: Color, t_idx: int, line_c: Color) -> void:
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
				elif t_idx == TerrainType.CONDUIT and absf(dx - dy) < 0.09:
					col = line_c.lerp(fill_c, 0.45)
				elif t_idx == TerrainType.DEUS_PAD and dist < 0.38:
					col = line_c.lerp(fill_c, 0.58)
				elif t_idx == TerrainType.ALLOY_NODE and dist < 0.42:
					col = border_c if dist < 0.20 else border_c.darkened(0.32)
				elif t_idx == TerrainType.BLOCKED_PILLAR:
					col = fill_c.lightened(0.24) if py < int(hh) else fill_c.darkened(0.26)
				img.set_pixel(x_offset + px, py, col)


func _determine_terrain(cell: Vector2i) -> int:
	var anchors: Dictionary = get_arena_anchors()
	var p_hq: Vector2i = anchors["player_hq"] as Vector2i
	var r_hq: Vector2i = anchors["rival_hq"] as Vector2i
	if cell.distance_to(Vector2(p_hq)) <= 2.4 or cell.distance_to(Vector2(r_hq)) <= 2.4:
		return TerrainType.DEUS_PAD

	var objs: Array = anchors.get("objective_cells", []) as Array
	for oc: Variant in objs:
		if oc is Vector2i and cell == (oc as Vector2i):
			return TerrainType.ALLOY_NODE

	match arena_id:
		"bio_dome_sanctuary":
			if (cell.x == 13 or cell.x == 14):
				if cell.y >= 12 and cell.y <= 15:
					return TerrainType.CONDUIT
				if cell.y in [6, 7]:
					return TerrainType.CONDUIT
				return TerrainType.BLOCKED_PILLAR
			if cell.y == 13 or cell.y == 14:
				return TerrainType.CONDUIT
			if cell in [Vector2i(7, 8), Vector2i(7, 19), Vector2i(20, 8), Vector2i(20, 19)]:
				return TerrainType.BLOCKED_PILLAR

		"orbital_prism_observatory":
			var manhattan_edge: int = cell.x + cell.y
			if manhattan_edge < 6 or manhattan_edge > 48 or absi(cell.x - cell.y) > 20:
				return TerrainType.BLOCKED_PILLAR
			if cell.x == 13 or cell.y == 13 or cell.x == 14 or cell.y == 14:
				return TerrainType.CONDUIT
			if cell in [Vector2i(9, 11), Vector2i(9, 16), Vector2i(18, 11), Vector2i(18, 16)]:
				return TerrainType.BLOCKED_PILLAR

		"maglev_sky_viaducts":
			if cell.y in [8, 9, 18, 19]:
				if cell.x in [6, 7, 20, 21]:
					return TerrainType.CONDUIT
				return TerrainType.BLOCKED_PILLAR
			if cell.y == 13 or cell.y == 14:
				return TerrainType.CONDUIT
			if cell in [Vector2i(12, 5), Vector2i(15, 5), Vector2i(12, 22), Vector2i(15, 22)]:
				return TerrainType.BLOCKED_PILLAR

		"silent_vault_catacombs":
			if cell.x in [10, 17]:
				if cell.y in [4, 5, 22, 23]:
					return TerrainType.CONDUIT
				return TerrainType.BLOCKED_PILLAR
			if cell.y == 13 or cell.y == 14:
				return TerrainType.CONDUIT
			if cell in [Vector2i(6, 10), Vector2i(6, 17), Vector2i(21, 10), Vector2i(21, 17)]:
				return TerrainType.BLOCKED_PILLAR

		"geothermal_rift_foundry":
			if (cell.x == 11 and cell.y in [4, 5, 6, 7, 14, 15, 16]) or (cell.x == 16 and cell.y in [11, 12, 13, 20, 21, 22]):
				return TerrainType.BLOCKED_PILLAR
			if cell.x == cell.y or cell.x + cell.y == 27:
				return TerrainType.CONDUIT

		"cyber_root_citadel":
			var center := Vector2(16.0, 14.0)
			var d: float = Vector2(cell).distance_to(center)
			if d >= 5.2 and d <= 6.2:
				if not (cell.x == 16 or cell.y == 14):
					return TerrainType.BLOCKED_PILLAR
			elif d >= 9.0 and d <= 10.0:
				if not (cell.x == 16 or cell.y == 14):
					return TerrainType.BLOCKED_PILLAR
			if cell.x == 16 or cell.y == 14:
				return TerrainType.CONDUIT

	return TerrainType.FLOOR


func set_dynamic_cells_open(cells: Array[Vector2i], open: bool) -> void:
	set_cells_blocked(cells, not open)
	for cell: Vector2i in cells:
		if not ISO_GRID.is_in_bounds(cell, map_size):
			continue
		var new_type: int = TerrainType.CONDUIT if open else TerrainType.BLOCKED_PILLAR
		_terrain_grid[cell] = new_type
		if tile_layer != null:
			tile_layer.set_cell(cell, 0, Vector2i(new_type, 0))
		if open:
			remove_cell_prop(cell)
			if _dynamic_colliders.has(cell):
				var existing: StaticBody2D = _dynamic_colliders[cell] as StaticBody2D
				if existing != null and is_instance_valid(existing):
					existing.queue_free()
				_dynamic_colliders.erase(cell)
			# إزالة أي عمود ثابت سابق في _obstacles_root في نفس الخلية
			if _obstacles_root != null:
				var static_name: String = "Pillar_%d_%d" % [cell.x, cell.y]
				var old_static: Node = _obstacles_root.get_node_or_null(static_name)
				if old_static != null:
					old_static.queue_free()
		else:
			if not _dynamic_colliders.has(cell) and _obstacles_root != null:
				var body := StaticBody2D.new()
				body.name = "DynPillar_%d_%d" % [cell.x, cell.y]
				body.position = cell_to_world(cell)
				body.collision_layer = 1
				body.collision_mask = 0
				var shape := CollisionShape2D.new()
				var circle := CircleShape2D.new()
				circle.radius = 15.0
				shape.shape = circle
				body.add_child(shape)
				_obstacles_root.add_child(body)
				_dynamic_colliders[cell] = body


func get_arena_anchors() -> Dictionary:
	match arena_id:
		"bio_dome_sanctuary":
			return {
				"player_hq": Vector2i(4, 13),
				"rival_hq": Vector2i(23, 14),
				"hero_spawn": Vector2i(6, 13),
				"player_spawns": [Vector2i(5, 11), Vector2i(6, 14), Vector2i(5, 16)],
				"rival_spawns": [Vector2i(21, 12), Vector2i(21, 15), Vector2i(20, 14)],
				"objective_cells": [Vector2i(9, 7), Vector2i(14, 13), Vector2i(18, 20)],
				"mechanic_data": {
					"bridge_a": [Vector2i(13, 6), Vector2i(14, 6), Vector2i(13, 7), Vector2i(14, 7)],
					"bridge_b": [Vector2i(13, 20), Vector2i(14, 20), Vector2i(13, 21), Vector2i(14, 21)],
					"springs": [Vector2i(8, 14), Vector2i(19, 13)],
				},
			}
		"orbital_prism_observatory":
			return {
				"player_hq": Vector2i(5, 13),
				"rival_hq": Vector2i(22, 14),
				"hero_spawn": Vector2i(7, 13),
				"player_spawns": [Vector2i(6, 11), Vector2i(7, 15), Vector2i(8, 13)],
				"rival_spawns": [Vector2i(20, 12), Vector2i(20, 15), Vector2i(19, 14)],
				"objective_cells": [Vector2i(10, 9), Vector2i(14, 14), Vector2i(18, 19)],
				"mechanic_data": {
					"prisms": [Vector2i(10, 9), Vector2i(14, 14), Vector2i(18, 19)],
					"prediction_pool": [Vector2i(11, 13), Vector2i(15, 11), Vector2i(16, 16), Vector2i(13, 18), Vector2i(12, 10)],
				},
			}
		"maglev_sky_viaducts":
			return {
				"player_hq": Vector2i(4, 13),
				"rival_hq": Vector2i(23, 13),
				"hero_spawn": Vector2i(6, 12),
				"player_spawns": [Vector2i(5, 11), Vector2i(5, 15), Vector2i(7, 13)],
				"rival_spawns": [Vector2i(21, 12), Vector2i(21, 15), Vector2i(20, 13)],
				"objective_cells": [Vector2i(13, 5), Vector2i(14, 13), Vector2i(13, 22)],
				"mechanic_data": {
					"track_y_mid": [13, 14],
					"track_y_alt": [4, 5],
					"switch_cell": Vector2i(13, 6),
				},
			}
		"silent_vault_catacombs":
			return {
				"player_hq": Vector2i(4, 13),
				"rival_hq": Vector2i(23, 14),
				"hero_spawn": Vector2i(6, 13),
				"player_spawns": [Vector2i(5, 11), Vector2i(6, 15), Vector2i(7, 13)],
				"rival_spawns": [Vector2i(21, 12), Vector2i(21, 15), Vector2i(20, 14)],
				"objective_cells": [Vector2i(7, 6), Vector2i(14, 13), Vector2i(20, 21)],
				"mechanic_data": {
					"gate_a": [Vector2i(10, 13), Vector2i(10, 14)],
					"gate_b": [Vector2i(17, 13), Vector2i(17, 14)],
				},
			}
		"geothermal_rift_foundry":
			return {
				"player_hq": Vector2i(4, 21),
				"rival_hq": Vector2i(23, 6),
				"hero_spawn": Vector2i(6, 20),
				"player_spawns": [Vector2i(5, 19), Vector2i(7, 21), Vector2i(6, 18)],
				"rival_spawns": [Vector2i(21, 7), Vector2i(21, 9), Vector2i(20, 6)],
				"objective_cells": [Vector2i(9, 17), Vector2i(14, 9), Vector2i(19, 14)],
				"mechanic_data": {
					"vents": [Vector2i(10, 10), Vector2i(14, 14), Vector2i(18, 17)],
					"valves": [Vector2i(9, 17), Vector2i(14, 9), Vector2i(19, 14)],
				},
			}
		_: # cyber_root_citadel
			return {
				"player_hq": Vector2i(4, 14),
				"rival_hq": Vector2i(22, 14),
				"hero_spawn": Vector2i(6, 13),
				"player_spawns": [Vector2i(5, 12), Vector2i(5, 16), Vector2i(7, 14)],
				"rival_spawns": [Vector2i(19, 12), Vector2i(19, 16), Vector2i(18, 14)],
				"objective_cells": [Vector2i(14, 7), Vector2i(16, 14), Vector2i(14, 21)],
				"mechanic_data": {
					"generators": [Vector2i(14, 7), Vector2i(14, 21)],
					"citadel_center": Vector2i(16, 14),
				},
			}


func get_deus_hq_world_pos() -> Vector2:
	var anchors: Dictionary = get_arena_anchors()
	return cell_to_world(anchors["player_hq"] as Vector2i)


func _draw() -> void:
	var pal: Dictionary = _get_palette()
	var line_col: Color = pal["line"] as Color
	var c0: Vector2 = cell_to_world(Vector2i(0, 0)) + Vector2(0.0, -ISO_GRID.TILE_HEIGHT * 0.5)
	var c1: Vector2 = cell_to_world(Vector2i(map_size.x - 1, 0)) + Vector2(ISO_GRID.TILE_WIDTH * 0.5, 0.0)
	var c2: Vector2 = cell_to_world(Vector2i(map_size.x - 1, map_size.y - 1)) + Vector2(0.0, ISO_GRID.TILE_HEIGHT * 0.5)
	var c3: Vector2 = cell_to_world(Vector2i(0, map_size.y - 1)) + Vector2(-ISO_GRID.TILE_WIDTH * 0.5, 0.0)
	draw_polyline(PackedVector2Array([c0, c1, c2, c3, c0]), Color(line_col.r, line_col.g, line_col.b, 0.45), 2.5, true)

	var anchors: Dictionary = get_arena_anchors()
	var p_pos: Vector2 = cell_to_world(anchors["player_hq"] as Vector2i)
	var r_pos: Vector2 = cell_to_world(anchors["rival_hq"] as Vector2i)
	draw_set_transform(p_pos, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 36, Color(player_accent.r, player_accent.g, player_accent.b, 0.62), 2.5)
	draw_set_transform(r_pos, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 36, Color(rival_accent.r, rival_accent.g, rival_accent.b, 0.62), 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
