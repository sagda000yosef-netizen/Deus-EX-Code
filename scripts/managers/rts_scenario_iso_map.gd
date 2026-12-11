class_name RTSScenarioIsoMap
extends RTSIsoMap

## خريطة المسرح الاستراتيجي الخماسي (76x76 Grand Pentagon Theater) للسيناريوهات الثلاثة الذكية.
## تستضيف الفصائل الخمسة معًا (لكل فصيل هضبة سيادية 16x13 تتسع لمنشآته الـ 8) + نواة Prime Nexus المركزية + 5 محاور اتصالات وأحواض تعدين.

@export var arena_id: String = "bio_dome_sanctuary"
@export var theater_mode: String = "pentagon_5"
@export var player_accent: Color = Color("#00FFA3")
@export var rival_accent: Color = Color("#38BDF8")
@export var defer_initial_build: bool = false

const PENTAGON_MAP_SIZE := Vector2i(76, 76)
const PRIME_NEXUS_CELL := Vector2i(38, 38)

const RELAY_CELLS: Array[Vector2i] = [
	Vector2i(38, 17),
	Vector2i(59, 34),
	Vector2i(50, 50),
	Vector2i(26, 50),
	Vector2i(17, 34),
]

const BASIN_CENTERS: Array[Vector2i] = [
	Vector2i(26, 22),
	Vector2i(50, 22),
	Vector2i(52, 42),
	Vector2i(38, 51),
	Vector2i(24, 42),
]

var _dynamic_colliders: Dictionary = {} # Vector2i -> StaticBody2D
var _cached_terrain_lookup: Dictionary = {} # Vector2i -> int (TerrainType)
var _sector_draw_cache: Array[Dictionary] = []


func _ready() -> void:
	map_size = PENTAGON_MAP_SIZE
	skirt_margin = 14
	z_index = -10
	add_to_group("rts_nav_map")
	_prepare_terrain_lookup()
	if not defer_initial_build:
		_build_map()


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
	_prepare_terrain_lookup()
	if is_inside_tree():
		_clear_dynamic_colliders()
		_build_map()


func _clear_dynamic_colliders() -> void:
	for cell_key: Variant in _dynamic_colliders.keys():
		var body_v: Variant = _dynamic_colliders[cell_key]
		if is_instance_valid(body_v) and body_v is StaticBody2D:
			(body_v as StaticBody2D).queue_free()
	_dynamic_colliders.clear()


func get_pentagon_sectors() -> Array[Dictionary]:
	return [
		{
			"index": 0,
			"name_ar": "هضبة ألفا السيادية (الشمال الغربي)",
			"pad_rect": Rect2i(4, 7, 16, 13),
			"hq_cell": Vector2i(10, 13),
			"hero_spawn": Vector2i(13, 13),
			"power_cell": Vector2i(6, 9),
			"build_slots": [
				Vector2i(6, 9), Vector2i(14, 9), Vector2i(6, 17), Vector2i(14, 17),
				Vector2i(17, 11), Vector2i(17, 16), Vector2i(10, 18),
			],
			"alloy_veins": [Vector2i(5, 12), Vector2i(5, 14)],
			"spawns": [Vector2i(12, 11), Vector2i(13, 15), Vector2i(14, 13), Vector2i(12, 15), Vector2i(15, 12)],
		},
		{
			"index": 1,
			"name_ar": "هضبة بيتا الفلكية (الشمال الشرقي)",
			"pad_rect": Rect2i(56, 7, 16, 13),
			"hq_cell": Vector2i(64, 13),
			"build_slots": [
				Vector2i(58, 9), Vector2i(66, 9), Vector2i(58, 17), Vector2i(66, 17),
				Vector2i(60, 18), Vector2i(69, 12), Vector2i(69, 16),
			],
			"alloy_veins": [Vector2i(70, 12), Vector2i(70, 14)],
			"spawns": [Vector2i(60, 11), Vector2i(60, 15), Vector2i(61, 13), Vector2i(58, 13)],
		},
		{
			"index": 2,
			"name_ar": "هضبة غاما الحصينة (الجنوب الشرقي)",
			"pad_rect": Rect2i(56, 52, 16, 13),
			"hq_cell": Vector2i(64, 58),
			"build_slots": [
				Vector2i(58, 54), Vector2i(66, 54), Vector2i(58, 62), Vector2i(66, 62),
				Vector2i(61, 53), Vector2i(69, 57), Vector2i(69, 61),
			],
			"alloy_veins": [Vector2i(70, 57), Vector2i(70, 59)],
			"spawns": [Vector2i(60, 56), Vector2i(60, 60), Vector2i(61, 58), Vector2i(58, 58)],
		},
		{
			"index": 3,
			"name_ar": "هضبة دلتا الجنوبية (الجنوب الأوسط)",
			"pad_rect": Rect2i(30, 59, 16, 13),
			"hq_cell": Vector2i(38, 65),
			"build_slots": [
				Vector2i(32, 61), Vector2i(42, 61), Vector2i(32, 69), Vector2i(42, 69),
				Vector2i(35, 69), Vector2i(41, 69), Vector2i(38, 61),
			],
			"alloy_veins": [Vector2i(37, 70), Vector2i(39, 70)],
			"spawns": [Vector2i(35, 62), Vector2i(41, 62), Vector2i(38, 62), Vector2i(38, 60)],
		},
		{
			"index": 4,
			"name_ar": "هضبة إبسيلون الحيوية (الجنوب الغربي)",
			"pad_rect": Rect2i(4, 52, 16, 13),
			"hq_cell": Vector2i(10, 58),
			"build_slots": [
				Vector2i(6, 54), Vector2i(14, 54), Vector2i(6, 62), Vector2i(14, 62),
				Vector2i(17, 56), Vector2i(17, 61), Vector2i(10, 63),
			],
			"alloy_veins": [Vector2i(5, 57), Vector2i(5, 59)],
			"spawns": [Vector2i(13, 56), Vector2i(13, 60), Vector2i(14, 58), Vector2i(16, 58)],
		},
	]


