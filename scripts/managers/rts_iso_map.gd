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
@export var arena_plate_path: String = ""
@export var arena_plate_is_diamond: bool = false
@export var arena_rim_color: Color = Color("#00D4FF")
@export var tactical_grid_alpha: float = 0.05
@export var biome_id: String = ""
@export var use_classic_1998_terrain: bool = true

const CLASSIC_SHADER_PATH := "res://assets/shaders/classic_1998_terrain.gdshader"
const TEX_DUNE_SAND := "res://assets/environment/terrain/terrain_dune_sand.png"
const TEX_DUNE_PLATEAU := "res://assets/environment/terrain/terrain_dune_rock_plateau.png"
const TEX_DUNE_ALLOY := "res://assets/environment/terrain/terrain_dune_alloy_field.png"
const TEX_AOE_GRASS := "res://assets/environment/terrain/terrain_aoe_grass.png"
const TEX_AOE_DIRT := "res://assets/environment/terrain/terrain_aoe_dirt_road.png"
const TEX_AOE_WATER := "res://assets/environment/terrain/terrain_aoe_water.png"
const TEX_VOLCANIC := "res://assets/environment/terrain/terrain_volcanic_basalt.png"
const TEX_TUNDRA := "res://assets/environment/terrain/terrain_tundra_snow.png"

const PROP_DUNE_MESA := "res://assets/environment/props/prop_dune_rock_mesa.png"
const PROP_DUNE_CLIFF := "res://assets/environment/props/prop_dune_cliff_rocks.png"
const PROP_AOE_TREE := "res://assets/environment/props/prop_aoe_forest_tree.png"
const PROP_AOE_PALM := "res://assets/environment/props/prop_aoe_palm_tree.png"
const PROP_AOE_BOULDER := "res://assets/environment/props/prop_aoe_mossy_boulder.png"
const PROP_ALLOY_ORE := "res://assets/environment/props/prop_alloy_ore_node.png"

var tile_layer: TileMapLayer = null
var nav_grid: RTSNavigationGrid = null
var _terrain_grid: Dictionary = {}
var _obstacles_root: Node2D = null
var _props_root: Node2D = null
var _arena_surface: Node2D = null
var _arena_rim_points: PackedVector2Array = PackedVector2Array()
var _world_bounds: Rect2 = Rect2()
var _tex_cache: Dictionary = {}
var _shadow_tex: Texture2D = null


func _ready() -> void:
	z_index = -10
	add_to_group("rts_nav_map")
	_build_map()


func _build_map() -> void:
	if _arena_surface != null:
		_arena_surface.queue_free()
		_arena_surface = null
	if tile_layer != null:
		tile_layer.queue_free()
	if _obstacles_root != null:
		_obstacles_root.queue_free()
	if _props_root != null:
		_props_root.queue_free()
		_props_root = null

	_terrain_grid.clear()
	_arena_rim_points = PackedVector2Array()

	var classic_active: bool = _can_use_classic_1998_terrain()
	var has_plate: bool = classic_active or (not arena_plate_path.is_empty() and ResourceLoader.exists(arena_plate_path))
	var effective_skirt: int = 0 if has_plate else skirt_margin

	tile_layer = TileMapLayer.new()
	tile_layer.name = "IsoTileMapLayer"
	tile_layer.tile_set = _create_lightweight_iso_tileset() if classic_active else _create_isometric_tileset()
	var grid_alpha: float = minf(tactical_grid_alpha, 0.06) if classic_active else (tactical_grid_alpha if has_plate else 1.0)
	tile_layer.modulate = Color(1.0, 1.0, 1.0, grid_alpha)
	tile_layer.visible = not classic_active
	add_child(tile_layer)

	_obstacles_root = Node2D.new()
	_obstacles_root.name = "BlockedObstacles"
	add_child(_obstacles_root)

	for y: int in range(-effective_skirt, map_size.y + effective_skirt):
		for x: int in range(-effective_skirt, map_size.x + effective_skirt):
			var cell := Vector2i(x, y)
			if x < 0 or x >= map_size.x or y < 0 or y >= map_size.y:
				if not classic_active:
					tile_layer.set_cell(cell, 0, Vector2i(TerrainType.OUTER_FLOOR, 0))
				continue
			var t_type: int = _determine_terrain(cell)
			_terrain_grid[cell] = t_type
			if not classic_active:
				tile_layer.set_cell(cell, 0, Vector2i(t_type, 0))
			if t_type == TerrainType.BLOCKED_PILLAR:
				_spawn_pillar_collider(cell)

	_compute_world_bounds()

	if classic_active:
		_build_classic_1998_surface()
	elif has_plate:
		_build_arena_surface()

	_rebuild_navigation()
	queue_redraw()


