class_name RTSSelectionManager
extends Node2D

## مدير التحديد وأوامر الحركة ومجموعات الوحدات (RTS Phase 2).
## - نقر يسار / سحب مربع: تحديد فردي أو جماعي (+ Shift للإضافة)
## - نقر يمين: إصدار أمر حركة بتشكيل منتظم (Formation)
## - Ctrl + 1..5: حفظ مجموعة وحدات | 1..5: استدعاء المجموعة
## - X أو H: إيقاف فوري للوحدات المحددة (Hold Position)

signal selection_updated(selected_units: Array[Node2D])
signal control_groups_updated(groups_summary: Dictionary)
signal move_order_issued(world_target: Vector2, unit_count: int)
signal attack_move_order_issued(world_target: Vector2, unit_count: int)
signal attack_move_mode_changed(active: bool)
signal attack_order_issued(enemy: Node2D, unit_count: int)
signal stop_order_issued(unit_count: int)
signal touch_order_mode_changed(mode: String)

const ISO_GRID := preload("res://scripts/core/iso_grid.gd")
const THEATER_DIPLO := preload("res://scripts/core/rts_theater_diplomacy.gd")
const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")

const DRAG_THRESHOLD: float = 8.0

var iso_map: Node2D = null
var units_container: Node2D = null
var player_faction_id: String = "deus"

var selected_units: Array[Node2D] = []
var control_groups: Dictionary = {} # int (1..5) -> Array[Node2D]

var _is_dragging: bool = false
var _drag_start_world: Vector2 = Vector2.ZERO
var _drag_current_world: Vector2 = Vector2.ZERO
var _move_marker_pos: Vector2 = Vector2.ZERO
var _move_marker_timer: float = 0.0
var _move_marker_is_run: bool = false
var _move_marker_is_attack_move: bool = false
var attack_move_mode: bool = false
var touch_order_mode: String = "smart"
var _last_right_click_ms: int = 0
var _last_right_click_pos: Vector2 = Vector2.ZERO
var _last_tap_order_ms: int = 0
var _last_tap_order_pos: Vector2 = Vector2.ZERO
var _active_touch_ids: Dictionary = {}


func _ready() -> void:
	z_index = 25


func _process(delta: float) -> void:
	if _move_marker_timer > 0.0:
		_move_marker_timer = maxf(0.0, _move_marker_timer - delta)
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_active_touch_ids[st.index] = true
			if _active_touch_ids.size() >= 2 and _is_dragging:
				_is_dragging = false
				queue_redraw()
		else:
			_active_touch_ids.erase(st.index)
		return
	if _active_touch_ids.size() >= 2 and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if attack_move_mode and not selected_units.is_empty():
					issue_attack_move_to(get_global_mouse_position())
					var vp: Viewport = get_viewport()
					if vp != null:
						vp.set_input_as_handled()
					return
				_is_dragging = true
				_drag_start_world = get_global_mouse_position()
				_drag_current_world = _drag_start_world
				queue_redraw()
			elif _is_dragging:
				_is_dragging = false
				_drag_current_world = get_global_mouse_position()
				_finish_left_selection(mb.shift_pressed)
				queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if attack_move_mode:
				set_attack_move_mode(false)
			var target_world: Vector2 = get_global_mouse_position()
			var now_ms: int = Time.get_ticks_msec()
			var is_double_click: bool = (now_ms - _last_right_click_ms) <= 380 and target_world.distance_to(_last_right_click_pos) <= 48.0
			_last_right_click_ms = now_ms
			_last_right_click_pos = target_world
			var enemy: Node2D = find_enemy_at(target_world)
			if enemy != null:
				issue_attack_order(enemy)
			else:
				issue_move_to(target_world, is_double_click)
	elif event is InputEventMouseMotion and _is_dragging:
		_drag_current_world = get_global_mouse_position()
		queue_redraw()
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			var group_idx: int = _keycode_to_group(key.keycode)
			if group_idx > 0:
				if key.ctrl_pressed:
					assign_control_group(group_idx)
				else:
					select_control_group(group_idx)
			elif key.keycode == KEY_A and not key.ctrl_pressed and not selected_units.is_empty():
				set_attack_move_mode(not attack_move_mode)
			elif key.keycode == KEY_ESCAPE and attack_move_mode:
				set_attack_move_mode(false)
				var vp_esc: Viewport = get_viewport()
				if vp_esc != null:
					vp_esc.set_input_as_handled()
			elif key.keycode == KEY_X or key.keycode == KEY_H:
				issue_stop()
			elif key.keycode == KEY_R:
				toggle_run_mode()


func _keycode_to_group(code: Key) -> int:
	match code:
		KEY_1: return 1
		KEY_2: return 2
		KEY_3: return 3
		KEY_4: return 4
		KEY_5: return 5
	return 0