func get_prime_nexus_cell() -> Vector2i:
	return PRIME_NEXUS_CELL


func get_relay_cells() -> Array[Vector2i]:
	return RELAY_CELLS.duplicate()


func _prepare_terrain_lookup() -> void:
	_cached_terrain_lookup.clear()
	_sector_draw_cache = get_pentagon_sectors()

	# 1. ممرات قطاعية حتمية من كل قطاع إلى Prime Nexus (38, 38) وحلقة خماسية خارجية
	var sector_hqs: Array[Vector2i] = []
	for sec: Dictionary in _sector_draw_cache:
		sector_hqs.append(sec["hq_cell"] as Vector2i)

	for hq_c: Vector2i in sector_hqs:
		_paint_corridor_line(hq_c, PRIME_NEXUS_CELL, 1, TerrainType.CONDUIT)
	for i: int in range(sector_hqs.size()):
		var a: Vector2i = sector_hqs[i]
		var b: Vector2i = sector_hqs[(i + 1) % sector_hqs.size()]
		_paint_corridor_line(a, b, 1, TerrainType.CONDUIT)

	# 2. نواة Prime Code Nexus المركزية (11x11 مع عروق طاقة محيطة)
	for ny: int in range(33, 44):
		for nx: int in range(33, 44):
			_cached_terrain_lookup[Vector2i(nx, ny)] = TerrainType.CONDUIT
	for d_c: Vector2i in [Vector2i(34, 34), Vector2i(42, 34), Vector2i(34, 42), Vector2i(42, 42)]:
		_cached_terrain_lookup[d_c] = TerrainType.ALLOY_NODE
	_cached_terrain_lookup[PRIME_NEXUS_CELL] = TerrainType.DEUS_PAD

	# 3. محطات الاتصالات الوسطى وأحواض السبائك النادرة
	for rc: Vector2i in RELAY_CELLS:
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				_cached_terrain_lookup[rc + Vector2i(dx, dy)] = TerrainType.CONDUIT
		_cached_terrain_lookup[rc] = TerrainType.DEUS_PAD

	for bc: Vector2i in BASIN_CENTERS:
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				_cached_terrain_lookup[bc + Vector2i(dx, dy)] = TerrainType.DEUS_PAD
		_cached_terrain_lookup[bc] = TerrainType.ALLOY_NODE
		_cached_terrain_lookup[bc + Vector2i(1, 0)] = TerrainType.ALLOY_NODE

	# 4. أعمدة/تضاريس الساحات المميزة (خارج الطرق الرئيسية والهضاب السيادية)
	var protected_cells: Dictionary = _cached_terrain_lookup.duplicate()
	for sec: Dictionary in _sector_draw_cache:
		var pr: Rect2i = sec["pad_rect"] as Rect2i
		for py: int in range(pr.position.y - 1, pr.end.y + 1):
			for px: int in range(pr.position.x - 1, pr.end.x + 1):
				protected_cells[Vector2i(px, py)] = true

	_add_biome_obstacles(protected_cells)

	# 5. فرض الهضاب السيادية الخمس (16x13 قابلة للبناء دائمًا) وعروقها الخاصة فوق أي عقبة
	for sec: Dictionary in _sector_draw_cache:
		var rect: Rect2i = sec["pad_rect"] as Rect2i
		for py: int in range(rect.position.y, rect.end.y):
			for px: int in range(rect.position.x, rect.end.x):
				_cached_terrain_lookup[Vector2i(px, py)] = TerrainType.DEUS_PAD
		for vc: Vector2i in (sec["alloy_veins"] as Array):
			_cached_terrain_lookup[vc] = TerrainType.ALLOY_NODE

	# 6. خلايا البوابات والجسور الديناميكية الخاصة بساحة البداية (تحافظ على تعاقدات A*)
	if arena_id == "bio_dome_sanctuary":
		for bx: int in [12, 13, 14]:
			_cached_terrain_lookup[Vector2i(bx, 6)] = TerrainType.CONDUIT
			_cached_terrain_lookup[Vector2i(bx, 20)] = TerrainType.CONDUIT


