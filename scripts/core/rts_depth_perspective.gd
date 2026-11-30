class_name RTSDepthPerspective
extends RefCounted

## نظام العمق والمنظور الموحد الإلزامي لكل عنصر متحرك في جميع المراحل والشاشات:
## يصغّر الحجم بسلاسة عند الابتعاد للداخل (أعلى الخريطة) ويكبّر عند الاقتراب للخارج (أسفل الخريطة).

const MIN_DEPTH_SCALE: float = 0.72
const MAX_DEPTH_SCALE: float = 1.24


static func compute_depth_factor(world_y: float, min_y: float = -60.0, max_y: float = 2300.0) -> float:
	var t: float = clampf((world_y - min_y) / maxf(max_y - min_y, 1.0), 0.0, 1.0)
	return lerpf(MIN_DEPTH_SCALE, MAX_DEPTH_SCALE, t)


static func apply_to_visual(visual: Node2D, base_scale: float, world_y: float, min_y: float = -60.0, max_y: float = 2300.0) -> float:
	var factor: float = compute_depth_factor(world_y, min_y, max_y)
	if visual != null:
		var s: float = base_scale * factor
		visual.scale = Vector2(s, s)
	return factor
