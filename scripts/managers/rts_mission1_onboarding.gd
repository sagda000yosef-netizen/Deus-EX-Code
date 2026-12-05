class_name RTSMission1Onboarding
extends Node2D

## موجّه تفاعلي ذكي لأول 90 ثانية في المهمة 1 (SYSTEM REBOOT).
## يرشد اللاعب عملياً عبر 5 خطوات قصيرة:
## 1) تحريك الفرقة أو البطل  2) بناء محطة الطاقة  3) بناء مصنع الوحدات والإنتاج
## 4) تفعيل البروتوكول التكتيكي [F]  5) التوجه نحو مؤشر حافة الشاشة وتحييد دورية ARES.

signal step_changed(step_index: int, step_id: String)
signal onboarding_completed(skipped: bool)

const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")

const STEP_SPECS: Array[Dictionary] = [
	{
		"id": "move_squad",
		"title": "1/5 — تحريك الفرقة والبطل",
		"desc": "انقر بزر الماوس الأيمن نحو الدائرة المضيئة لتحريك فرقتك (أو حرّك البطل بعد الضغط على [E]).",
		"color": Color("#00D4FF"),
	},
	{
		"id": "build_power_plant",
		"title": "2/5 — تشغيل شبكة الطاقة",
		"desc": "افتح 🏗️ المنشآت بالأسفل واختر ⚡ محطة طاقة DEUS لبنائها في الموقع المقترح.",
		"color": Color("#00FFA3"),
	},
	{
		"id": "build_factory_and_produce",
		"title": "3/5 — مصنع الوحدات والتعزيز",
		"desc": "افتح 🏗️ المنشآت وابنِ 🏭 مصنع وحدات DEUS، ثم انقر عليه مرتين لإنتاج وحدة.",
		"color": Color("#38BDF8"),
	},
	{
		"id": "activate_protocol",
		"title": "4/5 — البروتوكول التكتيكي [F]",
		"desc": "اضغط [F] أو زر ⚡ فرط المزامنة بالأعلى لتفعيل قدرة DEUS وتعزيز وحداتك.",
		"color": Color("#FDE047"),
	},
	{
		"id": "neutralize_ares",
		"title": "5/5 — تحييد دورية ARES",
		"desc": "اتبع مؤشر حافة الشاشة (⚔ دورية ARES) وحيّد الدورية لإتمام المهمة!",
		"color": Color("#FB923C"),
	},
]


class SpotlightOverlay:
	extends Control

	var target_control: Control = null
	var pulse_color: Color = Color("#00D4FF")
	var pulse_t: float = 0.0

	func _ready() -> void:
		name = "OnboardingSpotlight"
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 25

	func _process(delta: float) -> void:
		pulse_t += delta
		queue_redraw()

	func _draw() -> void:
		if target_control == null or not is_instance_valid(target_control) or not target_control.is_visible_in_tree():
			return
		var g_rect: Rect2 = target_control.get_global_rect()
		if g_rect.size.x <= 2.0 or g_rect.size.y <= 2.0:
			return
		var p: float = 0.5 + 0.5 * sin(pulse_t * 6.0)
		var outer: Rect2 = g_rect.grow(4.0 + p * 4.0)
		draw_rect(outer, Color(pulse_color.r, pulse_color.g, pulse_color.b, 0.16), true)
		draw_rect(outer, Color(pulse_color.r, pulse_color.g, pulse_color.b, lerpf(0.65, 1.0, p)), false, 2.5)

		# سهم إرشادي صغير ينبض باتجاه الزر المطلوب
		var vp_h: float = get_viewport_rect().size.y
		if vp_h <= 10.0:
			vp_h = 720.0
		var above: bool = g_rect.position.y > vp_h * 0.5
		var cx: float = g_rect.position.x + g_rect.size.x * 0.5
		var bounce: float = p * 6.0
		if above:
			var tip := Vector2(cx, g_rect.position.y - 6.0 - bounce)
			var pts := PackedVector2Array([tip, tip + Vector2(-8.0, -11.0), tip + Vector2(8.0, -11.0)])
			draw_colored_polygon(pts, pulse_color)
		else:
			var tip_d := Vector2(cx, g_rect.end.y + 6.0 + bounce)
			var pts_d := PackedVector2Array([tip_d, tip_d + Vector2(-8.0, 11.0), tip_d + Vector2(8.0, 11.0)])
			draw_colored_polygon(pts_d, pulse_color)