func _can_use_classic_1998_terrain() -> bool:
	return use_classic_1998_terrain and ResourceLoader.exists(CLASSIC_SHADER_PATH) and ResourceLoader.exists(TEX_DUNE_SAND)


func _resolve_biome_id() -> String:
	if not biome_id.is_empty():
		return biome_id
	var p: String = arena_plate_path.to_lower()
	if p.contains("gaia"):
		return "aoe_grassland"
	if p.contains("ares"):
		return "volcanic_wastes"
	if p.contains("oracle"):
		return "tundra_highlands"
	return "dune_desert"


func _load_cached_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_tex_cache[path] = tex
	return tex


func _get_biome_textures(b_id: String) -> Dictionary:
	match b_id:
		"aoe_grassland":
			return {
				"base": TEX_AOE_GRASS,
				"plateau": TEX_AOE_DIRT,
				"resource": TEX_DUNE_ALLOY,
				"water": TEX_AOE_WATER,
				"shore": TEX_DUNE_SAND,
				"tint": Color(1.0, 1.0, 1.0, 1.0),
			}
		"volcanic_wastes":
			return {
				"base": TEX_VOLCANIC,
				"plateau": TEX_DUNE_PLATEAU,
				"resource": TEX_DUNE_ALLOY,
				"water": TEX_AOE_WATER,
				"shore": TEX_AOE_DIRT,
				"tint": Color(1.0, 0.96, 0.94, 1.0),
			}
		"tundra_highlands":
			return {
				"base": TEX_TUNDRA,
				"plateau": TEX_DUNE_PLATEAU,
				"resource": TEX_DUNE_ALLOY,
				"water": TEX_AOE_WATER,
				"shore": TEX_DUNE_PLATEAU,
				"tint": Color(0.96, 0.98, 1.0, 1.0),
			}
		_:
			return {
				"base": TEX_DUNE_SAND,
				"plateau": TEX_DUNE_PLATEAU,
				"resource": TEX_DUNE_ALLOY,
				"water": TEX_AOE_WATER,
				"shore": TEX_DUNE_SAND,
				"tint": Color(1.0, 1.0, 1.0, 1.0),
			}


func _build_classic_1998_surface() -> void:
	var shader: Shader = load(CLASSIC_SHADER_PATH) as Shader
	if shader == null:
		return
	var b_id: String = _resolve_biome_id()
	var tex_spec: Dictionary = _get_biome_textures(b_id)

	var origin: Vector2 = cell_to_world(Vector2i(0, 0))
	var step_x: Vector2 = (cell_to_world(Vector2i(1, 0)) as Vector2) - origin
	var step_y: Vector2 = (cell_to_world(Vector2i(0, 1)) as Vector2) - origin
	var p_tl: Vector2 = origin - step_x * 0.5 - step_y * 0.5
	var p_tr: Vector2 = p_tl + step_x * float(map_size.x)
	var p_br: Vector2 = p_tr + step_y * float(map_size.y)
	var p_bl: Vector2 = p_tl + step_y * float(map_size.y)
	_arena_rim_points = PackedVector2Array([p_tl, p_tr, p_br, p_bl, p_tl])

	var splat_tex: Texture2D = _build_splat_texture(b_id)
	var full_rect: Rect2 = _world_bounds.grow(2200.0)
	var poly := Polygon2D.new()
	poly.name = "ArenaSurface"
	poly.z_index = -5
	poly.polygon = PackedVector2Array([
		full_rect.position,
		Vector2(full_rect.end.x, full_rect.position.y),
		full_rect.end,
		Vector2(full_rect.position.x, full_rect.end.y),
	])

	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tex_base", _load_cached_tex(str(tex_spec["base"])))
	mat.set_shader_parameter("tex_plateau", _load_cached_tex(str(tex_spec["plateau"])))
	mat.set_shader_parameter("tex_resource", _load_cached_tex(str(tex_spec["resource"])))
	mat.set_shader_parameter("tex_water", _load_cached_tex(str(tex_spec["water"])))
	mat.set_shader_parameter("tex_shore", _load_cached_tex(str(tex_spec["shore"])))
	mat.set_shader_parameter("splat_mask", splat_tex)
	mat.set_shader_parameter("world_origin", _world_bounds.position)
	mat.set_shader_parameter("world_size", _world_bounds.size)
	mat.set_shader_parameter("tile_world_size", 512.0)
	mat.set_shader_parameter("biome_tint", tex_spec["tint"])
	poly.material = mat

	_arena_surface = poly
	add_child(_arena_surface)
	move_child(_arena_surface, 0)

	_populate_classic_props(b_id)