func _get_all_units() -> Array[Node2D]:
	var result: Array[Node2D] = []
	if units_container != null:
		for child: Node in units_container.get_children():
			if child is Node2D and child.is_in_group("rts_units"):
				result.append(child as Node2D)
	else:
		var tree: SceneTree = get_tree()
		if tree != null:
			for n: Node in tree.get_nodes_in_group("rts_units"):
				if n is Node2D:
					result.append(n as Node2D)
	return result


func set_touch_order_mode(mode: String) -> void:
	var clean: String = mode.to_lower().strip_edges()
	if clean != "smart" and clean != "select" and clean != "move":
		clean = "smart"
	if touch_order_mode == clean:
		return
	touch_order_mode = clean
	touch_order_mode_changed.emit(touch_order_mode)


func select_all_player_units() -> int:
	var owned: Array[Node2D] = []
	for u: Node2D in _get_all_units():
		if not is_instance_valid(u):
			continue
		if u.has_method("is_player_owned"):
			if not bool(u.call("is_player_owned")):
				continue
		elif u.get("faction_id") != null and str(u.get("faction_id")) != player_faction_id:
			continue
		owned.append(u)
	select_units(owned)
	return selected_units.size()


func _finish_left_selection(additive: bool) -> void:
	var all_units: Array[Node2D] = _get_all_units()
	var drag_dist: float = _drag_start_world.distance_to(_drag_current_world)
	var new_selection: Array[Node2D] = []
	var touch_pad: float = PLATFORM.get_touch_selection_padding()
	var touch_mode_active: bool = PLATFORM.is_mobile() or PLATFORM.is_touch_ui_enabled()

	if additive:
		for u: Node2D in selected_units:
			if is_instance_valid(u):
				new_selection.append(u)

	if drag_dist < DRAG_THRESHOLD:
		# تحديد نقرة واحدة لأقرب وحدة داخل نطاق التحديد
		var clicked_unit: Node2D = null
		var best_dist: float = INF
		for u: Node2D in all_units:
			var r: float = float(u.call("get_selection_radius")) if u.has_method("get_selection_radius") else 24.0
			var d: float = u.global_position.distance_to(_drag_current_world)
			if d <= r + 8.0 + touch_pad and d < best_dist:
				best_dist = d
				clicked_unit = u
		if touch_mode_active and not selected_units.is_empty():
			if touch_order_mode == "move":
				var enemy_m: Node2D = find_enemy_at(_drag_current_world)
				if enemy_m != null:
					issue_attack_order(enemy_m)
					return
				var now_m: int = Time.get_ticks_msec()
				var is_dbl_m: bool = (now_m - _last_tap_order_ms) <= 380 and _drag_current_world.distance_to(_last_tap_order_pos) <= 64.0
				_last_tap_order_ms = now_m
				_last_tap_order_pos = _drag_current_world
				issue_move_to(_drag_current_world, is_dbl_m)
				return
			if touch_order_mode == "smart" and clicked_unit == null:
				var enemy_s: Node2D = find_enemy_at(_drag_current_world)
				if enemy_s != null:
					issue_attack_order(enemy_s)
					return
				var now_s: int = Time.get_ticks_msec()
				var is_dbl_s: bool = (now_s - _last_tap_order_ms) <= 380 and _drag_current_world.distance_to(_last_tap_order_pos) <= 64.0
				_last_tap_order_ms = now_s
				_last_tap_order_pos = _drag_current_world
				issue_move_to(_drag_current_world, is_dbl_s)
				return
		if clicked_unit != null:
			if additive and clicked_unit in new_selection:
				new_selection.erase(clicked_unit)
			elif not (clicked_unit in new_selection):
				new_selection.append(clicked_unit)
	else:
		var box := Rect2(_drag_start_world, _drag_current_world - _drag_start_world).abs()
		for u: Node2D in all_units:
			if box.has_point(u.global_position) and not (u in new_selection):
				new_selection.append(u)

	select_units(new_selection)


func select_units(units: Array[Node2D]) -> void:
	for old_u: Node2D in selected_units:
		if is_instance_valid(old_u) and old_u.has_method("set_selected"):
			old_u.call("set_selected", false)

	selected_units.clear()
	for u: Node2D in units:
		if not is_instance_valid(u):
			continue
		# الوحدات المعادية أو غير المملوكة للاعب لا يمكن تحديدها أو إعطاؤها أوامر
		if u.has_method("is_player_owned"):
			if not bool(u.call("is_player_owned")):
				continue
		elif u.get("faction_id") != null and str(u.get("faction_id")) != player_faction_id:
			continue
		if not (u in selected_units):
			selected_units.append(u)
			if u.has_method("set_selected"):
				u.call("set_selected", true)

	selection_updated.emit(selected_units)