@export var max_duration_sec: float = 90.0

var _iso_map: Node2D = null
var _selection_manager: Node2D = null
var _building_manager: Node2D = null
var _protocol: Node2D = null
var _hero: Node2D = null
var _indicators: Control = null
var _hud_root: Control = null
var _ares_units: Array[Node2D] = []

var _build_menu_btn: Control = null
var _build_menu_panel: Control = null
var _power_plant_btn: Control = null
var _unit_factory_btn: Control = null
var _protocol_btn: Control = null

var _active: bool = false
var _step_idx: int = 0
var _elapsed: float = 0.0
var _pulse: float = 0.0
var _hero_start_pos: Vector2 = Vector2.ZERO
var _has_hero_start: bool = false

var _power_built: bool = false
var _factory_built: bool = false
var _factory_node: Node2D = null
var _unit_produced: bool = false
var _protocol_used: bool = false

var _card_panel: PanelContainer = null
var _title_lbl: Label = null
var _timer_lbl: Label = null
var _desc_lbl: Label = null
var _progress_pills: Array[ColorRect] = []
var _spotlight: SpotlightOverlay = null

var _waypoint_pos: Vector2 = Vector2.ZERO
var _has_waypoint: bool = false
var _waypoint_color: Color = Color("#00D4FF")
var _waypoint_label: String = ""


func _ready() -> void:
	name = "RTSMission1Onboarding"
	z_index = 12


func setup(cfg: Dictionary) -> void:
	_iso_map = cfg.get("iso_map") as Node2D
	_selection_manager = cfg.get("selection_manager") as Node2D
	_building_manager = cfg.get("building_manager") as Node2D
	_protocol = cfg.get("protocol") as Node2D
	_hero = cfg.get("hero") as Node2D
	_indicators = cfg.get("indicators") as Control
	_hud_root = cfg.get("hud_root") as Control
	var ares_var: Variant = cfg.get("ares_units")
	if ares_var is Array:
		_ares_units.clear()
		for item: Variant in (ares_var as Array):
			if typeof(item) == TYPE_OBJECT and is_instance_valid(item) and item is Node2D:
				_ares_units.append(item as Node2D)

	_build_menu_btn = cfg.get("build_menu_btn") as Control
	_build_menu_panel = cfg.get("build_menu_panel") as Control
	_power_plant_btn = cfg.get("power_plant_btn") as Control
	_unit_factory_btn = cfg.get("unit_factory_btn") as Control
	_protocol_btn = cfg.get("protocol_btn") as Control

	if _hero != null and is_instance_valid(_hero):
		_hero_start_pos = _hero.global_position
		_has_hero_start = true

	_connect_stage_signals()
	_build_ui()

	_active = true
	_elapsed = 0.0
	_set_step(0)


func _connect_stage_signals() -> void:
	if _selection_manager != null and _selection_manager.has_signal("move_order_issued"):
		if not _selection_manager.is_connected("move_order_issued", _on_move_order_issued):
			_selection_manager.connect("move_order_issued", _on_move_order_issued)

	if _building_manager != null:
		if _building_manager.has_signal("building_placed") and not _building_manager.is_connected("building_placed", _on_building_placed):
			_building_manager.connect("building_placed", _on_building_placed)
		if _building_manager.has_signal("unit_produced") and not _building_manager.is_connected("unit_produced", _on_unit_produced):
			_building_manager.connect("unit_produced", _on_unit_produced)

	if _protocol != null and _protocol.has_signal("protocol_activated"):
		if not _protocol.is_connected("protocol_activated", _on_protocol_activated):
			_protocol.connect("protocol_activated", _on_protocol_activated)

	for enemy: Node2D in _ares_units:
		if enemy != null and is_instance_valid(enemy) and enemy.has_signal("standby_changed"):
			if not enemy.is_connected("standby_changed", _on_ares_standby_changed):
				enemy.connect("standby_changed", _on_ares_standby_changed)


