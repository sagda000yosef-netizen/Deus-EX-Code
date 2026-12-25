class_name RTSRadarSystem
extends Control

## نظام الرادار المصغّر (HUD Mini-Radar):
## يعرض الخريطة، ضباب الحرب، وحدات DEUS، الأعداء المكشوفين بالرادار، نبضات المحطات، والتشويش الإلكتروني.

signal radar_focus_requested(world_pos: Vector2)
signal radar_move_order_requested(world_pos: Vector2)

const FOG_SCRIPT := preload("res://scripts/managers/rts_fog_of_war.gd")
const CLASSIC_FRAME := preload("res://ui/hud/rts_classic_hud_frame.gd")
const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")
const FACTION_RADAR_COLORS: Dictionary = {
	"deus": Color("#00D4FF"),
	"ares": Color("#FB923C"),
	"gaia": Color("#00FFA3"),
	"oracle": Color("#B388FF"),
	"prometheus": Color("#FFD740"),
}

var iso_map: Node2D = null
var fog_of_war: Node2D = null
var units_layer: Node2D = null
var buildings_layer: Node2D = null
var rts_camera: Camera2D = null
var host_panel: Control = null
var corner_pill_button: Button = null
var player_faction_id: String = "deus"
var strategic_markers: Array[Dictionary] = []
var relays: Array[Node2D] = []
var jammers: Array[Node2D] = []

var _sweep_angle: float = 0.0
var _ping_pulse: float = 0.0
var _detected_enemy_count: int = 0
var _active_faction_count: int = 0
var _fog_img: Image = null
var _fog_tex: ImageTexture = null
var _fog_size: Vector2i = Vector2i.ZERO
var _fog_refresh_timer: float = 0.0
var _redraw_timer: float = 0.0
var _last_left_tap_ms: int = 0
var _last_left_tap_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2(154.0, 154.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_unhandled_key_input(true)


func _unhandled_key_input(event: InputEvent) -> void:
	if host_panel != null and is_instance_valid(host_panel) and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_M:
			host_panel.visible = not host_panel.visible
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()


static func resolve_entity_faction(node: Node) -> String:
	if node == null or not is_instance_valid(node):
		return "deus"
	var vf: Variant = node.get("visual_faction_id")
	if vf != null and not str(vf).is_empty():
		return str(vf).to_lower()
	var fid: Variant = node.get("faction_id")
	if fid != null and not str(fid).is_empty():
		return str(fid).to_lower()
	return "deus"


static func get_faction_color(faction_id: String) -> Color:
	return FACTION_RADAR_COLORS.get(faction_id.to_lower(), Color("#94A3B8")) as Color


func _is_friendly_or_allied(fid: String) -> bool:
	var low: String = fid.to_lower()
	if low == player_faction_id.to_lower():
		return true
	var tree: SceneTree = get_tree()
	if tree != null:
		var diplo: Node = tree.get_first_node_in_group("rts_theater_diplomacy")
		if diplo != null and diplo.has_method("are_allied"):
			return bool(diplo.call("are_allied", player_faction_id, low))
	return false


static func mount_collapsible_radar(
	hud_root: Control,
	top_hbox: HBoxContainer,
	iso_map_ref: Node2D,
	units_lyr: Node2D,
	buildings_lyr: Node2D,
	cam: Camera2D,
	sel_mgr: Node2D,
	fog: Node2D = null,
	corner: String = "top_right",
	top_offset: float = 48.0,
	default_visible: bool = false
) -> Control:
	if hud_root == null:
		return null

	var panel := PanelContainer.new()
	panel.name = "TacticalMinimapPanel"
	panel.visible = default_visible
	panel.add_theme_stylebox_override("panel", CLASSIC_FRAME.make_classic_panel_style(Color("#C8A45D"), 0.95, true))

	var pill := Button.new()
	pill.name = "CornerRadarPillButton"
	pill.text = "📡 الخريطة [M] ▴" if default_visible else "📡 الخريطة [M] ▾"
	pill.tooltip_text = "إظهار / إخفاء الخريطة المصغرة (اختصار M)"
	pill.focus_mode = Control.FOCUS_NONE
	pill.add_theme_font_size_override("font_size", 11)
	CLASSIC_FRAME.style_dropdown_button(pill, Color("#00D4FF"))

	if corner == "bottom_right":
		pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		pill.offset_left = -184.0
		pill.offset_right = -10.0
		pill.offset_top = -38.0
		pill.offset_bottom = -10.0

		panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		panel.offset_left = -184.0
		panel.offset_right = -10.0
		panel.offset_top = -226.0
		panel.offset_bottom = -42.0
	else:
		pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		pill.offset_left = -184.0
		pill.offset_right = -10.0
		pill.offset_top = top_offset
		pill.offset_bottom = top_offset + 28.0

		panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		panel.offset_left = -184.0
		panel.offset_right = -10.0
		panel.offset_top = top_offset + 32.0
		panel.offset_bottom = top_offset + 218.0
	hud_root.add_child(pill)
	hud_root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.name = "RadarHeaderLabel"
	hdr.text = "📡 رادار المسرح [M]"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 10)
	hdr.add_theme_color_override("font_color", Color("#EAD096"))
	vb.add_child(hdr)

	var radar_script: GDScript = load("res://scripts/managers/rts_radar_system.gd") as GDScript
	var radar := radar_script.new() as Control
	radar.name = "RTSRadarSystem"
	radar.custom_minimum_size = Vector2(154.0, 154.0)
	radar.set("iso_map", iso_map_ref)
	radar.set("fog_of_war", fog)
	radar.set("units_layer", units_lyr)
	radar.set("buildings_layer", buildings_lyr)
	radar.set("rts_camera", cam)
	radar.set("host_panel", panel)
	radar.set("corner_pill_button", pill)
	radar.connect("radar_focus_requested", func(wp: Vector2) -> void:
		if cam != null and is_instance_valid(cam):
			cam.call("focus_on", wp)
	)
	radar.connect("radar_move_order_requested", func(wp: Vector2) -> void:
		if sel_mgr != null and is_instance_valid(sel_mgr):
			sel_mgr.call("issue_move_to", wp)
	)
	vb.add_child(radar)

	var toggle_fn := func() -> void:
		panel.visible = not panel.visible
	pill.pressed.connect(toggle_fn)

	var top_btn: Button = null
	if top_hbox != null:
		top_btn = Button.new()
		top_btn.name = "ToggleRadarButton"
		top_btn.text = "📡 [M] ▴" if default_visible else "📡 [M] ▾"
		top_btn.focus_mode = Control.FOCUS_NONE
		top_btn.add_theme_font_size_override("font_size", 11)
		CLASSIC_FRAME.style_dropdown_button(top_btn, Color("#C8A45D"))
		top_btn.pressed.connect(toggle_fn)
		top_hbox.add_child(top_btn)

	panel.visibility_changed.connect(func() -> void:
		if is_instance_valid(pill):
			pill.text = "📡 الخريطة [M] ▴" if panel.visible else "📡 الخريطة [M] ▾"
		if top_btn != null and is_instance_valid(top_btn):
			top_btn.text = "📡 [M] ▴" if panel.visible else "📡 [M] ▾"
	)

	return radar