func assign_control_group(group_id: int) -> bool:
	if group_id < 1 or group_id > 5 or selected_units.is_empty():
		return false
	var group_list: Array[Node2D] = []
	for u: Node2D in selected_units:
		if is_instance_valid(u):
			group_list.append(u)
			u.set("control_group_id", group_id)
	control_groups[group_id] = group_list
	control_groups_updated.emit(get_control_groups_summary())
	return true


func select_control_group(group_id: int) -> Array[Node2D]:
	if not control_groups.has(group_id):
		return []
	var valid_units: Array[Node2D] = []
	var stored: Array = control_groups[group_id] as Array
	for item in stored:
		# typeof() قبل `is Node2D` — المراجع المحرَّرة في مجموعة التحكم ترمي خطأً عند استخدام `is`
		if typeof(item) != TYPE_OBJECT or not is_instance_valid(item) or not (item is Node2D):
			continue
		valid_units.append(item as Node2D)
	control_groups[group_id] = valid_units
	if not valid_units.is_empty():
		select_units(valid_units)
	return valid_units


func get_control_groups_summary() -> Dictionary:
	var summary: Dictionary = {}
	for gid: int in range(1, 6):
		var count: int = 0
		if control_groups.has(gid):
			var arr: Array = control_groups[gid] as Array
			for item in arr:
				if is_instance_valid(item):
					count += 1
		summary[gid] = count
	return summary


func _get_unit_brain(unit: Node2D) -> Node:
	if unit == null or not is_instance_valid(unit):
		return null
	var brain: Node = unit.get_node_or_null("RTSAvatarBrain")
	if brain != null:
		return brain
	brain = unit.get_node_or_null("RTSCombatBrain")
	if brain != null:
		return brain
	for child: Node in unit.get_children():
		if child.has_method("issue_move_order"):
			return child
	return null


func issue_move_to(world_target: Vector2, force_run: bool = false) -> int:
	var active: Array[Node2D] = []
	for u: Node2D in selected_units:
		if is_instance_valid(u):
			active.append(u)
	if active.is_empty():
		return 0

	var clamped_center: Vector2 = world_target
	if iso_map != null and iso_map.has_method("clamp_world_position"):
		clamped_center = iso_map.call("clamp_world_position", world_target)

	var offsets: Array[Vector2] = ISO_GRID.compute_formation_offsets(active.size(), 54.0)
	for i: int in range(active.size()):
		var unit: Node2D = active[i]
		var dest: Vector2 = clamped_center + offsets[i]
		if iso_map != null and iso_map.has_method("clamp_world_position"):
			dest = iso_map.call("clamp_world_position", dest)
		var brain: Node = _get_unit_brain(unit)
		if brain != null and brain.has_method("issue_move_order"):
			brain.call("issue_move_order", dest)
			if brain.get("_forced_run_order") != null:
				brain.set("_forced_run_order", force_run)
		if unit.has_method("set_run_mode"):
			unit.call("set_run_mode", force_run)

	_move_marker_pos = clamped_center
	_move_marker_timer = 0.75
	_move_marker_is_run = force_run
	_move_marker_is_attack_move = false
	queue_redraw()
	move_order_issued.emit(clamped_center, active.size())
	return active.size()


func set_attack_move_mode(enabled: bool) -> void:
	var next_mode: bool = enabled and not selected_units.is_empty()
	if attack_move_mode == next_mode:
		return
	attack_move_mode = next_mode
	attack_move_mode_changed.emit(attack_move_mode)


func issue_attack_move_to(world_target: Vector2, force_run: bool = false) -> int:
	var active: Array[Node2D] = []
	for u: Node2D in selected_units:
		if is_instance_valid(u):
			active.append(u)
	if active.is_empty():
		set_attack_move_mode(false)
		return 0

	var clamped_center: Vector2 = world_target
	if iso_map != null and iso_map.has_method("clamp_world_position"):
		clamped_center = iso_map.call("clamp_world_position", world_target)

	var offsets: Array[Vector2] = ISO_GRID.compute_formation_offsets(active.size(), 54.0)
	for i: int in range(active.size()):
		var unit: Node2D = active[i]
		var dest: Vector2 = clamped_center + offsets[i]
		if iso_map != null and iso_map.has_method("clamp_world_position"):
			dest = iso_map.call("clamp_world_position", dest)
		var brain: Node = _get_unit_brain(unit)
		if brain != null and brain.has_method("issue_attack_move_order"):
			brain.call("issue_attack_move_order", dest, force_run)
		elif brain != null and brain.has_method("issue_move_order"):
			brain.call("issue_move_order", dest)
		if unit.has_method("set_run_mode"):
			unit.call("set_run_mode", force_run)

	_move_marker_pos = clamped_center
	_move_marker_timer = 0.80
	_move_marker_is_run = force_run
	_move_marker_is_attack_move = true
	set_attack_move_mode(false)
	queue_redraw()
	attack_move_order_issued.emit(clamped_center, active.size())
	return active.size()