func _create_lightweight_iso_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = Vector2i(int(ISO_GRID.TILE_WIDTH), int(ISO_GRID.TILE_HEIGHT))
	return ts


func _build_splat_texture(b_id: String) -> ImageTexture:
	var sw: int = 64
	var sh: int = 64
	var img := Image.create(sw, sh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 1.0))
	var origin: Vector2 = _world_bounds.position
	var sz: Vector2 = Vector2(maxf(_world_bounds.size.x, 1.0), maxf(_world_bounds.size.y, 1.0))

	for cell_var: Variant in _terrain_grid.keys():
		var cell: Vector2i = cell_var as Vector2i
		var t_type: int = int(_terrain_grid[cell])
		if t_type != TerrainType.DEUS_PAD and t_type != TerrainType.CONDUIT and t_type != TerrainType.ALLOY_NODE:
			continue
		var wp: Vector2 = cell_to_world(cell)
		var px: int = clampi(int(roundf(((wp.x - origin.x) / sz.x) * float(sw - 1))), 0, sw - 1)
		var py: int = clampi(int(roundf(((wp.y - origin.y) / sz.y) * float(sh - 1))), 0, sh - 1)
		if t_type == TerrainType.ALLOY_NODE:
			_paint_splat_disc(img, sw, sh, px, py, 3, 1)
		else:
			_paint_splat_disc(img, sw, sh, px, py, 2, 0)

	if b_id == "aoe_grassland":
		var ponds: Array[Vector2] = [Vector2(0.12, 0.14), Vector2(0.88, 0.22), Vector2(0.86, 0.84)]
		for p: Vector2 in ponds:
			_paint_splat_disc(img, sw, sh, int(p.x * float(sw)), int(p.y * float(sh)), 6, 2)

	for y: int in range(sh):
		for x: int in range(sw):
			var c: Color = img.get_pixel(x, y)
			var nv: float = 0.5 + 0.28 * sin(float(x) * 0.37 + float(y) * 0.23) * cos(float(x) * 0.19 - float(y) * 0.31) + 0.14 * sin(float(x) * 0.71 - float(y) * 0.53)
			c.a = clampf(nv, 0.0, 1.0)
			img.set_pixel(x, y, c)

	return ImageTexture.create_from_image(img)


func _paint_splat_disc(img: Image, sw: int, sh: int, cx: int, cy: int, radius: int, channel: int) -> void:
	for dy: int in range(-radius, radius + 1):
		var py: int = cy + dy
		if py < 0 or py >= sh:
			continue
		for dx: int in range(-radius, radius + 1):
			var px: int = cx + dx
			if px < 0 or px >= sw:
				continue
			var d: float = sqrt(float(dx * dx + dy * dy)) / maxf(float(radius), 1.0)
			if d > 1.0:
				continue
			var strength: float = clampf(1.0 - d * d, 0.0, 1.0)
			var c: Color = img.get_pixel(px, py)
			if channel == 0:
				c.r = maxf(c.r, strength)
			elif channel == 1:
				c.g = maxf(c.g, strength)
			elif channel == 2:
				c.b = maxf(c.b, strength)
			img.set_pixel(px, py, c)


