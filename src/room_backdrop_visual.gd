class_name RoomBackdropVisual
extends Node2D

## خلفية الغرف الثابتة بنمط السايبر-أولمبياد (تُرسم مرة واحدة في _ready لأداء ممتاز على الأجهزة الضعيفة).

const BG_CATALOG_SCRIPT := preload("res://core/background_catalog.gd")

@export var level_data: LevelData
@export var fallback_room_count: int = 4
@export var room_width: float = 1024.0
@export var room_height: float = 768.0
@export var zoom_strength: float = 0.7
@export var skyline_zoom_strength: float = 0.20
@export var mouse_parallax_strength: float = 26.0
@export var tween_time: float = 0.35

var _bg_cache: Dictionary = {}
var _camera: Camera2D
var _hero_node: Node2D = null
var _last_camera_position: Vector2 = Vector2(INF, INF)
var _mouse_parallax: Vector2 = Vector2.ZERO
var _scaler: DepthScaler = null
var _bg_zoom: float = 1.0
var _sky_zoom: float = 1.0
var _zoom_tween: Tween = null


func _ready() -> void:
	z_index = -10
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preload_backgrounds()
	call_deferred("_bind_player_depth_scaler")
	queue_redraw()


func _bind_player_depth_scaler() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var players: Array[Node] = tree.get_nodes_in_group("player")
	for p: Node in players:
		if p != null and p.has_method("get_depth_scaler"):
			_hero_node = p as Node2D
			var sc: DepthScaler = p.call("get_depth_scaler") as DepthScaler
			if sc != null:
				bind_depth_scaler(sc)
				return


func bind_depth_scaler(depth_scaler: DepthScaler) -> void:
	if _scaler != null and is_instance_valid(_scaler):
		if _scaler.stage_changed.is_connected(_on_depth_stage_changed):
			_scaler.stage_changed.disconnect(_on_depth_stage_changed)
	_scaler = depth_scaler
	if _scaler == null:
		return
	if not _scaler.stage_changed.is_connected(_on_depth_stage_changed):
		_scaler.stage_changed.connect(_on_depth_stage_changed)
	_apply_depth_zoom(_scaler.stage, false)


func _on_depth_stage_changed(s: int) -> void:
	_apply_depth_zoom(s, true)


func _apply_depth_zoom(s: int, animate: bool) -> void:
	if _scaler == null:
		return
	var denom: float = float(maxi(_scaler.stages - 1, 1))
	var t: float = clampf(float(s) / denom, 0.0, 1.0)
	var target_bg_zoom: float = 1.0 + zoom_strength * (1.0 - t)
	var target_sky_zoom: float = 1.0 + skyline_zoom_strength * (1.0 - t)
	if _zoom_tween != null and _zoom_tween.is_running():
		_zoom_tween.kill()
	if animate:
		_zoom_tween = create_tween()
		_zoom_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_zoom_tween.tween_method(_set_zoom_progress.bind(_bg_zoom, target_bg_zoom, _sky_zoom, target_sky_zoom), 0.0, 1.0, tween_time)
	else:
		_bg_zoom = target_bg_zoom
		_sky_zoom = target_sky_zoom
		queue_redraw()


