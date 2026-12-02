class_name RTSCombatBrain
extends Node

## عقل الذكاء الاصطناعي القتالي للوحدات (مفصول تمامًا عن RTSCombatUnit).
## يدير حالات IDLE, MOVING, ENGAGING, HOLD, STANDBY واكتشاف الأعداء والاشتباك.

signal state_changed(new_state: int)

enum AIState {
	IDLE,
	MOVING,
	ENGAGING,
	HOLD,
	STANDBY,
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


func _ready() -> void:
	if kinetic_unit == null and get_parent() is CharacterBody2D:
		kinetic_unit = get_parent() as CharacterBody2D
	if kinetic_unit != null and kinetic_unit.has_signal("standby_changed"):
		kinetic_unit.connect("standby_changed", _on_standby_changed)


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
	target_position = world_target
	_forced_run_order = run_mode
	_set_unit_run(run_mode)
	_last_repath_target = Vector2.INF
	_set_state(AIState.MOVING)


func issue_attack_order(enemy: Node2D) -> void:
	if current_state == AIState.STANDBY or enemy == null:
		return
	target_enemy = enemy
	_forced_run_order = false
	path_points.clear()
	path_index = 0
	_last_repath_target = Vector2.INF
	_set_state(AIState.ENGAGING)


func issue_stop_order() -> void:
	if current_state == AIState.STANDBY:
		return
	target_enemy = null
	_forced_run_order = false
	_set_unit_run(false)
	path_points.clear()
	path_index = 0
	_set_state(AIState.HOLD)
	if kinetic_unit != null:
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)


# --- الملاحة (A*) ---

## خط نظر مبسط على الخريطة: كل الخلايا على الخط المستقيم سالكة؟
func _has_line_of_sight(final_world: Vector2) -> bool:
	if kinetic_unit == null:
		return true
	var map: Node = kinetic_unit.get_tree().get_first_node_in_group("rts_nav_map")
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
	path_points.clear()
	path_index = 0
	_last_repath_target = final_world
	if kinetic_unit == null:
		return
	var map: Node = kinetic_unit.get_tree().get_first_node_in_group("rts_nav_map")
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


func _find_nearest_enemy(max_range: float = -1.0) -> Node2D:
	if kinetic_unit == null:
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var my_faction: String = str(kinetic_unit.get("faction_id"))
	if my_faction.is_empty() and kinetic_unit.get("unit_data") != null:
		my_faction = str(kinetic_unit.get("unit_data").get("faction_id"))
	if my_faction.is_empty():
		my_faction = "deus"
	var enemy_group: String = "faction_ares" if my_faction == "deus" else "faction_deus"
	var best: Node2D = null
	var atk_r: float = float(kinetic_unit.get("attack_range"))
	var best_d: float = max_range if max_range > 0.0 else maxf(vision_range, atk_r * 1.25)
	for n: Node in tree.get_nodes_in_group(enemy_group):
		if n is Node2D and is_instance_valid(n) and (n as Node2D) != kinetic_unit:
			if bool(n.get("is_in_standby")):
				continue
			var d: float = kinetic_unit.global_position.distance_to((n as Node2D).global_position)
			if d <= best_d:
				best_d = d
				best = n as Node2D
	if best != null and (not target_buildings or kinetic_unit.global_position.distance_to(best.global_position) <= atk_r * 0.95):
		return best
	if target_buildings:
		var best_bld: Node2D = null
		var best_bld_score: float = INF
		var scan_bld_limit: float = max_range if max_range > 0.0 else 4200.0
		for b: Node in tree.get_nodes_in_group("rts_buildings"):
			if not (b is Node2D) or not is_instance_valid(b):
				continue
			if str(b.get("faction_id")) == my_faction:
				continue
			if float(b.get("sync_level")) <= 0.0:
				continue
			var bd: float = kinetic_unit.global_position.distance_to((b as Node2D).global_position)
			if bd > scan_bld_limit:
				continue
			var b_id: String = str(b.call("get_building_id")) if b.has_method("get_building_id") else ""
			var priority_bonus: float = 0.0 if (b_id == "deus_command_center" or b_id == "gaia_hq") else -140.0
			if bd + priority_bonus < best_bld_score:
				best_bld_score = bd + priority_bonus
				best_bld = b as Node2D
		if best_bld != null:
			return best_bld
	return best


func _physics_process(delta: float) -> void:
	if kinetic_unit == null or not is_instance_valid(kinetic_unit):
		return
	if current_state == AIState.STANDBY:
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
		return

	_fire_timer = maxf(0.0, _fire_timer - delta)
	_scan_timer -= delta
	var atk_range: float = float(kinetic_unit.get("attack_range"))

	# مسح تلقائي للأعداء عند الخمول أو الثبات (الدفاع التلقائي ضمن مدى السلاح)
	if current_state == AIState.IDLE:
		_set_unit_run(false)
		if _scan_timer <= 0.0:
			_scan_timer = 0.25
			var spotted: Node2D = _find_nearest_enemy()
			if spotted != null:
				target_enemy = spotted
				_set_state(AIState.ENGAGING)

	if current_state == AIState.HOLD:
		_set_unit_run(false)
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
		if _scan_timer <= 0.0 or target_enemy == null or not is_instance_valid(target_enemy) or bool(target_enemy.get("is_in_standby")):
			_scan_timer = 0.20
			target_enemy = _find_nearest_enemy(atk_range)
		if target_enemy != null and is_instance_valid(target_enemy):
			var dist_hold: float = kinetic_unit.global_position.distance_to(target_enemy.global_position)
			if dist_hold <= atk_range:
				if _fire_timer <= 0.0:
					kinetic_unit.call("fire_pulse_at", target_enemy)
					_fire_timer = float(kinetic_unit.get("attack_cooldown"))
			else:
				target_enemy = null
		return

	if current_state == AIState.MOVING:
		# دفاع وهجوم تلقائي أثناء التقدم بمجرد دخول عدو ضمن مدى السلاح
		if _scan_timer <= 0.0:
			_scan_timer = 0.25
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
		else:
			if _forced_run_order:
				_set_unit_run(true)
			elif dist > 260.0:
				_set_unit_run(true)
			elif dist < 110.0:
				_set_unit_run(false)
			if _update_stuck(delta, true):
				return
			_follow_path(delta, target_position)
		return

	if current_state == AIState.ENGAGING:
		if target_enemy == null or not is_instance_valid(target_enemy) or bool(target_enemy.get("is_in_standby")):
			target_enemy = _find_nearest_enemy()
			if target_enemy == null:
				_set_unit_run(false)
				kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
				_set_state(AIState.IDLE)
				return

		var to_enemy: Vector2 = target_enemy.global_position - kinetic_unit.global_position
		var dist_e: float = to_enemy.length()
		if dist_e > atk_range:
			_set_unit_run(true)
			if _update_stuck(delta, true):
				return
			# ملاحقة ذكية: إن كان المسار المستقيم خاليًا نمشي مباشرة، وإلا نتّبع مسارًا حول العوائق
			if _has_line_of_sight(target_enemy.global_position):
				var spd: float = _get_unit_speed()
				kinetic_unit.call("set_move_intent", to_enemy.normalized() * spd, target_enemy.global_position, true)
			else:
				_follow_path(delta, target_enemy.global_position)
		else:
			_set_unit_run(false)
			_update_stuck(delta, false)
			path_points.clear()
			path_index = 0
			kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
			if _fire_timer <= 0.0:
				kinetic_unit.call("fire_pulse_at", target_enemy)
				_fire_timer = float(kinetic_unit.get("attack_cooldown"))
		return

	kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