func _paint_corridor_line(a: Vector2i, b: Vector2i, radius: int, terrain_t: int) -> void:
	var steps: int = maxi(absi(b.x - a.x), absi(b.y - a.y))
	if steps <= 0:
		return
	for s: int in range(steps + 1):
		var t: float = float(s) / float(steps)
		var cx: int = int(round(lerpf(float(a.x), float(b.x), t)))
		var cy: int = int(round(lerpf(float(a.y), float(b.y), t)))
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var c := Vector2i(cx + dx, cy + dy)
				if ISO_GRID.is_in_bounds(c, PENTAGON_MAP_SIZE):
					_cached_terrain_lookup[c] = terrain_t


func _add_biome_obstacles(protected_cells: Dictionary) -> void:
	var candidates: Array[Vector2i] = []
	match arena_id:
		"bio_dome_sanctuary":
			for y: int in range(24, 52, 4):
				for x: int in [22, 54]:
					candidates.append(Vector2i(x, y))
		"orbital_prism_observatory":
			for i: int in range(6):
				candidates.append(Vector2i(28 + i * 4, 27))
				candidates.append(Vector2i(28 + i * 4, 49))
		"maglev_sky_viaducts":
			for x: int in range(22, 56, 3):
				candidates.append(Vector2i(x, 29))
				candidates.append(Vector2i(x, 47))
		"silent_vault_catacombs":
			for y: int in range(22, 55, 4):
				candidates.append(Vector2i(29, y))
				candidates.append(Vector2i(47, y))
		"geothermal_rift_foundry":
			for k: int in range(8):
				candidates.append(Vector2i(23 + k * 4, 24 + k * 2))
		_:
			for k: int in range(12):
				var ang: float = float(k) * TAU / 12.0
				var px: int = 38 + int(round(cos(ang) * 14.0))
				var py: int = 38 + int(round(sin(ang) * 14.0))
				candidates.append(Vector2i(px, py))

	for c: Vector2i in candidates:
		if ISO_GRID.is_in_bounds(c, PENTAGON_MAP_SIZE) and not protected_cells.has(c):
			_cached_terrain_lookup[c] = TerrainType.BLOCKED_PILLAR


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
		_:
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
	if _cached_terrain_lookup.has(cell):
		return int(_cached_terrain_lookup[cell])
	return TerrainType.FLOOR