func _set_zoom_progress(alpha: float, from_bg: float, to_bg: float, from_sky: float, to_sky: float) -> void:
	_bg_zoom = lerpf(from_bg, to_bg, alpha)
	_sky_zoom = lerpf(from_sky, to_sky, alpha)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_2d()
	var needs_redraw: bool = false
	if _camera != null:
		var camera_position: Vector2 = _camera.global_position
		if camera_position.distance_squared_to(_last_camera_position) > 1.0:
			_last_camera_position = camera_position
			needs_redraw = true
	if DisplayServer.get_name() != "headless":
		var vp: Viewport = get_viewport()
		var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2.ZERO
		if vp_size.x > 1.0 and vp_size.y > 1.0:
			var mp: Vector2 = vp.get_mouse_position()
			var mouse_norm := Vector2(
				clampf((mp.x / vp_size.x - 0.5) * 2.0, -1.0, 1.0),
				clampf((mp.y / vp_size.y - 0.5) * 2.0, -1.0, 1.0)
			)
			var target_p: Vector2 = mouse_norm * mouse_parallax_strength
			if _hero_node != null and is_instance_valid(_hero_node):
				target_p.y += clampf((_hero_node.global_position.y - 500.0) * 0.04, -14.0, 14.0)
			var next_p: Vector2 = _mouse_parallax.lerp(target_p, clampf(delta * 8.0, 0.0, 1.0))
			if next_p.distance_squared_to(_mouse_parallax) > 0.05:
				_mouse_parallax = next_p
				needs_redraw = true
	if needs_redraw:
		queue_redraw()


func _preload_backgrounds() -> void:
	if level_data == null:
		var arena_path := "res://assets/cyberforge/concepts/concept-arena.jpg"
		if ResourceLoader.exists(arena_path):
			_bg_cache[arena_path] = load(arena_path) as Texture2D
		return

	for room: RoomData in level_data.rooms:
		if room == null or room.background_path.is_empty():
			continue
		if not _bg_cache.has(room.background_path) and ResourceLoader.exists(room.background_path):
			_bg_cache[room.background_path] = load(room.background_path) as Texture2D


func set_room_background_by_id(room_idx: int, bg_id: String) -> bool:
	if level_data == null or room_idx < 0 or room_idx >= level_data.rooms.size():
		return false
	var entry: Dictionary = BG_CATALOG_SCRIPT.get_background_by_id(bg_id)
	var tex: Texture2D = BG_CATALOG_SCRIPT.load_texture_by_id(bg_id)
	if tex == null:
		return false
	var rd: RoomData = level_data.rooms[room_idx]
	if rd == null:
		return false
	rd.background_path = str(entry.get("path", rd.background_path))
	if entry.has("accent_color"):
		rd.accent_color = Color(str(entry["accent_color"]))
	_bg_cache[rd.background_path] = tex
	queue_redraw()
	return true


func apply_chapter_backgrounds(chapter_id: String) -> int:
	if level_data == null:
		return 0
	var bgs: Array[Dictionary] = BG_CATALOG_SCRIPT.get_backgrounds_by_chapter(chapter_id)
	if bgs.is_empty():
		return 0
	var applied: int = 0
	for i: int in range(level_data.rooms.size()):
		var entry: Dictionary = bgs[i % bgs.size()]
		if set_room_background_by_id(i, str(entry.get("id", ""))):
			applied += 1
	return applied


