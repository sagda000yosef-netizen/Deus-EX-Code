class_name RTSCombatBrain
extends Node

## عقل الذكاء الاصطناعي القتالي للوحدات (مفصول تمامًا عن RTSCombatUnit).
## يدير حالات IDLE, MOVING, ENGAGING, HOLD, STANDBY واكتشاف الأعداء والاشتباك.

signal state_changed(new_state: int)

const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const THEATER_DIPLO := preload("res://scripts/core/rts_theater_diplomacy.gd")
const ALL_FACTION_GROUPS: Array[String] = [
	"faction_deus",
	"faction_ares",
	"faction_gaia",
	"faction_oracle",
	"faction_prometheus",
]

const MAX_REPATHS_PER_FRAME: int = 4

static var _stagger_seq: int = 0
static var _active_brains: int = 0
static var _frame_cache_tick: int = -1
static var _frame_tree_id: int = 0
static var _frame_group_cache: Dictionary = {}
static var _frame_diplo: Node = null
static var _frame_repath_count: int = 0

enum AIState {
	IDLE,
	MOVING,
	ENGAGING,
	HOLD,
	STANDBY,
	ATTACK_MOVING,
	RETREATING,
}

@export var vision_range: float = 290.0
@export var arrival_tolerance: float = 12.0
@export var target_buildings: bool = false
## كل كم ثانية يُعاد حساب المسار أثناء الحركة (يكشف عوائق جديدة).
@export var repath_interval: float = 0.6
## مسافة اعتبار النقطة التالية في المسار "تم الوصول إليها".
@export var waypoint_tolerance: float = 22.0
## إن لم تتحرك الوحدة هذا القدر خلال stuck_timeout نقوم بإعادة تخطيط عنيف،
## ثم نتخلى عن الأمر بدل البقاء عالقة إلى الأبد.
@export var stuck_distance: float = 3.5
@export var stuck_timeout: float = 1.8

var kinetic_unit: CharacterBody2D = null
var current_state: int = AIState.IDLE
var target_position: Vector2 = Vector2.ZERO
var target_enemy: Node2D = null

## مسار الحركة الحالي (نقاط عالمية) ومؤشر النقطة التالية.
var path_points: Array[Vector2] = []
var path_index: int = 0

var _fire_timer: float = 0.0
var _scan_timer: float = 0.0
var _repath_timer: float = 0.0
var _last_repath_target: Vector2 = Vector2.INF
var _stuck_timer: float = 0.0
var _last_pos: Vector2 = Vector2.INF
var _force_repath_count: int = 0
var _forced_run_order: bool = false
var _attack_move_target: Vector2 = Vector2.ZERO
var _has_attack_move_goal: bool = false
var _retreat_timer: float = 0.0
var _retreat_cooldown: float = 0.0
var _retreat_target: Vector2 = Vector2.ZERO
var _nav_map: Node = null
var _los_timer: float = 0.0
var _los_cached: bool = true
var _cached_faction: String = ""
var _stagger_offset: float = 0.0


func _enter_tree() -> void:
	_active_brains += 1


func _exit_tree() -> void:
	_active_brains = maxi(0, _active_brains - 1)
	if _active_brains <= 0:
		_clear_static_caches()


static func _clear_static_caches() -> void:
	_frame_group_cache.clear()
	_frame_diplo = null
	_frame_tree_id = 0
	_frame_cache_tick = -1
	_frame_repath_count = 0


static func _refresh_frame_cache(tree: SceneTree) -> void:
	if tree == null:
		return
	var tick: int = Engine.get_physics_frames()
	var tid: int = tree.get_instance_id()
	if tick != _frame_cache_tick or tid != _frame_tree_id:
		_frame_cache_tick = tick
		_frame_tree_id = tid
		_frame_group_cache.clear()
		_frame_repath_count = 0
		_frame_diplo = tree.get_first_node_in_group("rts_theater_diplomacy")


