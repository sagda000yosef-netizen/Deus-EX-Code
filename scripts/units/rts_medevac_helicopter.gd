class_name RTSMedevacHelicopter
extends Node2D

## طائرة الإسعاف المروحية DEUS (Medevac Helicopter):
## تتعقب وحدات العدو المحيّدة (STANDBY)، تسحبها جوًا، وتنقلها إلى مركز الأبحاث
## لإعادة تدويرها واكتشاف تكنولوجيا العدو واكتساب نقاط خبرة وموارد.

signal unit_extracted(unit_name_ar: String)
signal unit_recycled(tech_name_ar: String, xp_gained: int, alloys_gained: int, data_gained: int, delivered_to_lab: bool)

const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")
const THEATER_DIPLO := preload("res://scripts/core/rts_theater_diplomacy.gd")
const HELI_SCAN_GROUPS: Array[String] = ["faction_deus", "faction_ares", "faction_gaia", "faction_oracle", "faction_prometheus"]
const HELI_FRONT_PATH: String = "res://assets/processed/deus/vehicles/deus_medevac_helicopter.png"
const HELI_BACK_PATH: String = "res://assets/processed/deus/vehicles/deus_medevac_helicopter_back.png"

const DISCOVERABLE_TECHS: Array[Dictionary] = [
	{"id": "rail_rifle", "name_ar": "تقنية البندقية الكهرومغناطيسية (ARES)"},
	{"id": "shield_matrix", "name_ar": "مصفوفة درع التزامن المتقدمة"},
	{"id": "deep_core_drill", "name_ar": "مثقاب النواة العميقة لاستخلاص السبائك"},
	{"id": "oracle_forecast", "name_ar": "خوارزمية التنبؤ التكتيكي ORACLE"},
]

enum HeliState {
	IDLE_PATROL,
	FLYING_TO_UNIT,
	EXTRACTING,
	RETURNING_TO_LAB,
	UNLOADING,
}

@export var move_speed: float = 235.0
@export var pickup_range: float = 34.0
@export var dropoff_range: float = 72.0
@export var extract_duration: float = 1.2
@export var unload_duration: float = 0.8
@export var base_sprite_scale: float = 0.145
@export var front_texture_path: String = HELI_FRONT_PATH
@export var back_texture_path: String = HELI_BACK_PATH
@export var research_building_id: String = "deus_research_center"
@export var faction_id: String = "deus"

var is_in_standby: bool = false
var home_pos: Vector2 = Vector2.ZERO
var hq_node: Node2D = null
var research_center: Node2D = null

var state: int = HeliState.IDLE_PATROL
var recycled_count: int = 0
var total_xp: int = 0

var _target_unit: Node2D = null
var _target_drop_node: Node2D = null
var _delivered_to_lab: bool = false
var _state_timer: float = 0.0
var _scan_timer: float = 0.0
var _orbit_angle: float = 0.0
var _rotor_angle: float = 0.0
var _hover_phase: float = 0.0
var _facing_dir: int = 1
var _facing_back: bool = false
var _carrying_unit: bool = false
var _carried_label_ar: String = ""
var _tech_cursor: int = 0
var _front_tex: Texture2D = null
var _back_tex: Texture2D = null
var _back_tex_path_resolved: String = ""
var _back_tex_attempted: bool = false
var _front_norm_scale: float = 0.145
var _back_norm_scale: float = 0.145
var _sprite: Sprite2D = null
var _cached_y_bounds: Vector2 = Vector2.ZERO
var _has_cached_y_bounds: bool = false


func _ready() -> void:
	z_index = 15
	add_to_group("deus_medevac_helicopters")
	if home_pos == Vector2.ZERO:
		home_pos = global_position
	_setup_sprite()
	queue_redraw()


func _setup_sprite() -> void:
	var f_path: String = front_texture_path if not front_texture_path.is_empty() else HELI_FRONT_PATH
	var b_path: String = back_texture_path if not back_texture_path.is_empty() else HELI_BACK_PATH
	if ResourceLoader.exists(f_path):
		_front_tex = load(f_path) as Texture2D
	if _front_tex == null:
		return
	_back_tex_path_resolved = b_path
	_back_tex_attempted = false
	_front_norm_scale = DEPTH_PERSP.compute_role_scale(_front_tex, "helicopter")
	_back_norm_scale = _front_norm_scale
	_sprite = Sprite2D.new()
	_sprite.name = "HeliSprite"
	_sprite.texture = _front_tex
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.scale = Vector2(_front_norm_scale, _front_norm_scale)
	_sprite.position = Vector2(0.0, -40.0)
	add_child(_sprite)