func _get_shadow_texture() -> Texture2D:
	if _shadow_tex != null:
		return _shadow_tex
	var sw: int = 64
	var sh: int = 32
	var img := Image.create(sw, sh, false, Image.FORMAT_RGBA8)
	var hw: float = float(sw) * 0.5
	var hh: float = float(sh) * 0.5
	for y: int in range(sh):
		for x: int in range(sw):
			var dx: float = (float(x) + 0.5 - hw) / hw
			var dy: float = (float(y) + 0.5 - hh) / hh
			var r2: float = dx * dx + dy * dy
			var a: float = clampf((1.0 - r2) * 0.42, 0.0, 0.42) if r2 < 1.0 else 0.0
			img.set_pixel(x, y, Color(0.03, 0.04, 0.06, a))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


func _populate_classic_props(b_id: String) -> void:
	_props_root = Node2D.new()
	_props_root.name = "ClassicEnvironmentProps"
	_props_root.y_sort_enabled = true
	_props_root.z_index = 1
	add_child(_props_root)

	for cell_var: Variant in _terrain_grid.keys():
		var cell: Vector2i = cell_var as Vector2i
		var t_type: int = int(_terrain_grid[cell])
		var h: int = absi(cell.x * 73 + cell.y * 139)
		if t_type == TerrainType.BLOCKED_PILLAR:
			var spec: Dictionary = _pick_pillar_prop_spec(b_id, h)
			_spawn_env_prop("Prop_%d_%d" % [cell.x, cell.y], cell_to_world(cell), str(spec["path"]), float(spec["width"]), spec["tint"] as Color)
		elif t_type == TerrainType.ALLOY_NODE:
			if (cell.x + cell.y) % 2 == 0:
				_spawn_env_prop("OreProp_%d_%d" % [cell.x, cell.y], cell_to_world(cell) + Vector2(0.0, 4.0), PROP_ALLOY_ORE, 68.0, Color.WHITE)

	var border_cells: Array[Vector2i] = [
		Vector2i(-4, 4), Vector2i(-5, 14), Vector2i(-4, 24), Vector2i(-6, 36),
		Vector2i(8, -5), Vector2i(20, -4), Vector2i(34, -5), Vector2i(44, -3),
		Vector2i(map_size.x + 4, 6), Vector2i(map_size.x + 5, 18), Vector2i(map_size.x + 4, 30), Vector2i(map_size.x + 5, 40),
		Vector2i(10, map_size.y + 4), Vector2i(22, map_size.y + 5), Vector2i(35, map_size.y + 4), Vector2i(44, map_size.y + 5),
		Vector2i(-6, -4), Vector2i(map_size.x + 4, -4), Vector2i(-5, map_size.y + 4), Vector2i(map_size.x + 5, map_size.y + 4),
	]
	for i: int in range(border_cells.size()):
		var bc: Vector2i = border_cells[i]
		var spec: Dictionary = _pick_border_prop_spec(b_id, i)
		_spawn_env_prop("BorderProp_%d" % i, cell_to_world(bc), str(spec["path"]), float(spec["width"]), spec["tint"] as Color)


func _pick_pillar_prop_spec(b_id: String, seed_val: int) -> Dictionary:
	match b_id:
		"aoe_grassland":
			if seed_val % 3 == 0:
				return {"path": PROP_AOE_BOULDER, "width": 88.0, "tint": Color.WHITE}
			return {"path": PROP_AOE_TREE, "width": 108.0, "tint": Color.WHITE}
		"volcanic_wastes":
			return {"path": PROP_DUNE_CLIFF, "width": 98.0, "tint": Color(0.54, 0.46, 0.44, 1.0)}
		"tundra_highlands":
			if seed_val % 3 == 0:
				return {"path": PROP_DUNE_CLIFF, "width": 94.0, "tint": Color(0.84, 0.92, 1.0, 1.0)}
			return {"path": PROP_AOE_BOULDER, "width": 92.0, "tint": Color(0.86, 0.94, 1.0, 1.0)}
		_:
			if seed_val % 2 == 0:
				return {"path": PROP_DUNE_MESA, "width": 106.0, "tint": Color.WHITE}
			return {"path": PROP_DUNE_CLIFF, "width": 94.0, "tint": Color.WHITE}