static func _get_cached_group(tree: SceneTree, grp: String) -> Array:
	if _frame_group_cache.has(grp):
		return _frame_group_cache[grp] as Array
	var nodes: Array[Node] = tree.get_nodes_in_group(grp)
	_frame_group_cache[grp] = nodes
	return nodes


func _ready() -> void:
	if kinetic_unit == null and get_parent() is CharacterBody2D:
		kinetic_unit = get_parent() as CharacterBody2D
	if kinetic_unit != null and kinetic_unit.has_signal("standby_changed"):
		kinetic_unit.connect("standby_changed", _on_standby_changed)
	_stagger_seq += 1
	_stagger_offset = float(_stagger_seq % 8) * 0.015
	_scan_timer = 0.0
	_los_timer = float((_stagger_seq + 3) % 8) * 0.04
	_repath_timer = float((_stagger_seq + 5) % 8) * 0.06


func _get_unit_speed() -> float:
	if kinetic_unit == null:
		return 170.0
	if kinetic_unit.has_method("get_effective_move_speed"):
		return float(kinetic_unit.call("get_effective_move_speed"))
	return float(kinetic_unit.call("get_move_speed"))


func _set_unit_run(enabled: bool) -> void:
	if kinetic_unit != null and kinetic_unit.has_method("set_run_mode"):
		if bool(kinetic_unit.get("is_running")) != enabled:
			kinetic_unit.call("set_run_mode", enabled)


func issue_move_order(world_target: Vector2, run_mode: bool = false) -> void:
	if current_state == AIState.STANDBY:
		return
	target_enemy = null
	_has_attack_move_goal = false
	target_position = world_target
	_forced_run_order = run_mode
	_set_unit_run(run_mode)
	_last_repath_target = Vector2.INF
	_set_state(AIState.MOVING)


func issue_attack_move_order(world_target: Vector2, run_mode: bool = false) -> void:
	if current_state == AIState.STANDBY:
		return
	target_enemy = null
	_attack_move_target = world_target
	_has_attack_move_goal = true
	target_position = world_target
	_forced_run_order = run_mode
	_set_unit_run(run_mode)
	_scan_timer = 0.0
	_last_repath_target = Vector2.INF
	_set_state(AIState.ATTACK_MOVING)


func issue_attack_order(enemy: Variant) -> void:
	if current_state == AIState.STANDBY or not is_instance_valid(enemy) or not (enemy is Node2D):
		return
	target_enemy = enemy as Node2D
	_los_timer = 0.0
	_has_attack_move_goal = false
	_forced_run_order = false
	path_points.clear()
	path_index = 0
	_last_repath_target = Vector2.INF
	_set_state(AIState.ENGAGING)


func issue_stop_order() -> void:
	if current_state == AIState.STANDBY:
		return
	target_enemy = null
	_has_attack_move_goal = false
	_forced_run_order = false
	_set_unit_run(false)
	path_points.clear()
	path_index = 0
	_set_state(AIState.HOLD)
	if kinetic_unit != null:
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)


# --- الملاحة (A*) ---

func _get_nav_map() -> Node:
	if _nav_map != null and is_instance_valid(_nav_map):
		return _nav_map
	if kinetic_unit == null or not kinetic_unit.is_inside_tree():
		return null
	var tree: SceneTree = kinetic_unit.get_tree()
	if tree != null:
		_nav_map = tree.get_first_node_in_group("rts_nav_map")
	return _nav_map


## خط نظر مبسط على الخريطة: كل الخلايا على الخط المستقيم سالكة؟
func _has_line_of_sight(final_world: Vector2) -> bool:
	if kinetic_unit == null:
		return true
	var map: Node = _get_nav_map()
	if map == null or not map.has_method("world_to_cell") or not map.has_method("is_cell_walkable"):
		return true
	var a: Vector2i = map.call("world_to_cell", kinetic_unit.global_position)
	var b: Vector2i = map.call("world_to_cell", final_world)
	return _cells_on_line_free(map, a, b)