func toggle_run_mode() -> bool:
	var any_running: bool = false
	for u: Node2D in selected_units:
		if is_instance_valid(u) and bool(u.get("is_running")):
			any_running = true
			break
	var next_run: bool = not any_running
	for u: Node2D in selected_units:
		if not is_instance_valid(u):
			continue
		if u.has_method("set_run_mode"):
			u.call("set_run_mode", next_run)
		var brain: Node = _get_unit_brain(u)
		if brain != null and brain.get("_forced_run_order") != null:
			brain.set("_forced_run_order", next_run)
	return next_run


## أمر هجوم صريح: كل الوحدات المحددة تستهدف العدو المطلوب
func issue_attack_order(enemy: Node2D) -> int:
	if enemy == null or not is_instance_valid(enemy):
		return 0
	var count: int = 0
	for u: Node2D in selected_units:
		if is_instance_valid(u):
			var brain: Node = _get_unit_brain(u)
			if brain != null and brain.has_method("issue_attack_order"):
				brain.call("issue_attack_order", enemy)
				count += 1
	if count > 0:
		_move_marker_pos = enemy.global_position
		_move_marker_timer = 0.75
		queue_redraw()
		attack_order_issued.emit(enemy, count)
	return count


## يبحث عن أول عدو (مملوك لفصيل آخر) تحت موضع عالمي محدد
func find_enemy_at(world_pos: Vector2, radius: float = 30.0) -> Node2D:
	if units_container == null:
		return null
	var touch_pad: float = PLATFORM.get_touch_selection_padding()
	var eff_radius: float = radius + touch_pad
	var best: Node2D = null
	var best_d: float = eff_radius
	for child: Node in units_container.get_children():
		if not (child is Node2D) or not is_instance_valid(child):
			continue
		var n2d := child as Node2D
		var f: Variant = n2d.get("faction_id")
		if f == null or str(f) == player_faction_id:
			continue
		if not THEATER_DIPLO.are_factions_hostile_in_tree(get_tree(), player_faction_id, str(f)):
			continue
		if n2d.has_method("is_player_owned") and bool(n2d.call("is_player_owned")):
			continue
		var r: float = float(n2d.call("get_selection_radius")) if n2d.has_method("get_selection_radius") else 24.0
		var d: float = n2d.global_position.distance_to(world_pos)
		if d <= maxf(r + touch_pad, eff_radius) and d < best_d:
			best_d = d
			best = n2d
	return best


func issue_stop() -> void:
	var stopped_count: int = 0
	for u: Node2D in selected_units:
		if is_instance_valid(u):
			var brain: Node = _get_unit_brain(u)
			if brain != null and brain.has_method("issue_stop_order"):
				brain.call("issue_stop_order")
				stopped_count += 1
	if stopped_count > 0:
		stop_order_issued.emit(stopped_count)


func _draw() -> void:
	if _is_dragging:
		var box := Rect2(_drag_start_world, _drag_current_world - _drag_start_world).abs()
		if box.size.length() >= DRAG_THRESHOLD:
			draw_rect(box, Color(0.0, 0.83, 1.0, 0.16), true)
			draw_rect(box, Color("#00F0FF"), false, 2.0)

	if _move_marker_timer > 0.0:
		var t: float = _move_marker_timer / 0.75
		var r: float = lerpf(28.0, 10.0, t)
		var col := Color(0.98, 0.75, 0.14, t) if _move_marker_is_run else Color(0.0, 1.0, 0.64, t)
		if _move_marker_is_attack_move:
			col = Color(0.98, 0.45, 0.09, clampf(t, 0.0, 1.0))
		draw_set_transform(_move_marker_pos, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, col, 2.5)
		if _move_marker_is_run or _move_marker_is_attack_move:
			draw_arc(Vector2.ZERO, r * 1.45, 0.0, TAU, 28, Color(col.r, col.g, col.b, clampf(t, 0.0, 1.0) * 0.65), 1.6)
		if _move_marker_is_attack_move:
			draw_line(Vector2(-16.0, 0.0), Vector2(16.0, 0.0), col, 1.8)
			draw_line(Vector2(0.0, -16.0), Vector2(0.0, 16.0), col, 1.8)
		draw_circle(Vector2.ZERO, 4.0, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
