class_name RTSScenarioNodes
extends RefCounted

## عقد المسرح الخماسي المستقلة: المقر الرئيسي للفصيل (FactionHQNode) ورسّام المحاور الاستراتيجية (ObjectiveNodesDrawer).

const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")


class FactionHQNode:
	extends Node2D

	signal sync_changed(hq: Node2D, cur_sync: float, max_s: float)
	signal hq_standby_reached(hq: Node2D)

	var faction_id: String = "deus"
	var visual_faction_id: String = "deus"
	var display_name_ar: String = "المقر"
	var accent_color: Color = Color("#00D4FF")
	var sprite_path: String = ""
	var sprite_tint: Color = Color.WHITE
	var max_sync: float = 420.0
	var sync_level: float = 420.0
	var sprite_scale_base: float = 0.22
	var is_in_standby: bool = false
	var _sprite: Sprite2D = null
	var _hit_flash: float = 0.0

	func _ready() -> void:
		add_to_group("faction_" + faction_id)
		add_to_group("rts_buildings")
		if not sprite_path.is_empty() and ResourceLoader.exists(sprite_path):
			var tex: Texture2D = load(sprite_path) as Texture2D
			if tex != null:
				_sprite = Sprite2D.new()
				_sprite.texture = tex
				_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				_sprite.position = Vector2(0.0, -30.0)
				_sprite.modulate = sprite_tint
				var role: String = "building_hq" if max_sync > 300.0 else "building_standard"
				var norm_s: float = DEPTH_PERSP.compute_role_scale(tex, role)
				DEPTH_PERSP.apply_to_visual_in_stage(_sprite, norm_s, global_position.y, self)
				add_child(_sprite)
		queue_redraw()

	func _process(delta: float) -> void:
		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta)
			if _sprite != null:
				if _hit_flash > 0.0:
					_sprite.modulate = Color(1.0, 0.45, 0.45)
				elif is_in_standby:
					_sprite.modulate = Color(0.55, 0.62, 0.72, 0.72)
				else:
					_sprite.modulate = sprite_tint

	func get_building_id() -> String:
		return "%s_hq" % faction_id

	func get_display_name_ar() -> String:
		return display_name_ar

	func apply_sync_disruption(amount: float) -> void:
		if is_in_standby or amount <= 0.0:
			return
		sync_level = maxf(0.0, sync_level - amount)
		_hit_flash = 0.18
		sync_changed.emit(self, sync_level, max_sync)
		if sync_level <= 0.0:
			is_in_standby = true
			hq_standby_reached.emit(self)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0.0, 12.0), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 48.0, 0.0, TAU, 36, Color(accent_color.r, accent_color.g, accent_color.b, 0.68), 2.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if _sprite == null:
			draw_rect(Rect2(-24.0, -34.0, 48.0, 34.0), accent_color.darkened(0.35), true)
			draw_rect(Rect2(-24.0, -34.0, 48.0, 34.0), accent_color, false, 2.0)
		var bar_w: float = 68.0
		var bar_y: float = -66.0
		var ratio: float = clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w, 6.0), Color(0.04, 0.08, 0.16, 0.90), true)
		var col: Color = Color("#F59E0B") if is_in_standby else accent_color
		draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * ratio, 6.0), col, true)


class ObjectiveNodesDrawer:
	extends Node2D

	var nodes_ref: Array[Dictionary] = []
	var player_col: Color = Color("#00FFA3")
	var phase: float = 0.0
	var _redraw_accum: float = 0.0

	func _process(delta: float) -> void:
		phase = fmod(phase + delta * 3.0, TAU)
		_redraw_accum += delta
		if _redraw_accum >= 0.06:
			_redraw_accum = 0.0
			queue_redraw()

	func _draw() -> void:
		for item: Dictionary in nodes_ref:
			var wp: Vector2 = item.get("world", Vector2.ZERO) as Vector2
			var prog: float = float(item.get("progress", 0.0))
			var cap: bool = bool(item.get("captured", false))
			var col: Color = player_col if cap else Color("#FBBF24")
			draw_set_transform(wp, 0.0, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 54.0, Color(col.r, col.g, col.b, 0.14 if not cap else 0.24))
			draw_arc(Vector2.ZERO, 56.0, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.55), 2.2)
			draw_arc(Vector2.ZERO, 42.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(prog, 0.0, 1.0), 32, col, 3.6)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var bob: float = sin(phase) * 3.0
			draw_circle(wp + Vector2(0.0, -22.0 + bob), 7.5, col)
			draw_circle(wp + Vector2(0.0, -22.0 + bob), 3.2, Color.WHITE)