static func _cells_on_line_free(map: Node, a: Vector2i, b: Vector2i) -> bool:
	# Bresenham
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	var cx: int = a.x
	var cy: int = a.y
	var guard: int = 0
	while guard < 128:
		guard += 1
		if not bool(map.call("is_cell_walkable", Vector2i(cx, cy))):
			return false
		if cx == b.x and cy == b.y:
			return true
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			cx += sx
		if e2 <= dx:
			err += dx
			cy += sy
	return true
func _request_path(final_world: Vector2) -> void:
	if kinetic_unit == null:
		path_points.clear()
		path_index = 0
		_last_repath_target = final_world
		return
	var tree: SceneTree = kinetic_unit.get_tree()
	if tree != null:
		_refresh_frame_cache(tree)
		if _frame_repath_count >= MAX_REPATHS_PER_FRAME:
			_repath_timer = 0.12
			if path_points.is_empty():
				path_points.append(final_world)
				path_index = 0
			return
		_frame_repath_count += 1
	path_points.clear()
	path_index = 0
	_last_repath_target = final_world
	var map: Node = _get_nav_map()
	if map == null:
		return
	if not map.has_method("find_path_world"):
		return
	var pts: Variant = map.call("find_path_world", kinetic_unit.global_position, final_world)
	if pts is Array:
		for p: Variant in (pts as Array):
			if p is Vector2:
				path_points.append(p as Vector2)
	# لو فشل المسار تمامًا نتحرك مباشرة (الحالة السابقة) بدل التجمد
	if path_points.is_empty():
		path_points.append(final_world)
	# تجاهل نقطة البداية إن كانت قريبة جدًا
	if not path_points.is_empty() and kinetic_unit.global_position.distance_to(path_points[0]) < 18.0:
		path_index = mini(1, path_points.size() - 1)


## النقطة الحالية المستهدفة في المسار (أو null إن انتهى المسار).
func _current_waypoint() -> Variant:
	while path_index < path_points.size():
		var wp: Vector2 = path_points[path_index]
		if kinetic_unit.global_position.distance_to(wp) <= waypoint_tolerance:
			path_index += 1
			continue
		return wp
	return null


## يسير على المسار ويعيد true إن كان لا يزال يمشي.
func _follow_path(delta: float, final_target: Vector2) -> bool:
	if kinetic_unit == null:
		return false
	_repath_timer -= delta
	var need_repath: bool = path_points.is_empty() or path_index >= path_points.size()
	if _repath_timer <= 0.0 and _last_repath_target.distance_to(final_target) > 40.0:
		need_repath = true
	if need_repath:
		_repath_timer = repath_interval
		_request_path(final_target)
	var wp_var: Variant = _current_waypoint()
	if wp_var == null:
		# المسار انتهى — نتحرك مباشرة نحو الهدف النهائي (نقطة الوصول الفعلية)
		var to_final: Vector2 = final_target - kinetic_unit.global_position
		if to_final.length() <= arrival_tolerance:
			kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
			return false
		var spd_f: float = _get_unit_speed()
		kinetic_unit.call("set_move_intent", to_final.normalized() * spd_f, final_target, true)
		return true
	var wp: Vector2 = wp_var as Vector2
	var to_wp: Vector2 = wp - kinetic_unit.global_position
	var spd: float = _get_unit_speed()
	kinetic_unit.call("set_move_intent", to_wp.normalized() * spd, final_target, true)
	return true


## كشف التعليق: إن بقيت الوحدة بلا حركة أثناء محاولة المشي نعيد التخطيط،
## ثم نتخلى عن الأمر بعد عدة محاولات فاشلة (بدل التعليق الدائم).
func _update_stuck(delta: float, is_trying_to_move: bool) -> bool:
	if kinetic_unit == null:
		return false
	if not is_trying_to_move:
		_stuck_timer = 0.0
		_last_pos = kinetic_unit.global_position
		_force_repath_count = 0
		return false
	if _last_pos == Vector2.INF:
		_last_pos = kinetic_unit.global_position
		return false
	if kinetic_unit.global_position.distance_to(_last_pos) < stuck_distance:
		_stuck_timer += delta
		if _stuck_timer >= stuck_timeout:
			_stuck_timer = 0.0
			_force_repath_count += 1
			if _force_repath_count >= 2:
				path_points.clear()
				path_index = 0
				_force_repath_count = 0
				kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
				_set_state(AIState.IDLE)
				return true
			path_points.clear()
			path_index = 0
			_repath_timer = 0.0
	else:
		_stuck_timer = 0.0
		_last_pos = kinetic_unit.global_position
	return false


