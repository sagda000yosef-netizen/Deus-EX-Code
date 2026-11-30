class_name RTSRadarSystem
extends Control

## نظام الرادار المصغّر (HUD Mini-Radar):
## يعرض الخريطة، ضباب الحرب، وحدات DEUS، الأعداء المكشوفين بالرادار، نبضات المحطات، والتشويش الإلكتروني.

signal radar_focus_requested(world_pos: Vector2)
signal radar_move_order_requested(world_pos: Vector2)

const FOG_SCRIPT := preload("res://scripts/managers/rts_fog_of_war.gd")

var iso_map: Node2D = null
var fog_of_war: Node2D = null
var units_layer: Node2D = null
var relays: Array[Node2D] = []
var jammers: Array[Node2D] = []

var _sweep_angle: float = 0.0
var _ping_pulse: float = 0.0
var _detected_enemy_count: int = 0


func _ready() -> void:
	custom_minimum_size = Vector2(152.0, 152.0)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if iso_map == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			var world_pos: Vector2 = _radar_to_world(mb.position)
			if mb.button_index == MOUSE_BUTTON_LEFT:
				radar_focus_requested.emit(world_pos)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				radar_move_order_requested.emit(world_pos)
				accept_event()


func _radar_to_world(local_pos: Vector2) -> Vector2:
	var map_size: Vector2i = iso_map.get("map_size")
	var pad: float = 8.0
	var inner: Vector2 = size - Vector2(pad * 2.0, pad * 2.0)
	var nx: float = clampf((local_pos.x - pad) / maxf(inner.x, 1.0), 0.0, 0.999)
	var ny: float = clampf((local_pos.y - pad) / maxf(inner.y, 1.0), 0.0, 0.999)
	var cell := Vector2i(int(nx * float(map_size.x)), int(ny * float(map_size.y)))
	return iso_map.call("cell_to_world", cell)


func get_detected_enemy_count() -> int:
	return _detected_enemy_count


func _process(delta: float) -> void:
	_sweep_angle = fmod(_sweep_angle + delta * 1.9, TAU)
	_ping_pulse = fmod(_ping_pulse + delta * 2.4, 1.0)
	queue_redraw()


func _cell_to_radar(cell: Vector2i, map_size: Vector2i) -> Vector2:
	var pad: float = 10.0
	var inner: Vector2 = size - Vector2(pad * 2.0, pad * 2.0)
	var nx: float = (float(cell.x) + 0.5) / maxf(float(map_size.x), 1.0)
	var ny: float = (float(cell.y) + 0.5) / maxf(float(map_size.y), 1.0)
	return Vector2(pad + nx * inner.x, pad + ny * inner.y)


func _draw() -> void:
	var bg_rect := Rect2(Vector2.ZERO, size)
	draw_rect(bg_rect, Color(0.03, 0.07, 0.14, 0.94), true)
	draw_rect(bg_rect, Color("#00D4FF"), false, 1.8)

	if iso_map == null:
		return

	var map_size: Vector2i = iso_map.get("map_size")
	var pad: float = 10.0
	var cell_px := Vector2(
		(size.x - pad * 2.0) / maxf(float(map_size.x), 1.0),
		(size.y - pad * 2.0) / maxf(float(map_size.y), 1.0)
	)

	# رسم حالة ضباب الحرب على الرادار
	if fog_of_war != null:
		for y: int in range(map_size.y):
			for x: int in range(map_size.x):
				var st: int = int(fog_of_war.call("get_cell_state", Vector2i(x, y)))
				var col: Color = Color(0.02, 0.04, 0.09, 1.0)
				if st == FOG_SCRIPT.VisState.EXPLORED:
					col = Color(0.08, 0.15, 0.25, 1.0)
				elif st == FOG_SCRIPT.VisState.VISIBLE:
					col = Color(0.11, 0.24, 0.38, 1.0)
				draw_rect(Rect2(Vector2(pad + x * cell_px.x, pad + y * cell_px.y), cell_px), col, true)

	# رسم مناطق التشويش النشطة
	var any_jammer_active: bool = false
	for j: Node2D in jammers:
		if is_instance_valid(j) and bool(j.call("is_jammer_active")):
			any_jammer_active = true
			var jc: Vector2i = iso_map.call("world_to_cell", j.global_position)
			var jp: Vector2 = _cell_to_radar(jc, map_size)
			var jr: float = 28.0 + sin(_ping_pulse * TAU) * 4.0
			draw_circle(jp, jr, Color(0.95, 0.25, 0.25, 0.18))
			draw_arc(jp, jr, 0.0, TAU, 24, Color("#EF4444"), 1.6)

	# رسم نبضات محطات الاتصالات
	for r: Node2D in relays:
		if is_instance_valid(r):
			var rc: Vector2i = iso_map.call("world_to_cell", r.global_position)
			var rp: Vector2 = _cell_to_radar(rc, map_size)
			var active_r: bool = bool(r.call("is_relay_active"))
			var col_r: Color = Color("#00FFA3") if active_r else Color("#FDE047")
			draw_circle(rp, 4.0, col_r)
			draw_arc(rp, 4.0 + _ping_pulse * 12.0, 0.0, TAU, 16, Color(col_r.r, col_r.g, col_r.b, 1.0 - _ping_pulse), 1.4)

	# رسم الوحدات الصديقة والأعداء المكتشفين
	_detected_enemy_count = 0
	if units_layer != null:
		for child: Node in units_layer.get_children():
			if not (child is Node2D) or not is_instance_valid(child):
				continue
			var u := child as Node2D
			var f_id: String = str(u.get("faction_id"))
			var uc: Vector2i = iso_map.call("world_to_cell", u.global_position)
			var up: Vector2 = _cell_to_radar(uc, map_size)
			if f_id == "deus":
				var offline: bool = bool(u.get("is_in_standby"))
				draw_circle(up, 3.0, Color("#94A3B8") if offline else Color("#00F0FF"))
			elif f_id == "ares":
				if bool(u.get("is_in_standby")):
					continue
				var vis: bool = fog_of_war == null or bool(fog_of_war.call("is_world_visible", u.global_position))
				if vis:
					_detected_enemy_count += 1
					draw_circle(up, 3.2, Color("#FF4D4D"))

	# خط المسح الراداري الدائري
	var center: Vector2 = size * 0.5
	var sweep_end: Vector2 = center + Vector2(cos(_sweep_angle), sin(_sweep_angle)) * (size.x * 0.44)
	var sweep_col: Color = Color(1.0, 0.35, 0.35, 0.45) if any_jammer_active else Color(0.0, 0.94, 1.0, 0.45)
	draw_line(center, sweep_end, sweep_col, 1.5)