func _pick_border_prop_spec(b_id: String, idx: int) -> Dictionary:
	match b_id:
		"aoe_grassland":
			if idx % 5 == 0:
				return {"path": PROP_AOE_PALM, "width": 96.0, "tint": Color.WHITE}
			if idx % 3 == 0:
				return {"path": PROP_AOE_BOULDER, "width": 118.0, "tint": Color.WHITE}
			return {"path": PROP_AOE_TREE, "width": 134.0, "tint": Color.WHITE}
		"volcanic_wastes":
			if idx % 2 == 0:
				return {"path": PROP_DUNE_MESA, "width": 146.0, "tint": Color(0.46, 0.40, 0.38, 1.0)}
			return {"path": PROP_DUNE_CLIFF, "width": 124.0, "tint": Color(0.52, 0.44, 0.42, 1.0)}
		"tundra_highlands":
			if idx % 2 == 0:
				return {"path": PROP_DUNE_MESA, "width": 140.0, "tint": Color(0.82, 0.90, 1.0, 1.0)}
			return {"path": PROP_AOE_BOULDER, "width": 116.0, "tint": Color(0.86, 0.94, 1.0, 1.0)}
		_:
			if idx % 4 == 0:
				return {"path": PROP_AOE_PALM, "width": 96.0, "tint": Color.WHITE}
			if idx % 2 == 0:
				return {"path": PROP_DUNE_MESA, "width": 148.0, "tint": Color.WHITE}
			return {"path": PROP_DUNE_CLIFF, "width": 124.0, "tint": Color.WHITE}


func _spawn_env_prop(node_name: String, world_pos: Vector2, tex_path: String, target_width: float, tint: Color) -> void:
	if _props_root == null:
		return
	var tex: Texture2D = _load_cached_tex(tex_path)
	if tex == null:
		return
	var holder := Node2D.new()
	holder.name = node_name
	holder.position = world_pos

	var sh := Sprite2D.new()
	sh.name = "GroundShadow"
	sh.texture = _get_shadow_texture()
	sh.z_index = -1
	var sh_scale_x: float = (target_width * 1.08) / 64.0
	sh.scale = Vector2(sh_scale_x, sh_scale_x * 0.85)
	sh.position = Vector2(4.0, 4.0)
	holder.add_child(sh)

	var spr := Sprite2D.new()
	spr.name = "PropSprite"
	spr.texture = tex
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	spr.modulate = tint
	var sc: float = target_width / maxf(float(tex.get_width()), 1.0)
	spr.scale = Vector2(sc, sc)
	spr.offset = Vector2(0.0, -float(tex.get_height()) * 0.42)
	holder.add_child(spr)

	_props_root.add_child(holder)


func remove_cell_prop(cell: Vector2i) -> void:
	if _props_root == null:
		return
	var p: Node = _props_root.get_node_or_null("Prop_%d_%d" % [cell.x, cell.y])
	if p != null:
		p.queue_free()


