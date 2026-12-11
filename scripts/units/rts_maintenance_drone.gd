class_name RTSMaintenanceDrone
extends Node2D

## درون الصيانة الآلي (Maintenance Drone):
## 1) الأولوية القصوى: يراقب منشآت الحلفاء المتضررة أو المتوقفة (STANDBY) ويصلح تزامنها.
## 2) وعند تفعيل النقل (`enable_ore_hauling`): ينقل الخامات والمعادن من كهف التعدين إلى القلعة عندما تكون المنشآت سليمة.

signal ore_delivered(amount: int, cave_node: Node2D)

const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")
const DRONE_TEXTURE_PATH: String = "res://assets/processed/deus/units/deus_maintenance_drone.png"
const DRONE_BACK_TEXTURE_PATH: String = "res://assets/processed/deus/units/deus_maintenance_drone_back.png"

@export var move_speed: float = 195.0
@export var repair_range: float = 96.0
@export var repair_rate: float = 11.5
@export var base_sprite_scale: float = 0.095
@export var front_texture_path: String = DRONE_TEXTURE_PATH
@export var back_texture_path: String = DRONE_BACK_TEXTURE_PATH
@export var enable_ore_hauling: bool = false
@export var ore_shipment_size: int = 12
@export var faction_id: String = "deus"

var is_in_standby: bool = false
var home_pos: Vector2 = Vector2.ZERO
var target_building: Node2D = null
var is_repairing: bool = false
var hq_node: Node2D = null
var mining_cave_ids: Array[String] = ["gaia_mining_cave"]
var is_carrying_ore: bool = false
var is_hauling_ore: bool = false

var _front_tex: Texture2D = null
var _back_tex: Texture2D = null
var _back_tex_path_resolved: String = ""
var _back_tex_attempted: bool = false
var _front_norm_scale: float = 0.095
var _back_norm_scale: float = 0.095
var _active_norm_scale: float = 0.095
var _sprite: Sprite2D = null
var _orbit_angle: float = 0.0
var _beam_phase: float = 0.0
var _scan_timer: float = 0.0
var _target_cave: Node2D = null
var _haul_to_hq: bool = false
var _cached_y_bounds: Vector2 = Vector2.ZERO
var _has_cached_y_bounds: bool = false


func _ready() -> void:
	add_to_group("deus_maintenance_drones")
	if home_pos == Vector2.ZERO:
		home_pos = global_position
	_setup_sprite()
	queue_redraw()


func _setup_sprite() -> void:
	var f_path: String = front_texture_path if not front_texture_path.is_empty() else DRONE_TEXTURE_PATH
	var b_path: String = back_texture_path if not back_texture_path.is_empty() else DRONE_BACK_TEXTURE_PATH
	if not ResourceLoader.exists(f_path):
		return
	_front_tex = load(f_path) as Texture2D
	if _front_tex == null:
		return
	_back_tex_path_resolved = b_path
	_back_tex_attempted = false
	_front_norm_scale = DEPTH_PERSP.compute_role_scale(_front_tex, "drone")
	_back_norm_scale = _front_norm_scale
	_active_norm_scale = _front_norm_scale
	_sprite = Sprite2D.new()
	_sprite.name = "DroneSprite"
	_sprite.texture = _front_tex
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.modulate = Color.WHITE
	_sprite.scale = Vector2(_active_norm_scale, _active_norm_scale)
	_sprite.position = Vector2(0.0, -24.0)
	add_child(_sprite)


func _ensure_back_texture() -> void:
	if _back_tex_attempted:
		return
	_back_tex_attempted = true
	if not _back_tex_path_resolved.is_empty() and ResourceLoader.exists(_back_tex_path_resolved):
		_back_tex = load(_back_tex_path_resolved) as Texture2D
		if _back_tex != null:
			_back_norm_scale = DEPTH_PERSP.compute_role_scale(_back_tex, "drone")


func _apply_drone_facing(delta_pos: Vector2) -> void:
	if _sprite == null:
		return
	if absf(delta_pos.x) > 4.0:
		_sprite.flip_h = delta_pos.x < 0.0
	if _front_tex != null and absf(delta_pos.y) > 4.0:
		var use_back: bool = delta_pos.y < 0.0
		if use_back:
			_ensure_back_texture()
		if _back_tex != null:
			_sprite.texture = _back_tex if use_back else _front_tex
			_active_norm_scale = _back_norm_scale if use_back else _front_norm_scale
		else:
			_sprite.texture = _front_tex
			_active_norm_scale = _front_norm_scale