func _ensure_back_texture() -> void:
	if _back_tex_attempted:
		return
	_back_tex_attempted = true
	if not _back_tex_path_resolved.is_empty() and ResourceLoader.exists(_back_tex_path_resolved):
		_back_tex = load(_back_tex_path_resolved) as Texture2D
		if _back_tex != null:
			_back_norm_scale = DEPTH_PERSP.compute_role_scale(_back_tex, "helicopter")


func set_research_center(lab_node: Node2D) -> void:
	research_center = lab_node


func get_status_text_ar() -> String:
	match state:
		HeliState.FLYING_TO_UNIT:
			return "🚁 متجهة لإسعاف وحدة"
		HeliState.EXTRACTING:
			return "🧲 جاري سحب العدو..."
		HeliState.RETURNING_TO_LAB:
			return "🔬 نقل إلى مركز الأبحاث" if _delivered_to_lab else "🏛️ نقل إلى مركز القيادة"
		HeliState.UNLOADING:
			return "♻️ إعادة تدوير واكتشاف التقنية"
		_:
			return "✅ جاهزة"


func _play_heli_sfx(sfx_key: String) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var deck: Node = tree.get_first_node_in_group("rts_audio_deck")
	if deck != null and deck.has_method("play_sfx_at"):
		deck.call("play_sfx_at", sfx_key, global_position)


func _find_neutralized_enemy() -> Node2D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var best: Node2D = null
	var best_d: float = INF
	for grp: String in HELI_SCAN_GROUPS:
		if grp == "faction_" + faction_id:
			continue
		for n: Node in tree.get_nodes_in_group(grp):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if n.is_in_group("rts_buildings") or not n.is_in_group("rts_units"):
				continue
			if not bool(n.get("is_in_standby")):
				continue
			if n.has_meta("medevac_claimed"):
				continue
			if not THEATER_DIPLO.are_factions_hostile_in_tree(tree, faction_id, str(n.get("faction_id"))):
				continue
			var d: float = global_position.distance_to((n as Node2D).global_position)
			if d < best_d:
				best_d = d
				best = n as Node2D
	return best


func _resolve_dropoff_target() -> Node2D:
	if research_center != null and is_instance_valid(research_center):
		_delivered_to_lab = true
		return research_center
	var tree: SceneTree = get_tree()
	if tree != null:
		for b: Node in tree.get_nodes_in_group("rts_buildings"):
			if not (b is Node2D) or not is_instance_valid(b):
				continue
			if b.has_method("get_building_id") and str(b.call("get_building_id")) == research_building_id:
				research_center = b as Node2D
				_delivered_to_lab = true
				return research_center
	_delivered_to_lab = false
	if hq_node != null and is_instance_valid(hq_node):
		return hq_node
	return null


func _move_toward_point(target_pos: Vector2, speed_mult: float, delta: float) -> float:
	var to_t: Vector2 = target_pos - global_position
	var dist: float = to_t.length()
	if dist > 1.0:
		if absf(to_t.x) > 3.0:
			_facing_dir = 1 if to_t.x >= 0.0 else -1
		if absf(to_t.y) > 3.0:
			_facing_back = to_t.y < 0.0
		var step: float = minf(move_speed * speed_mult * delta, dist)
		global_position += (to_t / dist) * step
	return global_position.distance_to(target_pos)