func _on_standby_changed(_unit: Node2D, is_standby: bool) -> void:
	if is_standby:
		target_enemy = null
		_has_attack_move_goal = false
		path_points.clear()
		path_index = 0
		_set_state(AIState.STANDBY)
	else:
		_set_state(AIState.IDLE)


func _set_state(next_state: int) -> void:
	if current_state == next_state:
		return
	current_state = next_state
	state_changed.emit(current_state)


func _resolve_my_faction() -> String:
	if kinetic_unit == null:
		return _cached_faction if not _cached_faction.is_empty() else "deus"
	if kinetic_unit is RTSCombatUnit:
		var cu := kinetic_unit as RTSCombatUnit
		if not cu.faction_id.is_empty():
			_cached_faction = cu.faction_id
			return _cached_faction
	if not _cached_faction.is_empty():
		var dyn_fid: Variant = kinetic_unit.get("faction_id")
		if dyn_fid != null and not str(dyn_fid).is_empty():
			_cached_faction = str(dyn_fid)
		return _cached_faction
	var my_faction: String = str(kinetic_unit.get("faction_id"))
	if my_faction.is_empty() and kinetic_unit.get("unit_data") != null:
		my_faction = str(kinetic_unit.get("unit_data").get("faction_id"))
	if my_faction.is_empty():
		my_faction = "deus"
	_cached_faction = my_faction
	return _cached_faction