func _draw() -> void:
	var room_list: Array[RoomData] = []
	if level_data != null and not level_data.rooms.is_empty():
		room_list = level_data.rooms
	else:
		for i: int in range(fallback_room_count):
			var rd := RoomData.new()
			rd.room_id = i
			rd.room_name = "Sector %02d" % (i + 1)
			rd.bounds = Rect2(float(i) * room_width, 0.0, room_width, room_height)
			rd.background_path = "res://assets/cyberforge/concepts/concept-arena.jpg"
			room_list.append(rd)

	var font: Font = ThemeDB.fallback_font
	for rd: RoomData in room_list:
		var r: Rect2 = rd.bounds
		draw_rect(r, Color("#070D19"), true)

		var tex: Texture2D = _bg_cache.get(rd.background_path, null) as Texture2D
		if tex != null:
			var tex_sz: Vector2 = tex.get_size()
			var zoom_factor: float = maxf(1.12 * _bg_zoom, 1.0)
			var region_sz: Vector2 = tex_sz / zoom_factor
			var max_src: Vector2 = (tex_sz - region_sz).max(Vector2.ZERO)
			var src_pos: Vector2 = ((tex_sz - region_sz) * 0.5 + _mouse_parallax * 0.55).clamp(Vector2.ZERO, max_src)
			var src_rect := Rect2(src_pos, region_sz)
			draw_texture_rect_region(tex, r, src_rect, Color(0.84, 0.92, 1.0, 0.58))

		_draw_distant_skyline(r, rd.accent_color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# شبكة أرضية وخلفية هندسية خفيفة للسايبر-أولمبياد
		var grid_col := Color(rd.accent_color.r, rd.accent_color.g, rd.accent_color.b, 0.10)
		var x_step: float = 128.0
		var gx: float = r.position.x + x_step
		while gx < r.end.x:
			draw_line(Vector2(gx, r.position.y), Vector2(gx, r.end.y - 128.0), grid_col, 1.0)
			gx += x_step
		var gy: float = 128.0
		while gy < r.end.y - 128.0:
			draw_line(Vector2(r.position.x, gy), Vector2(r.end.x, gy), grid_col, 1.0)
			gy += 128.0

		# إطار نيون لحدود الغرفة وعمود البوابة
		draw_rect(Rect2(r.position + Vector2(6.0, 64.0), r.size - Vector2(12.0, 192.0)), Color(rd.accent_color.r, rd.accent_color.g, rd.accent_color.b, 0.22), false, 2.0)
		draw_line(Vector2(r.end.x - 16.0, 320.0), Vector2(r.end.x - 16.0, 640.0), Color(rd.accent_color.r, rd.accent_color.g, rd.accent_color.b, 0.45), 4.0)

		if font != null:
			draw_string(font, r.position + Vector2(28.0, 92.0), "SECTOR %02d // %s" % [rd.room_id + 1, rd.room_name.to_upper()], HORIZONTAL_ALIGNMENT_LEFT, 560.0, 14, Color(rd.accent_color.r, rd.accent_color.g, rd.accent_color.b, 0.72))


func _draw_distant_skyline(room: Rect2, accent: Color) -> void:
	var camera_position: Vector2 = _camera.global_position if is_instance_valid(_camera) else Vector2.ZERO
	var room_center: Vector2 = room.get_center()
	var skyline_origin := Vector2(room_center.x + camera_position.x * 0.14, room_center.y) - _mouse_parallax * 0.8
	draw_set_transform(skyline_origin, 0.0, Vector2(_sky_zoom, _sky_zoom))
	var local_room := Rect2(room.position - room_center, room.size)
	var horizon_y: float = local_room.position.y + local_room.size.y * 0.62
	draw_line(
		Vector2(local_room.position.x, horizon_y),
		Vector2(local_room.end.x, horizon_y),
		Color(accent.r, accent.g, accent.b, 0.16),
		2.0
	)
	for building_index: int in range(9):
		var variation: float = float((building_index * 37 + int(room.position.x) * 3) % 83)
		var width: float = 54.0 + fposmod(variation, 38.0)
		var height: float = 92.0 + fposmod(variation * 2.3, 154.0)
		var x: float = local_room.position.x + float(building_index) * 124.0 - 20.0
		var building: Rect2 = Rect2(x, horizon_y - height, width, height)
		var clipped: Rect2 = building.intersection(local_room)
		if clipped.size.x <= 1.0 or clipped.size.y <= 1.0:
			continue
		draw_rect(clipped, Color(0.015, 0.035, 0.075, 0.50), true)
		draw_rect(
			Rect2(clipped.position, Vector2(2.0, clipped.size.y)),
			Color(accent.r, accent.g, accent.b, 0.20),
			true
		)
		for window_index: int in range(4):
			var window_y: float = clipped.position.y + 16.0 + float(window_index) * 26.0
			if window_y < horizon_y - 8.0 and clipped.position.x + 20.0 < clipped.end.x:
				draw_rect(
					Rect2(Vector2(clipped.position.x + 12.0, window_y), Vector2(8.0, 3.0)),
					Color(accent.r, accent.g, accent.b, 0.22),
					true
				)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