func _process(delta: float) -> void:
	_rotor_angle = fmod(_rotor_angle + delta * 26.0, TAU)
	_hover_phase = fmod(_hover_phase + delta * 4.2, TAU)
	_orbit_angle = fmod(_orbit_angle + delta * 0.72, TAU)

	match state:
		HeliState.IDLE_PATROL:
			var patrol_pt: Vector2 = home_pos + Vector2(cos(_orbit_angle) * 86.0, sin(_orbit_angle) * 44.0)
			_move_toward_point(patrol_pt, 0.55, delta)
			_scan_timer -= delta
			if _scan_timer <= 0.0:
				_scan_timer = 0.30
				var found: Node2D = _find_neutralized_enemy()
				if found != null:
					found.set_meta("medevac_claimed", true)
					_target_unit = found
					state = HeliState.FLYING_TO_UNIT

		HeliState.FLYING_TO_UNIT:
			if _target_unit == null or not is_instance_valid(_target_unit) or not bool(_target_unit.get("is_in_standby")):
				_target_unit = null
				state = HeliState.IDLE_PATROL
			else:
				var d: float = _move_toward_point(_target_unit.global_position, 1.0, delta)
				if d <= pickup_range:
					_state_timer = extract_duration
					state = HeliState.EXTRACTING
					_play_heli_sfx("radar")

		HeliState.EXTRACTING:
			_state_timer -= delta
			if _target_unit != null and is_instance_valid(_target_unit):
				_move_toward_point(_target_unit.global_position, 0.45, delta)
			if _state_timer <= 0.0:
				var u_name: String = "وحدة ARES"
				if _target_unit != null and is_instance_valid(_target_unit):
					if _target_unit.has_method("get_display_name_ar"):
						u_name = str(_target_unit.call("get_display_name_ar"))
					_target_unit.queue_free()
				_target_unit = null
				_carrying_unit = true
				_carried_label_ar = u_name
				unit_extracted.emit(u_name)
				_target_drop_node = _resolve_dropoff_target()
				state = HeliState.RETURNING_TO_LAB

		HeliState.RETURNING_TO_LAB:
			var drop_pos: Vector2 = _target_drop_node.global_position if (_target_drop_node != null and is_instance_valid(_target_drop_node)) else home_pos
			var d_drop: float = _move_toward_point(drop_pos, 1.0, delta)
			if d_drop <= dropoff_range:
				_state_timer = unload_duration
				state = HeliState.UNLOADING

		HeliState.UNLOADING:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_complete_recycling()

	if _sprite != null:
		if not _has_cached_y_bounds and is_inside_tree():
			_cached_y_bounds = DEPTH_PERSP.resolve_stage_y_bounds(self)
			_has_cached_y_bounds = true
		var min_y: float = _cached_y_bounds.x if _has_cached_y_bounds else -60.0
		var max_y: float = _cached_y_bounds.y if _has_cached_y_bounds else 2300.0
		var depth_s: float = DEPTH_PERSP.compute_depth_factor(global_position.y, min_y, max_y)
		var bob_y: float = sin(_hover_phase) * 3.5
		if _facing_back:
			_ensure_back_texture()
		var use_back: bool = _back_tex != null and _facing_back
		var eff_scale: float = (_back_norm_scale if use_back else _front_norm_scale) * depth_s
		_sprite.position = Vector2(0.0, -40.0 * depth_s + bob_y)
		_sprite.scale = Vector2(eff_scale, eff_scale)
		_sprite.flip_h = _facing_dir < 0
		if use_back:
			_sprite.texture = _back_tex
		elif _front_tex != null:
			_sprite.texture = _front_tex

	queue_redraw()


func _complete_recycling() -> void:
	_carrying_unit = false
	_carried_label_ar = ""
	recycled_count += 1
	var tech_entry: Dictionary = DISCOVERABLE_TECHS[_tech_cursor % DISCOVERABLE_TECHS.size()]
	_tech_cursor += 1
	var tech_name_ar: String = str(tech_entry.get("name_ar", "تقنية ARES"))
	var xp_gain: int = 75 if _delivered_to_lab else 45
	var alloys_gain: int = 35 if _delivered_to_lab else 25
	var data_gain: int = 25 if _delivered_to_lab else 15
	total_xp += xp_gain
	_play_heli_sfx("upgrade")
	unit_recycled.emit(tech_name_ar, xp_gain, alloys_gain, data_gain, _delivered_to_lab)
	_target_drop_node = null
	state = HeliState.IDLE_PATROL