func _build_ui() -> void:
	if _hud_root == null or not is_instance_valid(_hud_root):
		return

	if _spotlight == null or not is_instance_valid(_spotlight):
		_spotlight = SpotlightOverlay.new()
		_hud_root.add_child(_spotlight)

	if _card_panel != null and is_instance_valid(_card_panel):
		return

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.08, 0.16, 0.90)
	style.border_color = Color("#00D4FF")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0

	_card_panel = PanelContainer.new()
	_card_panel.name = "OnboardingCard"
	_card_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card_panel.offset_left = -235.0
	_card_panel.offset_top = 48.0
	_card_panel.offset_right = 235.0
	_card_panel.offset_bottom = 136.0
	_card_panel.add_theme_stylebox_override("panel", style)
	_hud_root.add_child(_card_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_card_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vbox.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.name = "OnboardingStepTitle"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 12)
	_title_lbl.add_theme_color_override("font_color", Color("#00D4FF"))
	hdr.add_child(_title_lbl)

	_timer_lbl = Label.new()
	_timer_lbl.name = "OnboardingTimerLabel"
	_timer_lbl.text = "⏱ 90ث"
	_timer_lbl.add_theme_font_size_override("font_size", 11)
	_timer_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	hdr.add_child(_timer_lbl)

	var skip_btn := Button.new()
	skip_btn.name = "SkipOnboardingButton"
	skip_btn.text = "تخطي ✕"
	skip_btn.focus_mode = Control.FOCUS_NONE
	skip_btn.add_theme_font_size_override("font_size", 10)
	skip_btn.pressed.connect(skip_onboarding)
	hdr.add_child(skip_btn)

	_desc_lbl = Label.new()
	_desc_lbl.name = "OnboardingStepDesc"
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_size_override("font_size", 11)
	_desc_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	vbox.add_child(_desc_lbl)

	var prog_hbox := HBoxContainer.new()
	prog_hbox.add_theme_constant_override("separation", 5)
	vbox.add_child(prog_hbox)

	_progress_pills.clear()
	for i: int in range(STEP_SPECS.size()):
		var pill := ColorRect.new()
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.custom_minimum_size = Vector2(0.0, 5.0)
		pill.color = Color("#1E293B")
		prog_hbox.add_child(pill)
		_progress_pills.append(pill)


func is_active() -> bool:
	return _active


func get_current_step() -> int:
	return _step_idx


func get_current_step_id() -> String:
	if _step_idx >= 0 and _step_idx < STEP_SPECS.size():
		return str(STEP_SPECS[_step_idx].get("id", ""))
	return ""


func skip_onboarding() -> void:
	if not _active:
		return
	UI_AUDIO.play_ui(self, "ui_click", -5.0)
	_finish(true)


func _finish(skipped: bool) -> void:
	_active = false
	_has_waypoint = false
	if _indicators != null and is_instance_valid(_indicators) and _indicators.has_method("remove_objective_marker"):
		_indicators.call("remove_objective_marker", "onboarding_waypoint")
	if _card_panel != null and is_instance_valid(_card_panel):
		_card_panel.visible = false
	if _spotlight != null and is_instance_valid(_spotlight):
		_spotlight.target_control = null
		_spotlight.visible = false
	queue_redraw()
	onboarding_completed.emit(skipped)


func _set_step(idx: int) -> void:
	if idx >= STEP_SPECS.size():
		UI_AUDIO.play_ui(self, "ui_confirm", -4.0)
		_finish(false)
		return

	_step_idx = idx
	var spec: Dictionary = STEP_SPECS[idx]
	var col: Color = spec["color"] as Color
	if _title_lbl != null:
		_title_lbl.text = str(spec["title"])
		_title_lbl.add_theme_color_override("font_color", col)
	if _desc_lbl != null:
		_desc_lbl.text = str(spec["desc"])
	for i: int in range(_progress_pills.size()):
		if i < _step_idx:
			_progress_pills[i].color = Color("#00FFA3")
		elif i == _step_idx:
			_progress_pills[i].color = col
		else:
			_progress_pills[i].color = Color("#1E293B")

	_refresh_step_targets()
	step_changed.emit(_step_idx, str(spec["id"]))
	queue_redraw()