func _gui_input(event: InputEvent) -> void:
	if iso_map == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			var world_pos: Vector2 = _radar_to_world(mb.position)
			if mb.button_index == MOUSE_BUTTON_LEFT:
				radar_focus_requested.emit(world_pos)
				if PLATFORM.is_mobile() or PLATFORM.is_touch_ui_enabled():
					var now_ms: int = Time.get_ticks_msec()
					if (now_ms - _last_left_tap_ms) <= 350 and mb.position.distance_to(_last_left_tap_pos) <= 28.0:
						radar_move_order_requested.emit(world_pos)
					_last_left_tap_ms = now_ms
					_last_left_tap_pos = mb.position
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
	if not is_visible_in_tree():
		return
	_sweep_angle = fmod(_sweep_angle + delta * 1.9, TAU)
	_ping_pulse = fmod(_ping_pulse + delta * 2.4, 1.0)
	_fog_refresh_timer -= delta
	if _fog_refresh_timer <= 0.0 and iso_map != null and fog_of_war != null:
		_fog_refresh_timer = 0.20
		_refresh_fog_texture(iso_map.get("map_size"))
	_redraw_timer -= delta
	if _redraw_timer <= 0.0:
		_redraw_timer = 0.05
		queue_redraw()


func _refresh_fog_texture(map_size: Vector2i) -> void:
	if fog_of_war == null or map_size.x <= 0 or map_size.y <= 0:
		return
	var need_alloc: bool = _fog_img == null or _fog_tex == null or _fog_size != map_size
	if need_alloc:
		_fog_size = map_size
		_fog_img = Image.create(map_size.x, map_size.y, false, Image.FORMAT_RGBA8)
	var col_unexplored := Color(0.02, 0.04, 0.09, 1.0)
	var col_explored := Color(0.08, 0.15, 0.25, 1.0)
	var col_visible := Color(0.11, 0.24, 0.38, 1.0)
	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			var st: int = int(fog_of_war.call("get_cell_state", Vector2i(x, y)))
			var col: Color = col_unexplored
			if st == FOG_SCRIPT.VisState.EXPLORED:
				col = col_explored
			elif st == FOG_SCRIPT.VisState.VISIBLE:
				col = col_visible
			_fog_img.set_pixel(x, y, col)
	if need_alloc:
		_fog_tex = ImageTexture.create_from_image(_fog_img)
	else:
		_fog_tex.update(_fog_img)