func _build_arena_surface() -> void:
	var tex: Texture2D = load(arena_plate_path) as Texture2D
	if tex == null:
		return
	var origin: Vector2 = cell_to_world(Vector2i(0, 0))
	var step_x: Vector2 = (cell_to_world(Vector2i(1, 0)) as Vector2) - origin
	var step_y: Vector2 = (cell_to_world(Vector2i(0, 1)) as Vector2) - origin
	var p_tl: Vector2 = origin - step_x * 0.5 - step_y * 0.5
	var p_tr: Vector2 = p_tl + step_x * float(map_size.x)
	var p_br: Vector2 = p_tr + step_y * float(map_size.y)
	var p_bl: Vector2 = p_tl + step_y * float(map_size.y)
	_arena_rim_points = PackedVector2Array([p_tl, p_tr, p_br, p_bl, p_tl])

	if arena_plate_is_diamond:
		var spr := Sprite2D.new()
		spr.name = "ArenaSurface"
		spr.z_index = -1
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spr.position = (p_tl + p_br) * 0.5
		var diamond_w: float = absf(p_tr.x - p_bl.x)
		var diamond_h: float = absf(p_br.y - p_tl.y)
		spr.scale = Vector2(
			diamond_w / maxf(float(tex.get_width()), 1.0),
			diamond_h / maxf(float(tex.get_height()), 1.0)
		)
		_arena_surface = spr
	else:
		var poly := Polygon2D.new()
		poly.name = "ArenaSurface"
		poly.z_index = -1
		poly.texture = tex
		poly.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		poly.polygon = PackedVector2Array([p_tl, p_tr, p_br, p_bl])
		var tw: float = maxf(float(tex.get_width()), 1.0)
		var th: float = maxf(float(tex.get_height()), 1.0)
		var half_h: float = minf(th * 0.5, tw * 0.25)
		var half_w: float = half_h * 2.0
		var cx: float = tw * 0.5
		var cy: float = th * 0.5
		poly.uv = PackedVector2Array([
			Vector2(cx, cy - half_h),
			Vector2(cx + half_w, cy),
			Vector2(cx, cy + half_h),
			Vector2(cx - half_w, cy),
		])
		_arena_surface = poly

	add_child(_arena_surface)
	move_child(_arena_surface, 0)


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
				var grain: float = float(((px * 37 + py * 17) & 7) - 3) * 0.008
				if dist >= 0.90:
					col = border_c.lightened(0.14) if (px < int(hw) and py < int(hh)) else border_c.darkened(0.10)
				elif t_idx == TerrainType.CONDUIT and absf(dx - dy) < 0.08:
					col = Color("#00D4FF").lerp(fill_c, 0.42)
				elif t_idx == TerrainType.CONDUIT and absf(dx - dy) < 0.16:
					col = Color("#38BDF8").lerp(fill_c, 0.72)
				elif t_idx == TerrainType.DEUS_PAD and dist < 0.35:
					col = Color("#00D4FF").lerp(fill_c, 0.58)
				elif t_idx == TerrainType.DEUS_PAD and dist >= 0.68 and dist < 0.76:
					col = Color("#00D4FF").lerp(fill_c, 0.72)
				elif t_idx == TerrainType.ALLOY_NODE and dist < 0.44:
					col = Color("#FDE047") if dist < 0.16 else (Color("#F59E0B") if dist < 0.28 else Color("#B45309"))
				elif t_idx == TerrainType.BLOCKED_PILLAR:
					col = fill_c.lightened(0.28 if dist < 0.45 else 0.16) if py < int(hh) else fill_c.darkened(0.26)
				else:
					# نقش فولاذي خفيف وخط تقسيم هندسي للتمييز عن الخلفية المسطحة
					if dist >= 0.54 and dist < 0.58:
						col = fill_c.lightened(0.08)
					col = Color(
						clampf(col.r + grain, 0.0, 1.0),
						clampf(col.g + grain, 0.0, 1.0),
						clampf(col.b + grain * 1.2, 0.0, 1.0),
						col.a
					)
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
	var rim: PackedVector2Array = _arena_rim_points
	if rim.size() < 5:
		var c0: Vector2 = cell_to_world(Vector2i(0, 0)) + Vector2(0.0, -ISO_GRID.TILE_HEIGHT * 0.5)
		var c1: Vector2 = cell_to_world(Vector2i(map_size.x - 1, 0)) + Vector2(ISO_GRID.TILE_WIDTH * 0.5, 0.0)
		var c2: Vector2 = cell_to_world(Vector2i(map_size.x - 1, map_size.y - 1)) + Vector2(0.0, ISO_GRID.TILE_HEIGHT * 0.5)
		var c3: Vector2 = cell_to_world(Vector2i(0, map_size.y - 1)) + Vector2(-ISO_GRID.TILE_WIDTH * 0.5, 0.0)
		rim = PackedVector2Array([c0, c1, c2, c3, c0])
	draw_polyline(rim, Color(arena_rim_color.r, arena_rim_color.g, arena_rim_color.b, 0.28), 2.0, true)

	# رسم معلم بصري لقطاع قيادة DEUS
	var hq_pos: Vector2 = get_deus_hq_world_pos()
	draw_arc(hq_pos, 42.0, 0.0, TAU, 36, Color(arena_rim_color.r, arena_rim_color.g, arena_rim_color.b, 0.35), 2.0)
	draw_circle(hq_pos, 6.0, Color(arena_rim_color.r, arena_rim_color.g, arena_rim_color.b, 0.55))