func _advance_to_next_incomplete(from_idx: int) -> void:
	if not _active:
		return
	UI_AUDIO.play_ui(self, "ui_confirm", -4.0)
	var next_idx: int = from_idx
	while next_idx < STEP_SPECS.size():
		if next_idx == 1 and _power_built:
			next_idx += 1
		elif next_idx == 2 and _unit_produced:
			next_idx += 1
		elif next_idx == 3 and (_protocol_used or _all_ares_neutralized()):
			next_idx += 1
		elif next_idx == 4 and _all_ares_neutralized():
			next_idx += 1
		else:
			break
	_set_step(next_idx)


func _refresh_step_targets() -> void:
	_has_waypoint = false
	if _indicators != null and is_instance_valid(_indicators):
		_indicators.call("remove_objective_marker", "onboarding_waypoint")

	if _iso_map == null or not is_instance_valid(_iso_map):
		return

	match _step_idx:
		0:
			_waypoint_pos = _iso_map.call("cell_to_world", Vector2i(9, 7))
			_waypoint_color = Color("#00D4FF")
			_waypoint_label = "نقطة التجمع"
			_has_waypoint = true
		1:
			_waypoint_pos = _iso_map.call("cell_to_world", Vector2i(8, 4))
			_waypoint_color = Color("#00FFA3")
			_waypoint_label = "⚡ محطة الطاقة"
			_has_waypoint = true
		2:
			if _factory_built and _factory_node != null and is_instance_valid(_factory_node):
				_waypoint_pos = _factory_node.global_position
				_waypoint_color = Color("#FDE047")
				_waypoint_label = "انقر مرتين للإنتاج!"
				if _desc_lbl != null:
					_desc_lbl.text = "انقر مرتين على 🏭 مصنع الوحدات المضيء لإنتاج أول وحدة تعزيز!"
			else:
				_waypoint_pos = _iso_map.call("cell_to_world", Vector2i(7, 9))
				_waypoint_color = Color("#38BDF8")
				_waypoint_label = "🏭 مصنع الوحدات"
			_has_waypoint = true
		3:
			_has_waypoint = false
		4:
			var centroid := _active_ares_centroid()
			if bool(centroid.get("valid", false)):
				_waypoint_pos = centroid["pos"] as Vector2
				_waypoint_color = Color("#FB923C")
				_waypoint_label = "⚔ دورية ARES"
				_has_waypoint = true

	if _has_waypoint and _step_idx <= 2 and _indicators != null and is_instance_valid(_indicators):
		_indicators.call("set_objective_marker", "onboarding_waypoint", _waypoint_pos, _waypoint_label, _waypoint_color, "✦", 0)

	_refresh_ui_spotlight()


func _refresh_ui_spotlight() -> void:
	if _spotlight == null or not is_instance_valid(_spotlight):
		return
	var target: Control = null
	var col: Color = STEP_SPECS[_step_idx]["color"] as Color if _step_idx < STEP_SPECS.size() else Color("#00D4FF")
	var build_open: bool = _build_menu_panel != null and is_instance_valid(_build_menu_panel) and _build_menu_panel.visible

	match _step_idx:
		1:
			target = _power_plant_btn if build_open else _build_menu_btn
		2:
			if not _factory_built:
				target = _unit_factory_btn if build_open else _build_menu_btn
		3:
			target = _protocol_btn

	_spotlight.target_control = target
	_spotlight.pulse_color = col


func _process(delta: float) -> void:
	if not _active:
		return

	_pulse += delta
	_elapsed += delta
	var rem: int = maxi(0, int(ceil(max_duration_sec - _elapsed)))
	if _timer_lbl != null:
		_timer_lbl.text = "⏱ %dث" % rem

	if _elapsed >= max_duration_sec:
		_finish(false)
		return

	if _step_idx == 0 and _has_hero_start and _hero != null and is_instance_valid(_hero):
		if _hero.global_position.distance_to(_hero_start_pos) >= 80.0:
			_advance_to_next_incomplete(1)
			return

	if _step_idx == 2 and _factory_built and _factory_node != null and is_instance_valid(_factory_node):
		_waypoint_pos = _factory_node.global_position
	elif _step_idx == 4:
		var c := _active_ares_centroid()
		if bool(c.get("valid", false)):
			_waypoint_pos = c["pos"] as Vector2
			_has_waypoint = true
		else:
			_has_waypoint = false

	_refresh_ui_spotlight()
	queue_redraw()