func _find_nearest_enemy(max_range: float = -1.0) -> Node2D:
	if kinetic_unit == null:
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	_refresh_frame_cache(tree)
	var my_faction: String = _resolve_my_faction()
	var my_group: String = "faction_" + my_faction
	var best: Node2D = null
	var atk_r: float = (
		(kinetic_unit as RTSCombatUnit).attack_range
		if kinetic_unit is RTSCombatUnit
		else float(kinetic_unit.get("attack_range"))
	)
	var max_lim: float = max_range if max_range > 0.0 else maxf(vision_range, atk_r * 1.25)
	var max_lim_sq: float = max_lim * max_lim
	var best_score: float = INF
	var visited: Dictionary = {}
	var diplo: Node = _frame_diplo if (_frame_diplo != null and is_instance_valid(_frame_diplo)) else null
	var has_diplo: bool = diplo != null and diplo.has_method("are_hostile")
	var my_pos: Vector2 = kinetic_unit.global_position
	for enemy_group: String in ALL_FACTION_GROUPS:
		if enemy_group == my_group:
			continue
		var grp_fid: String = enemy_group.trim_prefix("faction_")
		if has_diplo and not bool(diplo.call("are_hostile", my_faction, grp_fid)):
			continue
		for n: Variant in _get_cached_group(tree, enemy_group):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			var u := n as Node2D
			if u == kinetic_unit:
				continue
			var uid: int = u.get_instance_id()
			if visited.has(uid):
				continue
			visited[uid] = true
			var d_sq: float = my_pos.distance_squared_to(u.global_position)
			if d_sq > max_lim_sq:
				continue
			var target_fid: String = ""
			var in_standby: bool = false
			var cloaked: bool = false
			var s_cur: float = 0.0
			var s_max: float = 0.0
			if u is RTSCombatUnit:
				var cu := u as RTSCombatUnit
				target_fid = cu.faction_id
				in_standby = cu.is_in_standby
				cloaked = cu.is_currently_cloaked()
				s_cur = cu.sync_level
				s_max = cu.max_sync
			else:
				target_fid = str(u.get("faction_id"))
				in_standby = bool(u.get("is_in_standby"))
				cloaked = u.has_method("is_currently_cloaked") and bool(u.call("is_currently_cloaked"))
				var sc_v: Variant = u.get("sync_level")
				var sm_v: Variant = u.get("max_sync")
				if sc_v != null and sm_v != null:
					s_cur = float(sc_v)
					s_max = float(sm_v)
			if target_fid == my_faction or in_standby or cloaked:
				continue
			if has_diplo and not bool(diplo.call("are_hostile", my_faction, target_fid)):
				continue
			var d: float = sqrt(d_sq)
			# أولوية تكتيكية للوحدات الضعيفة ضمن المدى لتركيز النيران
			var score: float = d
			if s_max > 1.0 and (s_cur / s_max) < 0.40 and d <= atk_r * 1.15:
				score -= 45.0
			if score < best_score:
				best_score = score
				best = u
	if best != null and (not target_buildings or my_pos.distance_squared_to(best.global_position) <= (atk_r * 0.95) * (atk_r * 0.95)):
		return best
	if target_buildings:
		var best_bld: Node2D = null
		var best_bld_score: float = INF
		var scan_bld_limit: float = max_range if max_range > 0.0 else 4200.0
		var scan_bld_sq: float = scan_bld_limit * scan_bld_limit
		for b: Variant in _get_cached_group(tree, "rts_buildings"):
			if not is_instance_valid(b) or not (b is Node2D):
				continue
			var b2d := b as Node2D
			var bd_sq: float = my_pos.distance_squared_to(b2d.global_position)
			if bd_sq > scan_bld_sq:
				continue
			var b_fid: String = str(b.get("faction_id"))
			if b_fid == my_faction:
				continue
			if has_diplo and not bool(diplo.call("are_hostile", my_faction, b_fid)):
				continue
			if float(b.get("sync_level")) <= 0.0:
				continue
			var bd: float = sqrt(bd_sq)
			var b_id: String = str(b.call("get_building_id")) if b.has_method("get_building_id") else ""
			var priority_bonus: float = 0.0 if (b_id == "deus_command_center" or b_id.ends_with("_hq")) else -140.0
			if bd + priority_bonus < best_bld_score:
				best_bld_score = bd + priority_bonus
				best_bld = b2d
		if best_bld != null:
			return best_bld
	return best


func _maybe_start_tactical_retreat(threat: Variant) -> bool:
	if kinetic_unit == null or not is_instance_valid(kinetic_unit):
		return false
	if not DIFFICULTY.is_ai_retreat_enabled() or _retreat_cooldown > 0.0:
		return false
	if kinetic_unit.has_method("is_player_owned") and bool(kinetic_unit.call("is_player_owned")):
		return false
	var fid_v: Variant = kinetic_unit.get("faction_id")
	if fid_v == null:
		return false
	if not kinetic_unit.has_method("is_player_owned") and str(fid_v) == "deus":
		return false
	var s_cur_v: Variant = kinetic_unit.get("sync_level")
	var s_max_v: Variant = kinetic_unit.get("max_sync")
	if s_cur_v == null or s_max_v == null or float(s_max_v) <= 1.0:
		return false
	var ratio: float = float(s_cur_v) / float(s_max_v)
	if ratio <= 0.0 or ratio > 0.28:
		return false
	var away_dir: Vector2 = Vector2(-1.0, -0.5).normalized()
	if is_instance_valid(threat) and threat is Node2D:
		var diff: Vector2 = kinetic_unit.global_position - (threat as Node2D).global_position
		if diff.length_squared() > 1.0:
			away_dir = diff.normalized()
	var dest: Vector2 = kinetic_unit.global_position + away_dir * 210.0
	var tree: SceneTree = kinetic_unit.get_tree()
	if tree != null:
		var map: Node = tree.get_first_node_in_group("rts_nav_map")
		if map != null and map.has_method("clamp_world_position"):
			dest = map.call("clamp_world_position", dest)
	_retreat_target = dest
	_retreat_timer = 2.4
	_retreat_cooldown = 14.0
	path_points.clear()
	path_index = 0
	_set_unit_run(true)
	_set_state(AIState.RETREATING)
	return true