func get_status_text_ar() -> String:
	if is_repairing and target_building != null and is_instance_valid(target_building):
		var b_name: String = str(target_building.call("get_display_name_ar")) if target_building.has_method("get_display_name_ar") else "منشأة"
		var pct: int = int(target_building.call("get_readiness_pct")) if target_building.has_method("get_readiness_pct") else 100
		return "🔧 يُصلح %s (%d%%)" % [b_name, pct]
	if target_building != null and is_instance_valid(target_building):
		return "🛫 متجه للصيانة"
	if is_hauling_ore:
		return "💎 ينقل خامات للقلعة" if is_carrying_ore else "⛏️ متجه لكهف التعدين"
	return "✅ جاهز"


func _find_active_mining_cave() -> Node2D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var best: Node2D = null
	var best_d: float = INF
	for b_node: Node in tree.get_nodes_in_group("rts_buildings"):
		if not (b_node is Node2D) or not is_instance_valid(b_node):
			continue
		if str(b_node.get("faction_id")) != faction_id:
			continue
		var sb_v: Variant = b_node.get("is_in_standby")
		if sb_v is bool and bool(sb_v):
			continue
		var b_id: String = str(b_node.call("get_building_id")) if b_node.has_method("get_building_id") else ""
		if b_id in mining_cave_ids:
			var d: float = global_position.distance_to((b_node as Node2D).global_position)
			if d < best_d:
				best_d = d
				best = b_node as Node2D
	return best


func _find_most_damaged_building() -> Node2D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var best: Node2D = null
	var best_score: float = INF
	for b_node: Node in tree.get_nodes_in_group("rts_buildings"):
		if not (b_node is Node2D) or not is_instance_valid(b_node):
			continue
		if str(b_node.get("faction_id")) != faction_id:
			continue
		var cur_sync: float = float(b_node.get("sync_level"))
		var max_s: float = maxf(float(b_node.get("max_sync")), 1.0)
		if cur_sync >= max_s - 0.1:
			continue
		var ratio: float = cur_sync / max_s
		var dist: float = global_position.distance_to((b_node as Node2D).global_position)
		# الأولوية للمنشأة الأقل جاهزية أو المتوقفة STANDBY
		var score: float = ratio * 1000.0 + dist * 0.25
		if bool(b_node.get("is_in_standby")):
			score -= 350.0
		if score < best_score:
			best_score = score
			best = b_node as Node2D
	return best