func set_dynamic_cells_open(cells: Array[Vector2i], open: bool) -> void:
	set_cells_blocked(cells, not open)
	for cell: Vector2i in cells:
		if not ISO_GRID.is_in_bounds(cell, map_size):
			continue
		var new_type: int = TerrainType.CONDUIT if open else TerrainType.BLOCKED_PILLAR
		_terrain_grid[cell] = new_type
		_cached_terrain_lookup[cell] = new_type
		if tile_layer != null and tile_layer.visible:
			tile_layer.set_cell(cell, 0, Vector2i(new_type, 0))
		if open:
			remove_cell_prop(cell)
			if _dynamic_colliders.has(cell):
				var existing_v: Variant = _dynamic_colliders[cell]
				if is_instance_valid(existing_v) and existing_v is StaticBody2D:
					(existing_v as StaticBody2D).queue_free()
				_dynamic_colliders.erase(cell)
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
	var sectors: Array[Dictionary] = get_pentagon_sectors()
	var s0: Dictionary = sectors[0]
	var s2: Dictionary = sectors[2]

	var mech: Dictionary = {}
	var objs: Array = [PRIME_NEXUS_CELL, RELAY_CELLS[0], RELAY_CELLS[2], BASIN_CENTERS[0]]
	match arena_id:
		"bio_dome_sanctuary":
			mech = {
				"bridge_a": [Vector2i(13, 6), Vector2i(14, 6), Vector2i(13, 7), Vector2i(14, 7)],
				"bridge_b": [Vector2i(13, 20), Vector2i(14, 20), Vector2i(13, 21), Vector2i(14, 21)],
				"springs": [Vector2i(22, 24), Vector2i(54, 48)],
			}
		"orbital_prism_observatory":
			mech = {
				"prisms": [RELAY_CELLS[0], PRIME_NEXUS_CELL, RELAY_CELLS[2]],
				"prediction_pool": [BASIN_CENTERS[0], BASIN_CENTERS[1], Vector2i(38, 38), BASIN_CENTERS[3], BASIN_CENTERS[4]],
			}
		"maglev_sky_viaducts":
			mech = {
				"track_y_mid": [37, 38, 39],
				"track_y_alt": [13, 14],
				"switch_cell": Vector2i(28, 22),
			}
		"silent_vault_catacombs":
			mech = {
				"gate_a": [Vector2i(31, 38), Vector2i(31, 39)],
				"gate_b": [Vector2i(45, 38), Vector2i(45, 39)],
			}
		"geothermal_rift_foundry":
			mech = {
				"vents": [Vector2i(34, 34), Vector2i(42, 42), Vector2i(34, 42)],
				"valves": [BASIN_CENTERS[0], BASIN_CENTERS[1], BASIN_CENTERS[3]],
			}
		_:
			mech = {
				"generators": [Vector2i(34, 38), Vector2i(42, 38)],
				"citadel_center": PRIME_NEXUS_CELL,
			}

	return {
		"player_hq": s0["hq_cell"] as Vector2i,
		"rival_hq": s2["hq_cell"] as Vector2i,
		"hero_spawn": s0.get("hero_spawn", Vector2i(13, 13)) as Vector2i,
		"player_spawns": s0["spawns"],
		"rival_spawns": s2["spawns"],
		"prime_nexus_cell": PRIME_NEXUS_CELL,
		"relay_cells": RELAY_CELLS.duplicate(),
		"basin_centers": BASIN_CENTERS.duplicate(),
		"pentagon_sectors": sectors,
		"objective_cells": objs,
		"mechanic_data": mech,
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

	# حلقات الهضاب السيادية الـ 5 + نواة Prime Code Nexus المركزية
	var nexus_pos: Vector2 = cell_to_world(PRIME_NEXUS_CELL)
	draw_set_transform(nexus_pos, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 48, Color(1.0, 0.84, 0.25, 0.55), 3.0)
	draw_arc(Vector2.ZERO, 56.0, 0.0, TAU, 36, Color(0.0, 0.94, 1.0, 0.65), 2.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for sec: Dictionary in _sector_draw_cache:
		var idx: int = int(sec.get("index", 0))
		var hq_pos: Vector2 = cell_to_world(sec["hq_cell"] as Vector2i)
		var ring_col: Color = player_accent if idx == 0 else (rival_accent if idx == 2 else Color(line_col.r, line_col.g, line_col.b, 0.40))
		draw_set_transform(hq_pos, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 52.0, 0.0, TAU, 32, Color(ring_col.r, ring_col.g, ring_col.b, 0.55), 2.4)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