func _draw() -> void:
	var depth_s: float = DEPTH_PERSP.compute_stage_depth_factor(global_position.y, self)
	var bob_y: float = sin(_hover_phase) * 3.5
	var air_pos := Vector2(0.0, -40.0 * depth_s + bob_y)

	# 1. ظل المروحية على الأرض
	draw_set_transform(Vector2(0.0, 12.0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 24.0 * depth_s, Color(0.0, 0.0, 0.0, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. شعاع السحب أو التفريغ البلازمي
	if state == HeliState.EXTRACTING and _target_unit != null and is_instance_valid(_target_unit):
		var target_local: Vector2 = to_local(_target_unit.global_position)
		draw_line(air_pos, target_local, Color(0.0, 0.85, 1.0, 0.35), 11.0, true)
		draw_line(air_pos, target_local, Color("#00FFA3"), 3.2, true)
		draw_circle(target_local, 14.0, Color(0.0, 1.0, 0.64, 0.28))
	elif state == HeliState.UNLOADING:
		var lab_pos: Vector2 = to_local(_target_drop_node.global_position) if (_target_drop_node != null and is_instance_valid(_target_drop_node)) else Vector2.ZERO
		draw_line(air_pos, lab_pos + Vector2(0.0, -24.0), Color(0.96, 0.62, 0.04, 0.40), 9.0, true)
		draw_line(air_pos, lab_pos + Vector2(0.0, -24.0), Color("#00D4FF"), 2.8, true)

	# 3. إن توفر السبرايت نكتفي بالظل والشعاع؛ وإلا نرسم الهيكل البرمجي البديل
	if _sprite != null:
		return
	draw_set_transform(air_pos, 0.0, Vector2(depth_s * float(_facing_dir), depth_s))

	# ذيل المروحية ومروحة الذيل
	draw_line(Vector2(-10.0, -2.0), Vector2(-34.0, -6.0), Color("#1E293B"), 5.5, true)
	draw_line(Vector2(-10.0, -2.0), Vector2(-34.0, -6.0), Color("#00D4FF"), 1.6, true)
	var tail_r: float = 8.0 * absf(sin(_rotor_angle * 1.4))
	draw_line(Vector2(-34.0, -6.0 - tail_r), Vector2(-34.0, -6.0 + tail_r), Color("#94A3B8"), 2.2, true)

	# قمرة زجاجية وهيكل رئيسي وزلاجات هبوط
	draw_line(Vector2(-12.0, 13.0), Vector2(14.0, 13.0), Color("#475569"), 2.4, true)
	draw_line(Vector2(-8.0, 8.0), Vector2(-10.0, 13.0), Color("#475569"), 2.0, true)
	draw_line(Vector2(8.0, 8.0), Vector2(10.0, 13.0), Color("#475569"), 2.0, true)

	var hull_pts := PackedVector2Array([
		Vector2(-18.0, -7.0),
		Vector2(10.0, -9.0),
		Vector2(24.0, -1.0),
		Vector2(20.0, 8.0),
		Vector2(-16.0, 8.0),
	])
	draw_colored_polygon(hull_pts, Color("#E2E8F0"))
	draw_polyline(PackedVector2Array([hull_pts[0], hull_pts[1], hull_pts[2], hull_pts[3], hull_pts[4], hull_pts[0]]), Color("#0284C7"), 2.0, true)

	var canopy_pts := PackedVector2Array([
		Vector2(8.0, -7.0),
		Vector2(21.0, -1.0),
		Vector2(16.0, 4.0),
		Vector2(6.0, 4.0),
	])
	draw_colored_polygon(canopy_pts, Color("#00D4FF"))

	# شارة الصليب الطبي المضيء (إسعاف DEUS)
	draw_rect(Rect2(-9.0, -3.5, 9.0, 3.0), Color("#00FFA3"), true)
	draw_rect(Rect2(-6.0, -6.5, 3.0, 9.0), Color("#00FFA3"), true)

	# المروحة الرئيسية الدوارة
	var blade_len: float = 34.0
	var b1 := Vector2(cos(_rotor_angle) * blade_len, sin(_rotor_angle) * blade_len * 0.34)
	var b2 := Vector2(cos(_rotor_angle + PI * 0.5) * blade_len, sin(_rotor_angle + PI * 0.5) * blade_len * 0.34)
	var rotor_hub := Vector2(0.0, -12.0)
	draw_line(rotor_hub - b1, rotor_hub + b1, Color(0.88, 0.95, 1.0, 0.85), 2.4, true)
	draw_line(rotor_hub - b2, rotor_hub + b2, Color(0.0, 0.83, 1.0, 0.72), 2.0, true)
	draw_circle(rotor_hub, 3.4, Color("#0F172A"))
	draw_circle(Vector2(-34.0, -10.0), 2.5, Color("#00FFA3") if _carrying_unit else Color("#00D4FF"))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