func _process(delta: float) -> void:
	_beam_phase = fmod(_beam_phase + delta * 10.0, TAU)
	_orbit_angle = fmod(_orbit_angle + delta * 0.85, TAU)
	_scan_timer -= delta

	var needs_new_scan: bool = _scan_timer <= 0.0
	if target_building == null or not is_instance_valid(target_building):
		needs_new_scan = true
	else:
		var cur_s: float = float(target_building.get("sync_level"))
		var max_s: float = float(target_building.get("max_sync"))
		if cur_s >= max_s - 0.1:
			target_building = null
			needs_new_scan = true

	if needs_new_scan:
		_scan_timer = 0.25
		target_building = _find_most_damaged_building()

	is_repairing = false
	if target_building != null and is_instance_valid(target_building):
		is_hauling_ore = false
		var target_pos: Vector2 = target_building.global_position + Vector2(-42.0, -14.0)
		var to_b: Vector2 = target_pos - global_position
		var dist: float = to_b.length()
		if dist > repair_range * 0.72:
			var step_v: Vector2 = to_b.normalized() * minf(move_speed * delta, dist)
			global_position += step_v
			_apply_drone_facing(to_b)
		if global_position.distance_to(target_building.global_position) <= repair_range + 40.0:
			is_repairing = true
			if target_building.has_method("repair_sync"):
				target_building.call("repair_sync", repair_rate * delta)
	elif enable_ore_hauling and hq_node != null and is_instance_valid(hq_node):
		if _target_cave == null or not is_instance_valid(_target_cave):
			_target_cave = _find_active_mining_cave()
		if _target_cave != null:
			is_hauling_ore = true
			var haul_target: Vector2 = (hq_node.global_position + Vector2(0.0, -24.0)) if _haul_to_hq else (_target_cave.global_position + Vector2(0.0, -18.0))
			var to_h: Vector2 = haul_target - global_position
			var h_dist: float = to_h.length()
			if h_dist <= 26.0:
				if _haul_to_hq:
					ore_delivered.emit(ore_shipment_size, _target_cave)
					is_carrying_ore = false
					_haul_to_hq = false
				else:
					is_carrying_ore = true
					_haul_to_hq = true
			else:
				var h_step: Vector2 = to_h.normalized() * minf(move_speed * 0.90 * delta, h_dist)
				global_position += h_step
				_apply_drone_facing(to_h)
		else:
			is_hauling_ore = false
			var patrol_idle: Vector2 = home_pos + Vector2(cos(_orbit_angle) * 68.0, sin(_orbit_angle) * 36.0)
			var to_idle: Vector2 = patrol_idle - global_position
			if to_idle.length() > 3.0:
				global_position += to_idle.normalized() * minf(move_speed * 0.65 * delta, to_idle.length())
				_apply_drone_facing(to_idle)
	else:
		is_hauling_ore = false
		var patrol_pt: Vector2 = home_pos + Vector2(cos(_orbit_angle) * 68.0, sin(_orbit_angle) * 36.0)
		var to_home: Vector2 = patrol_pt - global_position
		if to_home.length() > 3.0:
			global_position += to_home.normalized() * minf(move_speed * 0.65 * delta, to_home.length())
			_apply_drone_facing(to_home)

	if _sprite != null:
		if not _has_cached_y_bounds and is_inside_tree():
			_cached_y_bounds = DEPTH_PERSP.resolve_stage_y_bounds(self)
			_has_cached_y_bounds = true
		var min_y: float = _cached_y_bounds.x if _has_cached_y_bounds else -60.0
		var max_y: float = _cached_y_bounds.y if _has_cached_y_bounds else 2300.0
		DEPTH_PERSP.apply_to_visual(_sprite, _active_norm_scale, global_position.y, min_y, max_y)
		_sprite.position = Vector2(0.0, -24.0 + sin(_beam_phase * 0.45) * 3.0)
	queue_redraw()


func _draw() -> void:
	# ظل أرضي وهالة الدرون
	draw_set_transform(Vector2(0.0, 6.0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 15.0, Color(0.0, 0.0, 0.0, 0.36))
	var ring_col: Color = Color("#00FFA3") if is_repairing else (Color("#FDE047") if is_carrying_ore else Color(0.0, 0.85, 1.0, 0.55))
	draw_arc(Vector2.ZERO, 19.0, 0.0, TAU, 24, ring_col, 1.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if is_carrying_ore:
		# بلورة خامات مضيئة فوق الدرون أثناء نقل المعادن للقلعة
		var gem_c := Vector2(0.0, -46.0)
		var gem_pts := PackedVector2Array([
			gem_c + Vector2(0.0, -6.5),
			gem_c + Vector2(5.5, 0.0),
			gem_c + Vector2(0.0, 6.5),
			gem_c + Vector2(-5.5, 0.0),
		])
		draw_colored_polygon(gem_pts, Color("#00FFA3"))
		draw_polyline(PackedVector2Array([gem_pts[0], gem_pts[1], gem_pts[2], gem_pts[3], gem_pts[0]]), Color("#FDE047"), 1.4)

	if is_repairing and target_building != null and is_instance_valid(target_building):
		var p_start := Vector2(0.0, -22.0)
		var p_end: Vector2 = to_local(target_building.global_position + Vector2(0.0, -28.0))
		var pulse: float = 0.55 + 0.45 * sin(_beam_phase)
		draw_line(p_start, p_end, Color(0.0, 1.0, 0.64, 0.28 + 0.22 * pulse), 7.5, true)
		draw_line(p_start, p_end, Color("#00FFA3"), 2.8, true)
		draw_line(p_start, p_end, Color.WHITE, 1.2, true)
		draw_circle(p_end, 7.0 + 3.0 * pulse, Color(0.0, 1.0, 0.64, 0.65))
		draw_circle(p_end, 3.2, Color.WHITE)