func _is_target_invalid(enemy: Variant) -> bool:
	if not is_instance_valid(enemy) or not (enemy is Node2D):
		return true
	var enemy_node: Node2D = enemy as Node2D
	if enemy_node is RTSCombatUnit:
		var cu := enemy_node as RTSCombatUnit
		if cu.is_in_standby or cu.is_currently_cloaked():
			return true
		var my_f: String = _resolve_my_faction()
		if cu.faction_id == my_f:
			return true
		return not _are_factions_hostile_cached(my_f, cu.faction_id)
	if bool(enemy_node.get("is_in_standby")):
		return true
	var tf: Variant = enemy_node.get("faction_id")
	var my_f_fb: String = _resolve_my_faction()
	if tf != null:
		var tf_s: String = str(tf)
		if tf_s == my_f_fb or not _are_factions_hostile_cached(my_f_fb, tf_s):
			return true
	return enemy_node.has_method("is_currently_cloaked") and bool(enemy_node.call("is_currently_cloaked"))


func _are_factions_hostile_cached(fac_a: String, fac_b: String) -> bool:
	var a: String = fac_a.to_lower()
	var b: String = fac_b.to_lower()
	if a.is_empty() or b.is_empty() or a == b:
		return false
	var tree: SceneTree = get_tree()
	if tree != null:
		_refresh_frame_cache(tree)
		if _frame_diplo != null and is_instance_valid(_frame_diplo) and _frame_diplo.has_method("are_hostile"):
			return bool(_frame_diplo.call("are_hostile", a, b))
	return true


func _physics_process(delta: float) -> void:
	if kinetic_unit == null or not is_instance_valid(kinetic_unit):
		return
	if current_state == AIState.STANDBY:
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
		return
	if kinetic_unit.has_method("is_emp_disabled") and bool(kinetic_unit.call("is_emp_disabled")):
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
		return

	_fire_timer = maxf(0.0, _fire_timer - delta)
	_retreat_cooldown = maxf(0.0, _retreat_cooldown - delta)
	_scan_timer -= delta
	var atk_range: float = (
		(kinetic_unit as RTSCombatUnit).attack_range
		if kinetic_unit is RTSCombatUnit
		else float(kinetic_unit.get("attack_range"))
	)

	match current_state:
		AIState.RETREATING:
			_step_retreating(delta)
		AIState.ATTACK_MOVING:
			_step_attack_moving(delta)
		AIState.IDLE:
			_step_idle()
		AIState.HOLD:
			_step_hold(atk_range)
		AIState.MOVING:
			_step_moving(delta, atk_range)
		AIState.ENGAGING:
			_step_engaging(delta, atk_range)
		_:
			kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)


func _step_retreating(delta: float) -> void:
	_retreat_timer -= delta
	_set_unit_run(true)
	var r_dist: float = kinetic_unit.global_position.distance_to(_retreat_target)
	if _retreat_timer <= 0.0 or r_dist <= 28.0:
		_set_unit_run(false)
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
		_set_state(AIState.ATTACK_MOVING if _has_attack_move_goal else AIState.IDLE)
	else:
		_follow_path(delta, _retreat_target)


func _step_attack_moving(delta: float) -> void:
	if _scan_timer <= 0.0:
		_scan_timer = 0.22 + _stagger_offset
		var spotted_am: Node2D = _find_nearest_enemy()
		if spotted_am != null:
			target_enemy = spotted_am
			_los_timer = 0.0
			_set_state(AIState.ENGAGING)
			return
	var dist_am: float = kinetic_unit.global_position.distance_to(_attack_move_target)
	if dist_am <= arrival_tolerance:
		_has_attack_move_goal = false
		_forced_run_order = false
		_set_unit_run(false)
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
		path_points.clear()
		path_index = 0
		_set_state(AIState.IDLE)
		return
	if _forced_run_order or dist_am > 260.0:
		_set_unit_run(true)
	elif dist_am < 110.0:
		_set_unit_run(false)
	if _update_stuck(delta, true):
		return
	_follow_path(delta, _attack_move_target)