func _on_move_order_issued(_world_target: Vector2, unit_count: int) -> void:
	if not _active or unit_count <= 0:
		return
	if _step_idx == 0:
		_advance_to_next_incomplete(1)


func _on_building_placed(building: Node2D, building_id: String, _cell: Vector2i) -> void:
	if building_id == "deus_power_plant":
		_power_built = true
		if _active and _step_idx <= 1:
			_advance_to_next_incomplete(2)
	elif building_id == "deus_unit_factory":
		_factory_built = true
		_factory_node = building
		if _active and _step_idx == 2:
			_refresh_step_targets()


func _on_unit_produced(_unit: Node2D, _unit_id: String) -> void:
	_unit_produced = true
	if _active and _step_idx <= 2:
		_advance_to_next_incomplete(3)


func _on_protocol_activated(_faction_id: String, _protocol_id: String, _title_ar: String) -> void:
	_protocol_used = true
	if _active and _step_idx == 3:
		_advance_to_next_incomplete(4)


func _on_ares_standby_changed(_unit: Node2D, _is_standby: bool) -> void:
	if not _active:
		return
	if _all_ares_neutralized():
		_advance_to_next_incomplete(5)


func _all_ares_neutralized() -> bool:
	if _ares_units.is_empty():
		return false
	for e: Node2D in _ares_units:
		if is_instance_valid(e):
			var sb_v: Variant = e.get("is_in_standby")
			if not (sb_v is bool and bool(sb_v)):
				return false
	return true


func _active_ares_centroid() -> Dictionary:
	var sum := Vector2.ZERO
	var count: int = 0
	for e: Node2D in _ares_units:
		if is_instance_valid(e):
			var sb_v: Variant = e.get("is_in_standby")
			if sb_v is bool and bool(sb_v):
				continue
			sum += e.global_position
			count += 1
	if count <= 0:
		return {"valid": false}
	return {"valid": true, "pos": sum / float(count)}


func _draw() -> void:
	if not _active or not _has_waypoint:
		return

	var p: float = 0.5 + 0.5 * sin(_pulse * 5.2)
	var col: Color = _waypoint_color
	var r_outer: float = 34.0 + p * 8.0
	var r_inner: float = 20.0 + p * 4.0

	# حلقات إيزومترية نابضة حول الهدف الميداني
	_draw_iso_ellipse(_waypoint_pos, r_outer, Color(col.r, col.g, col.b, 0.35), 2.0)
	_draw_iso_ellipse(_waypoint_pos, r_inner, Color(col.r, col.g, col.b, 0.85), 2.5)

	# أسهم توجيه متحركة من القاعدة/البطل نحو نقطة الهدف
	var origin: Vector2 = _hero.global_position if (_hero != null and is_instance_valid(_hero)) else _waypoint_pos - Vector2(120.0, 0.0)
	var span: Vector2 = _waypoint_pos - origin
	var dist: float = span.length()
	if dist > 85.0:
		var dir: Vector2 = span / dist
		var perp := Vector2(-dir.y, dir.x)
		var flow_offset: float = fmod(_pulse * 110.0, 48.0)
		var start_d: float = 42.0 + flow_offset
		var end_d: float = minf(dist - 42.0, 260.0)
		var d: float = start_d
		while d < end_d:
			var pt: Vector2 = origin + dir * d
			var fade: float = clampf(1.0 - (d / maxf(end_d, 1.0)) * 0.4, 0.25, 0.9)
			var c := Color(col.r, col.g, col.b, fade)
			var tip: Vector2 = pt + dir * 10.0
			var w1: Vector2 = pt - dir * 4.0 + perp * 7.0
			var w2: Vector2 = pt - dir * 4.0 - perp * 7.0
			draw_polyline(PackedVector2Array([w1, tip, w2]), c, 2.4)
			d += 48.0

	var font: Font = ThemeDB.fallback_font
	if font != null and not _waypoint_label.is_empty():
		var lbl_pos := _waypoint_pos + Vector2(-48.0, -34.0 - p * 4.0)
		draw_string(font, lbl_pos, _waypoint_label, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 11, col)


func _draw_iso_ellipse(center: Vector2, rx: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var ry: float = rx * 0.52
	for i: int in range(25):
		var a: float = (float(i) / 24.0) * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width)
