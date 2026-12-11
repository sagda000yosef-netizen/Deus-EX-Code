class_name RTSDepthPerspective
extends RefCounted

## نظام العمق والمنظور الموحد الإلزامي لكل عنصر متحرك في جميع المراحل والشاشات:
## يصغّر الحجم بسلاسة عند الابتعاد للداخل (أعلى الخريطة) ويكبّر عند الاقتراب للخارج (أسفل الخريطة).

const MIN_DEPTH_SCALE: float = 0.85
const MAX_DEPTH_SCALE: float = 1.14

const ROLE_TARGET_BOXES: Dictionary = {
	"drone": Vector2(64.0, 56.0),
	"trooper": Vector2(88.0, 76.0),
	"champion": Vector2(104.0, 92.0),
	"medium_tank": Vector2(112.0, 84.0),
	"helicopter": Vector2(118.0, 96.0),
	"building_standard": Vector2(205.0, 220.0),
	"building_hq": Vector2(272.0, 248.0),
}

const OPAQUE_BOUNDS_PATH: String = "res://data/sprite_opaque_bounds.json"

## Primitive-only caches (String -> Rect2i / Vector2) so no Texture2D/Image leaks at exit.
static var _bounds_json_loaded: bool = false
static var _opaque_rect_cache: Dictionary = {}
static var _opaque_size_cache: Dictionary = {}


static func target_box_for_role(role_key: String) -> Vector2:
	var k: String = role_key.to_lower().strip_edges()
	match k:
		"recon", "support", "recon_drone", "maintenance_drone", "drone":
			return ROLE_TARGET_BOXES["drone"] as Vector2
		"infantry_robot", "trooper":
			return ROLE_TARGET_BOXES["trooper"] as Vector2
		"heavy", "hero", "champion":
			return ROLE_TARGET_BOXES["champion"] as Vector2
		"vehicle", "medium_tank":
			return ROLE_TARGET_BOXES["medium_tank"] as Vector2
		"medevac_helicopter", "helicopter":
			return ROLE_TARGET_BOXES["helicopter"] as Vector2
		"building_hq", "hq":
			return ROLE_TARGET_BOXES["building_hq"] as Vector2
		"building_standard", "building":
			return ROLE_TARGET_BOXES["building_standard"] as Vector2
		_:
			return ROLE_TARGET_BOXES["trooper"] as Vector2


static func _ensure_precomputed_bounds() -> void:
	if _bounds_json_loaded:
		return
	_bounds_json_loaded = true
	if not FileAccess.file_exists(OPAQUE_BOUNDS_PATH):
		return
	var f: FileAccess = FileAccess.open(OPAQUE_BOUNDS_PATH, FileAccess.READ)
	if f == null:
		return
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		for k: Variant in d.keys():
			var p: String = str(k)
			var arr_v: Variant = d[k]
			if arr_v is Array:
				var arr: Array = arr_v as Array
				if arr.size() >= 4:
					var w: int = maxi(int(arr[2]), 1)
					var h: int = maxi(int(arr[3]), 1)
					_opaque_rect_cache[p] = Rect2i(int(arr[0]), int(arr[1]), w, h)
					_opaque_size_cache[p] = Vector2(float(w), float(h))


static func get_opaque_rect(tex: Texture2D) -> Rect2i:
	if tex == null:
		return Rect2i(0, 0, 1, 1)
	_ensure_precomputed_bounds()
	var rpath: String = tex.resource_path
	if not rpath.is_empty() and _opaque_rect_cache.has(rpath):
		return _opaque_rect_cache[rpath] as Rect2i
	var tw: int = maxi(tex.get_width(), 1)
	var th: int = maxi(tex.get_height(), 1)
	var rect := Rect2i(0, 0, tw, th)
	var img: Image = tex.get_image()
	if img != null and not img.is_empty():
		var used: Rect2i = img.get_used_rect()
		if used.size.x > 4 and used.size.y > 4:
			rect = used
	if not rpath.is_empty():
		_opaque_rect_cache[rpath] = rect
		_opaque_size_cache[rpath] = Vector2(float(rect.size.x), float(rect.size.y))
	return rect


static func get_opaque_pixel_size(tex: Texture2D) -> Vector2:
	if tex == null:
		return Vector2.ONE
	_ensure_precomputed_bounds()
	var rpath: String = tex.resource_path
	if not rpath.is_empty() and _opaque_size_cache.has(rpath):
		return _opaque_size_cache[rpath] as Vector2
	var r: Rect2i = get_opaque_rect(tex)
	return Vector2(float(maxi(r.size.x, 1)), float(maxi(r.size.y, 1)))


static func compute_box_fit_scale(tex: Texture2D, target_box: Vector2) -> float:
	if tex == null:
		return 1.0
	var op: Vector2 = get_opaque_pixel_size(tex)
	return minf(target_box.x / maxf(op.x, 1.0), target_box.y / maxf(op.y, 1.0))


static func compute_role_scale(tex: Texture2D, role_key: String) -> float:
	return compute_box_fit_scale(tex, target_box_for_role(role_key))


static func resolve_stage_y_bounds(context_node: Node, fallback_min_y: float = -60.0, fallback_max_y: float = 2300.0) -> Vector2:
	if context_node != null and context_node.is_inside_tree():
		var tree: SceneTree = context_node.get_tree()
		if tree != null:
			var nav_map: Node = tree.get_first_node_in_group("rts_nav_map")
			if nav_map != null and is_instance_valid(nav_map) and nav_map.has_method("get_map_world_bounds"):
				var b_var: Variant = nav_map.call("get_map_world_bounds")
				if b_var is Rect2:
					var b: Rect2 = b_var as Rect2
					if b.size.y > 64.0:
						return Vector2(b.position.y, b.end.y)
	return Vector2(fallback_min_y, fallback_max_y)


static func compute_depth_factor(world_y: float, min_y: float = -60.0, max_y: float = 2300.0) -> float:
	var t: float = clampf((world_y - min_y) / maxf(max_y - min_y, 1.0), 0.0, 1.0)
	return lerpf(MIN_DEPTH_SCALE, MAX_DEPTH_SCALE, t)


static func compute_stage_depth_factor(world_y: float, context_node: Node = null) -> float:
	var bounds: Vector2 = resolve_stage_y_bounds(context_node)
	return compute_depth_factor(world_y, bounds.x, bounds.y)


static func apply_to_visual(visual: Node2D, base_scale: float, world_y: float, min_y: float = -60.0, max_y: float = 2300.0) -> float:
	var factor: float = compute_depth_factor(world_y, min_y, max_y)
	if visual != null:
		var s: float = base_scale * factor
		visual.scale = Vector2(s, s)
	return factor


static func apply_to_visual_in_stage(visual: Node2D, base_scale: float, world_y: float, context_node: Node = null) -> float:
	var ctx: Node = context_node if context_node != null else visual
	var bounds: Vector2 = resolve_stage_y_bounds(ctx)
	return apply_to_visual(visual, base_scale, world_y, bounds.x, bounds.y)
