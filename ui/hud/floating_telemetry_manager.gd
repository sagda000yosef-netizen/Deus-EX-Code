class_name FloatingTelemetryManager
extends Node2D

## Clean, rate-limited floating telemetry badges (max 1 popup per source every 1.5s,
## max 2 active popups on screen) to avoid visual clutter during 1v1 matches.

const POPUP_COOLDOWN_MSEC: int = 1500
const MAX_ACTIVE_POPUPS: int = 2

var _last_source_popup_msec: Dictionary = {}
var _active_badges: Array[FloatingPopupBadge] = []


class FloatingPopupBadge:
	extends Node2D

	var badge_text: String = ""
	var badge_color: Color = Color.CYAN
	var badge_width: float = 96.0
	var badge_height: float = 20.0
	var font_size: int = 10

	func configure(text: String, accent_color: Color) -> void:
		badge_text = text
		badge_color = accent_color
		var font: Font = ThemeDB.fallback_font
		if font != null:
			var text_size: Vector2 = font.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			badge_width = clampf(text_size.x + 22.0, 76.0, 185.0)
		queue_redraw()

	func _draw() -> void:
		var r: float = badge_height * 0.5
		var half_inner: float = maxf((badge_width - badge_height) * 0.5, 4.0)
		var bg_color: Color = Color(0.035, 0.06, 0.13, 0.82)
		var border_col: Color = Color(badge_color.r, badge_color.g, badge_color.b, 0.85)

		draw_circle(Vector2(-half_inner, 0.0), r, bg_color)
		draw_circle(Vector2(half_inner, 0.0), r, bg_color)
		draw_rect(Rect2(Vector2(-half_inner, -r), Vector2(half_inner * 2.0, badge_height)), bg_color)

		draw_arc(Vector2(-half_inner, 0.0), r, PI * 0.5, PI * 1.5, 14, border_col, 1.4, true)
		draw_arc(Vector2(half_inner, 0.0), r, -PI * 0.5, PI * 0.5, 14, border_col, 1.4, true)
		draw_line(Vector2(-half_inner, -r), Vector2(half_inner, -r), border_col, 1.4, true)
		draw_line(Vector2(-half_inner, r), Vector2(half_inner, r), border_col, 1.4, true)

		var font: Font = ThemeDB.fallback_font
		if font != null:
			var str_size: Vector2 = font.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
			var text_pos: Vector2 = Vector2(-badge_width * 0.5, str_size.y * 0.28)
			draw_string(
				font,
				text_pos,
				badge_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				badge_width,
				font_size,
				badge_color.lightened(0.30)
			)


func _ready() -> void:
	z_index = 35
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		if bus.has_signal("world_feedback_requested") and not bus.is_connected("world_feedback_requested", _on_world_feedback_requested):
			bus.connect("world_feedback_requested", _on_world_feedback_requested)


func _on_world_feedback_requested(world_pos: Vector2, text: String, color: Color, _sfx_type: String) -> void:
	if text.is_empty():
		return

	var source_key: String = _resolve_source_key(world_pos)
	var now_msec: int = Time.get_ticks_msec()
	var prev_msec: int = int(_last_source_popup_msec.get(source_key, 0))
	if now_msec - prev_msec < POPUP_COOLDOWN_MSEC:
		return
	_last_source_popup_msec[source_key] = now_msec

	spawn_popup(world_pos, text, color)


func _resolve_source_key(world_pos: Vector2) -> String:
	var tree: SceneTree = get_tree()
	if tree != null:
		var closest_id: String = ""
		var closest_sq: float = 6400.0
		for node: Node in tree.get_nodes_in_group("kinetic_bots"):
			if not (node is KineticBot) or not is_instance_valid(node):
				continue
			var bot: KineticBot = node as KineticBot
			var d_sq: float = bot.global_position.distance_squared_to(world_pos)
			if d_sq < closest_sq:
				closest_sq = d_sq
				closest_id = bot.get_unit_id()
		if not closest_id.is_empty():
			return "bot:%s" % closest_id

	return "cell:%d_%d" % [roundi(world_pos.x / 120.0), roundi(world_pos.y / 120.0)]


func spawn_popup(world_pos: Vector2, text: String, color: Color) -> void:
	# Prune freed badges and enforce strict max active cap of 2 badges
	var valid_badges: Array[FloatingPopupBadge] = []
	for existing: FloatingPopupBadge in _active_badges:
		if is_instance_valid(existing):
			valid_badges.append(existing)
	_active_badges = valid_badges

	while _active_badges.size() >= MAX_ACTIVE_POPUPS:
		var oldest: FloatingPopupBadge = _active_badges.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var spawn_pos: Vector2 = world_pos + Vector2(0.0, -18.0)
	for existing: FloatingPopupBadge in _active_badges:
		if is_instance_valid(existing) and existing.global_position.distance_squared_to(spawn_pos) < 1600.0:
			spawn_pos.y -= 24.0

	var badge: FloatingPopupBadge = FloatingPopupBadge.new()
	badge.configure(text, color)
	badge.global_position = spawn_pos
	badge.scale = Vector2(0.60, 0.60)
	badge.modulate.a = 1.0
	add_child(badge)
	_active_badges.append(badge)

	var tween: Tween = badge.create_tween()
	tween.set_parallel(true)
	tween.tween_property(badge, "position:y", badge.position.y - 34.0, 0.80).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(badge, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(badge, "modulate:a", 0.0, 0.30).set_delay(0.50)
	tween.chain().tween_callback(badge.queue_free)