func _cell_to_radar(cell: Vector2i, map_size: Vector2i) -> Vector2:
	var pad: float = 10.0
	var inner: Vector2 = size - Vector2(pad * 2.0, pad * 2.0)
	var nx: float = (float(cell.x) + 0.5) / maxf(float(map_size.x), 1.0)
	var ny: float = (float(cell.y) + 0.5) / maxf(float(map_size.y), 1.0)
	return Vector2(pad + nx * inner.x, pad + ny * inner.y)


func _draw() -> void:
	var bg_rect := Rect2(Vector2.ZERO, size)
	draw_rect(bg_rect, Color(0.04, 0.07, 0.11, 0.96), true)
	draw_rect(bg_rect, Color("#C8A45D"), false, 2.0)
	draw_rect(Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), Color("#0A0D12"), false, 1.2)
	var tick: float = 6.0
	var brass_hi := Color("#EAD096")
	draw_line(Vector2(0.0, 0.0), Vector2(tick, 0.0), brass_hi, 2.0)
	draw_line(Vector2(0.0, 0.0), Vector2(0.0, tick), brass_hi, 2.0)
	draw_line(Vector2(size.x - tick, 0.0), Vector2(size.x, 0.0), brass_hi, 2.0)
	draw_line(Vector2(size.x, 0.0), Vector2(size.x, tick), brass_hi, 2.0)
	draw_line(Vector2(0.0, size.y), Vector2(tick, size.y), brass_hi, 2.0)
	draw_line(Vector2(0.0, size.y - tick), Vector2(0.0, size.y), brass_hi, 2.0)
	draw_line(Vector2(size.x - tick, size.y), Vector2(size.x, size.y), brass_hi, 2.0)
	draw_line(Vector2(size.x, size.y - tick), Vector2(size.x, size.y), brass_hi, 2.0)

	if iso_map == null:
		return

	var map_size: Vector2i = iso_map.get("map_size")
	var pad: float = 10.0

	# رسم حالة ضباب الحرب على الرادار عبر Texture مخبأة بدل 2304 مستطيل كل إطار
	if fog_of_war != null:
		if _fog_tex == null or _fog_size != map_size:
			_refresh_fog_texture(map_size)
		if _fog_tex != null:
			draw_texture_rect(_fog_tex, Rect2(Vector2(pad, pad), size - Vector2(pad * 2.0, pad * 2.0)), false)

	# شبكة مسرح خماسية خفيفة + المعالم الاستراتيجية (Nexus / Relays)
	var mid_c: Vector2 = size * 0.5
	var grid_col := Color(0.20, 0.45, 0.65, 0.20)
	draw_line(Vector2(mid_c.x, pad), Vector2(size.x - pad, mid_c.y), grid_col, 1.0)
	draw_line(Vector2(size.x - pad, mid_c.y), Vector2(mid_c.x, size.y - pad), grid_col, 1.0)
	draw_line(Vector2(mid_c.x, size.y - pad), Vector2(pad, mid_c.y), grid_col, 1.0)
	draw_line(Vector2(pad, mid_c.y), Vector2(mid_c.x, pad), grid_col, 1.0)

	for mk: Dictionary in strategic_markers:
		var mc: Vector2i = mk.get("cell", Vector2i.ZERO) as Vector2i
		var mp: Vector2 = _cell_to_radar(mc, map_size)
		var m_col: Color = mk.get("color", Color("#FDE047")) as Color
		var m_kind: String = str(mk.get("kind", "relay"))
		if m_kind == "nexus":
			var d_pts := PackedVector2Array([
				mp + Vector2(0.0, -5.0), mp + Vector2(5.0, 0.0),
				mp + Vector2(0.0, 5.0), mp + Vector2(-5.0, 0.0),
			])
			draw_colored_polygon(d_pts, m_col)
			draw_arc(mp, 6.0 + _ping_pulse * 6.0, 0.0, TAU, 16, Color(m_col.r, m_col.g, m_col.b, 1.0 - _ping_pulse), 1.3)
		elif m_kind == "mine":
			draw_rect(Rect2(mp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), m_col, true)
		else:
			draw_circle(mp, 2.6, m_col)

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

	var seen_factions: Dictionary = {}

	# رسم المباني لجميع الفصائل الـ 5 بألوانها الأصيلة وتمييز المقرات HQ
	if buildings_layer != null and is_instance_valid(buildings_layer):
		for child_b: Node in buildings_layer.get_children():
			if not (child_b is Node2D) or not is_instance_valid(child_b):
				continue
			var b := child_b as Node2D
			var b_fid: String = resolve_entity_faction(b)
			seen_factions[b_fid] = true
			var b_col: Color = get_faction_color(b_fid)
			var bc: Vector2i = iso_map.call("world_to_cell", b.global_position)
			var bp: Vector2 = _cell_to_radar(bc, map_size)
			var b_id: String = str(b.call("get_building_id")) if b.has_method("get_building_id") else b.name
			var is_hq: bool = b_id.ends_with("_hq") or b_id.ends_with("_command_center") or b.name.contains("HQ")
			if is_hq:
				draw_rect(Rect2(bp - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), b_col, true)
				draw_rect(Rect2(bp - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), Color.WHITE, false, 1.0)
			else:
				draw_rect(Rect2(bp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), b_col, true)

	# رسم الوحدات لكل الفصائل بألوانها + احترام ضباب الحرب والتحالفات
	_detected_enemy_count = 0
	if units_layer != null:
		for child: Node in units_layer.get_children():
			if not (child is Node2D) or not is_instance_valid(child):
				continue
			var u := child as Node2D
			var f_id: String = resolve_entity_faction(u)
			if f_id.is_empty():
				continue
			seen_factions[f_id] = true
			var standby_val: Variant = u.get("is_in_standby")
			var is_standby: bool = bool(standby_val) if standby_val != null else false
			var uc: Vector2i = iso_map.call("world_to_cell", u.global_position)
			var up: Vector2 = _cell_to_radar(uc, map_size)
			var friendly_or_ally: bool = _is_friendly_or_allied(f_id)
			var f_col: Color = get_faction_color(f_id)
			if friendly_or_ally:
				draw_circle(up, 2.8, Color("#94A3B8") if is_standby else f_col)
			else:
				if is_standby:
					continue
				var vis: bool = fog_of_war == null or bool(fog_of_war.call("is_world_visible", u.global_position))
				if vis:
					_detected_enemy_count += 1
					draw_circle(up, 3.0, f_col)
	_active_faction_count = seen_factions.size()

	# إطار الكاميرا الحالي على الخريطة المصغرة
	if rts_camera != null and is_instance_valid(rts_camera):
		var cam_c: Vector2i = iso_map.call("world_to_cell", rts_camera.global_position)
		var cam_p: Vector2 = _cell_to_radar(cam_c, map_size)
		var z_val: float = maxf(rts_camera.zoom.x, 0.35)
		var box_sz := Vector2(clampf(28.0 / z_val, 14.0, size.x * 0.55), clampf(16.0 / z_val, 10.0, size.y * 0.45))
		var half_b: Vector2 = box_sz * 0.5
		var tl := Vector2(clampf(cam_p.x - half_b.x, 4.0, size.x - box_sz.x - 4.0), clampf(cam_p.y - half_b.y, 4.0, size.y - box_sz.y - 4.0))
		draw_rect(Rect2(tl, box_sz), Color(1.0, 1.0, 1.0, 0.72), false, 1.1)

	# خط المسح الراداري الدائري
	var center: Vector2 = size * 0.5
	var sweep_end: Vector2 = center + Vector2(cos(_sweep_angle), sin(_sweep_angle)) * (size.x * 0.44)
	var sweep_col: Color = Color(1.0, 0.35, 0.35, 0.45) if any_jammer_active else Color(0.0, 0.94, 1.0, 0.45)
	draw_line(center, sweep_end, sweep_col, 1.5)