func _step_idle() -> void:
	_set_unit_run(false)
	if _scan_timer <= 0.0:
		_scan_timer = 0.25 + _stagger_offset
		var spotted: Node2D = _find_nearest_enemy()
		if spotted != null:
			target_enemy = spotted
			_los_timer = 0.0
			_set_state(AIState.ENGAGING)


func _step_hold(atk_range: float) -> void:
	_set_unit_run(false)
	kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
	var invalid_hold: bool = _is_target_invalid(target_enemy)
	if _scan_timer <= 0.0 or invalid_hold:
		_scan_timer = 0.22 + _stagger_offset
		target_enemy = _find_nearest_enemy(atk_range)
	if target_enemy != null and is_instance_valid(target_enemy):
		var dist_hold: float = kinetic_unit.global_position.distance_to(target_enemy.global_position)
		if dist_hold <= atk_range:
			if _fire_timer <= 0.0:
				kinetic_unit.call("fire_pulse_at", target_enemy)
				_fire_timer = float(kinetic_unit.get("attack_cooldown"))
		else:
			target_enemy = null


func _step_moving(delta: float, atk_range: float) -> void:
	# دفاع وهجوم تلقائي أثناء التقدم بمجرد دخول عدو ضمن مدى السلاح
	if _scan_timer <= 0.0:
		_scan_timer = 0.25 + _stagger_offset
		var enemy_in_range: Node2D = _find_nearest_enemy(atk_range)
		if enemy_in_range != null and _fire_timer <= 0.0:
			kinetic_unit.call("fire_pulse_at", enemy_in_range)
			_fire_timer = float(kinetic_unit.get("attack_cooldown"))
	var dist: float = kinetic_unit.global_position.distance_to(target_position)
	if dist <= arrival_tolerance:
		_forced_run_order = false
		_set_unit_run(false)
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
		path_points.clear()
		path_index = 0
		_set_state(AIState.IDLE)
		return
	if _forced_run_order or dist > 260.0:
		_set_unit_run(true)
	elif dist < 110.0:
		_set_unit_run(false)
	if _update_stuck(delta, true):
		return
	_follow_path(delta, target_position)


func _step_engaging(delta: float, atk_range: float) -> void:
	if _is_target_invalid(target_enemy):
		target_enemy = _find_nearest_enemy()
		if target_enemy == null:
			if _has_attack_move_goal:
				_set_state(AIState.ATTACK_MOVING)
				return
			_set_unit_run(false)
			kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
			_set_state(AIState.IDLE)
			return

	if _maybe_start_tactical_retreat(target_enemy):
		return

	var to_enemy: Vector2 = target_enemy.global_position - kinetic_unit.global_position
	var dist_e: float = to_enemy.length()
	if dist_e > atk_range:
		_set_unit_run(true)
		if _update_stuck(delta, true):
			return
		_los_timer -= delta
		if _los_timer <= 0.0:
			_los_timer = 0.35
			_los_cached = _has_line_of_sight(target_enemy.global_position)
		# ملاحقة ذكية: إن كان المسار المستقيم خاليًا نمشي مباشرة، وإلا نتّبع مسارًا حول العوائق
		if _los_cached:
			var spd: float = _get_unit_speed()
			kinetic_unit.call("set_move_intent", to_enemy.normalized() * spd, target_enemy.global_position, true)
		else:
			_follow_path(delta, target_enemy.global_position)
		return

	_set_unit_run(false)
	_update_stuck(delta, false)
	path_points.clear()
	path_index = 0
	kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
	if _fire_timer <= 0.0:
		kinetic_unit.call("fire_pulse_at", target_enemy)
		_fire_timer = float(kinetic_unit.get("attack_cooldown"))
