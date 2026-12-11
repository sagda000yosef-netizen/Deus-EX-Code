class_name RTSOffscreenIndicators
extends Control

# cspell:ignore lerp maxf clampf absf minf lerpf قوات معادية هجوم منشأة
# cspell:disable
## مؤشرات حافة الشاشة الذكية (Off-Screen Edge Indicators) لـ DEUS EX CODE.
## - تتتبع الأهداف الميدانية (دوريات ARES، محطات الاتصال، مصادر التشويش، العقد التكتيكية، نقاط التوجيه)
##   وتنبه تلقائياً عند تعرض أي وحدة أو منشأة حليفة لهجوم خارج الكاميرا.
## - النقر على أي مؤشر يوجّه الكاميرا فوراً نحو الهدف مع نغمة واجهة نظيفة.
# cspell:enable

signal indicator_clicked(marker_id: String, world_pos: Vector2)
signal attack_alert_triggered(world_pos: Vector2)

const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")

const ALERT_LIFETIME_SEC: float = 4.5
const ALERT_CLUSTER_RADIUS: float = 180.0
const ALERT_SFX_COOLDOWN_SEC: float = 4.0
const SCAN_INTERVAL_SEC: float = 0.2

var _camera: Camera2D = null
var _units_layer: Node2D = null
var _buildings_layer: Node2D = null
var _friendly_faction: String = "deus"

# {id: {target, label, color, icon, priority}}
var _objective_markers: Dictionary = {}
# {id: {nodes, label, color, icon, priority}}
var _group_markers: Dictionary = {}
var _auto_enemy_cfg: Dictionary = {} # {faction, label, color, icon}
# [{id, pos, label, timer}]
var _attack_alerts: Array[Dictionary] = []

var _rendered_indicators: Array[Dictionary] = []
var _scan_timer: float = 0.0
var _pulse_time: float = 0.0
var _alert_sfx_cooldown: float = 0.0
var _alert_seq: int = 0
var _refresh_timer: float = 0.0
var _last_cam_pos: Vector2 = Vector2(INF, INF)


func _ready() -> void:
	name = "RTSOffscreenIndicators"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20


func configure(
	cam: Camera2D,
	units_lyr: Node2D,
	buildings_lyr: Node2D = null,
	friendly_faction: String = "deus"
) -> void:
	_camera = cam
	_units_layer = units_lyr
	_buildings_layer = buildings_lyr
	_friendly_faction = friendly_faction.to_lower()
	refresh_now()


func set_objective_marker(
	id: String,
	target: Variant,
	label_ar: String,
	color: Color = Color("#FBBF24"),
	icon: String = "★",
	priority: int = 1
) -> void:
	if id.is_empty():
		return
	_objective_markers[id] = {
		"target": target,
		"label": label_ar,
		"color": color,
		"icon": icon,
		"priority": priority,
	}
	refresh_now()


func track_node_group(
	id: String,
	nodes: Array,
	label_ar: String,
	color: Color = Color("#FB923C"),
	icon: String = "⚔",
	priority: int = 2
) -> void:
	if id.is_empty():
		return
	_group_markers[id] = {
		"nodes": nodes,
		"label": label_ar,
		"color": color,
		"icon": icon,
		"priority": priority,
	}
	refresh_now()


func set_auto_track_enemies(
	enemy_faction: String,
	label_ar: String = "قوات معادية",
	color: Color = Color("#EF4444"),
	icon: String = "⚔"
) -> void:
	if enemy_faction.is_empty():
		_auto_enemy_cfg.clear()
	else:
		_auto_enemy_cfg = {
			"faction": enemy_faction.to_lower(),
			"label": label_ar,
			"color": color,
			"icon": icon,
		}
	refresh_now()


func remove_objective_marker(id: String) -> void:
	_objective_markers.erase(id)
	_group_markers.erase(id)
	refresh_now()


func clear_objective_markers() -> void:
	_objective_markers.clear()
	_group_markers.clear()
	_auto_enemy_cfg.clear()
	_attack_alerts.clear()
	refresh_now()


func trigger_attack_alert(world_pos: Vector2, label_ar: String = "هجوم!") -> void:
	var merged: bool = false
	for alert: Dictionary in _attack_alerts:
		var ap: Vector2 = alert.get("pos", Vector2.ZERO) as Vector2
		if ap.distance_to(world_pos) <= ALERT_CLUSTER_RADIUS:
			alert["pos"] = ap.lerp(world_pos, 0.35)
			alert["label"] = label_ar
			alert["timer"] = ALERT_LIFETIME_SEC
			merged = true
			break

	if not merged:
		_alert_seq += 1
		_attack_alerts.append({
			"id": "attack_%d" % _alert_seq,
			"pos": world_pos,
			"label": label_ar,
			"timer": ALERT_LIFETIME_SEC,
		})
		attack_alert_triggered.emit(world_pos)

	if not _is_world_on_screen(world_pos) and _alert_sfx_cooldown <= 0.0:
		_alert_sfx_cooldown = ALERT_SFX_COOLDOWN_SEC
		UI_AUDIO.play_ui(self, "ui_warning", -8.0)

	refresh_now()


func _process(delta: float) -> void:
	_pulse_time += delta
	if _alert_sfx_cooldown > 0.0:
		_alert_sfx_cooldown = maxf(0.0, _alert_sfx_cooldown - delta)

	for i: int in range(_attack_alerts.size() - 1, -1, -1):
		var t: float = float(_attack_alerts[i].get("timer", 0.0)) - delta
		if t <= 0.0:
			_attack_alerts.remove_at(i)
		else:
			_attack_alerts[i]["timer"] = t

	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = SCAN_INTERVAL_SEC
		_scan_under_attack()

	_refresh_timer -= delta
	var cam_moved: bool = false
	if _camera != null and is_instance_valid(_camera):
		if _camera.global_position.distance_squared_to(_last_cam_pos) > 16.0:
			cam_moved = true
			_last_cam_pos = _camera.global_position
	if _refresh_timer <= 0.0 or cam_moved:
		_refresh_timer = 0.06
		refresh_now()


func _scan_under_attack() -> void:
	if _units_layer != null and is_instance_valid(_units_layer):
		for ch: Node in _units_layer.get_children():
			if not (ch is Node2D) or not is_instance_valid(ch):
				continue
			var fv: Variant = ch.get("faction_id")
			if fv == null or str(fv).to_lower() != _friendly_faction:
				continue
			var hit_v: Variant = ch.get("_hit_flash_timer")
			if hit_v != null and float(hit_v) > 0.01:
				trigger_attack_alert((ch as Node2D).global_position, "هجوم!")

	if _buildings_layer != null and is_instance_valid(_buildings_layer):
		for ch: Node in _buildings_layer.get_children():
			if not (ch is Node2D) or not is_instance_valid(ch):
				continue
			var fv: Variant = ch.get("faction_id")
			if fv == null or str(fv).to_lower() != _friendly_faction:
				continue
			var dmg_v: Variant = ch.get("_damage_flash_timer")
			var hit_hq_v: Variant = ch.get("_hit_flash")
			if (dmg_v != null and float(dmg_v) > 0.01) or (hit_hq_v != null and float(hit_hq_v) > 0.01):
				trigger_attack_alert((ch as Node2D).global_position, "هجوم على منشأة!")


func refresh_now() -> void:
	_rendered_indicators.clear()
	if _camera == null or not is_instance_valid(_camera):
		queue_redraw()
		return

	var vp_size: Vector2 = _get_effective_viewport_size()
	var on_screen_rect := Rect2(Vector2(24.0, 50.0), vp_size - Vector2(48.0, 100.0))
	var edge_rect := Rect2(Vector2(54.0, 72.0), vp_size - Vector2(108.0, 144.0))
	var center: Vector2 = vp_size * 0.5

	var candidates: Array[Dictionary] = []

	for mid: String in _objective_markers.keys():
		var spec: Dictionary = _objective_markers[mid] as Dictionary
		var wp_res: Dictionary = _resolve_target_world_pos(spec.get("target"))
		if not bool(wp_res.get("valid", false)):
			continue
		candidates.append({
			"id": mid,
			"kind": "objective",
			"world_pos": wp_res["pos"] as Vector2,
			"label": str(spec.get("label", "هدف")),
			"color": spec.get("color", Color("#FBBF24")) as Color,
			"icon": str(spec.get("icon", "★")),
			"priority": int(spec.get("priority", 1)),
		})

	for gid: String in _group_markers.keys():
		var group_spec: Dictionary = _group_markers[gid] as Dictionary
		var nodes_var: Variant = group_spec.get("nodes")
		if not (nodes_var is Array):
			continue
		var centroid_res: Dictionary = _compute_group_centroid(nodes_var as Array)
		if not bool(centroid_res.get("valid", false)):
			continue
		candidates.append({
			"id": gid,
			"kind": "objective",
			"world_pos": centroid_res["pos"] as Vector2,
			"label": str(group_spec.get("label", "هدف")),
			"color": group_spec.get("color", Color("#FB923C")) as Color,
			"icon": str(group_spec.get("icon", "⚔")),
			"priority": int(group_spec.get("priority", 2)),
		})

	if not _auto_enemy_cfg.is_empty() and _units_layer != null and is_instance_valid(_units_layer):
		var ef: String = str(_auto_enemy_cfg.get("faction", "ares"))
		var active_enemies: Array = []
		for ch: Node in _units_layer.get_children():
			if ch is Node2D and is_instance_valid(ch):
				var fv: Variant = ch.get("faction_id")
				if fv != null and str(fv).to_lower() == ef:
					active_enemies.append(ch)
		var ec_res: Dictionary = _compute_group_centroid(active_enemies)
		if bool(ec_res.get("valid", false)):
			candidates.append({
				"id": "auto_enemy_" + ef,
				"kind": "objective",
				"world_pos": ec_res["pos"] as Vector2,
				"label": str(_auto_enemy_cfg.get("label", "قوات معادية")),
				"color": _auto_enemy_cfg.get("color", Color("#EF4444")) as Color,
				"icon": str(_auto_enemy_cfg.get("icon", "⚔")),
				"priority": 3,
			})

	for alert: Dictionary in _attack_alerts:
		candidates.append({
			"id": str(alert.get("id", "attack")),
			"kind": "attack",
			"world_pos": alert.get("pos", Vector2.ZERO) as Vector2,
			"label": str(alert.get("label", "هجوم!")),
			"color": Color("#EF4444"),
			"icon": "⚠",
			"priority": 10,
		})

	for candidate: Dictionary in candidates:
		var wp: Vector2 = candidate["world_pos"] as Vector2
		var sp: Vector2 = _world_to_screen(wp, vp_size)
		if on_screen_rect.has_point(sp):
			continue
		var dir: Vector2 = sp - center
		if dir.length_squared() < 0.001:
			dir = Vector2.RIGHT
		var edge_pos: Vector2 = _clamp_ray_to_rect(center, dir.normalized(), edge_rect)
		var dist_m: int = maxi(1, int(round(wp.distance_to(_camera.global_position) / 16.0)))
		var pill_w: float = clampf(72.0 + float(str(candidate["label"]).length()) * 5.2, 86.0, 152.0)
		var pill_h: float = 26.0
		var pill_rect := Rect2(edge_pos - Vector2(pill_w * 0.5, pill_h * 0.5), Vector2(pill_w, pill_h))
		_rendered_indicators.append({
			"id": candidate["id"],
			"kind": candidate["kind"],
			"world_pos": wp,
			"edge_pos": edge_pos,
			"angle": dir.angle(),
			"label": candidate["label"],
			"color": candidate["color"],
			"icon": candidate["icon"],
			"priority": candidate["priority"],
			"distance_m": dist_m,
			"rect": pill_rect,
		})

	queue_redraw()


func _get_effective_viewport_size() -> Vector2:
	var s: Vector2 = get_viewport_rect().size
	if s.x < 100.0 or s.y < 100.0:
		return Vector2(1280.0, 720.0)
	return s


func _world_to_screen(world_pos: Vector2, vp_size: Vector2) -> Vector2:
	if _camera == null or not is_instance_valid(_camera):
		return vp_size * 0.5
	var z: Vector2 = _camera.zoom
	return (world_pos - _camera.global_position) * z + vp_size * 0.5


func _is_world_on_screen(world_pos: Vector2) -> bool:
	var vp_size: Vector2 = _get_effective_viewport_size()
	var on_screen_rect := Rect2(Vector2(24.0, 50.0), vp_size - Vector2(48.0, 100.0))
	return on_screen_rect.has_point(_world_to_screen(world_pos, vp_size))


func _clamp_ray_to_rect(origin: Vector2, dir: Vector2, rect: Rect2) -> Vector2:
	var t_min: float = 1e9
	if absf(dir.x) > 0.0001:
		var tx1: float = (rect.position.x - origin.x) / dir.x
		var tx2: float = (rect.end.x - origin.x) / dir.x
		if tx1 > 0.0:
			t_min = minf(t_min, tx1)
		if tx2 > 0.0:
			t_min = minf(t_min, tx2)
	if absf(dir.y) > 0.0001:
		var ty1: float = (rect.position.y - origin.y) / dir.y
		var ty2: float = (rect.end.y - origin.y) / dir.y
		if ty1 > 0.0:
			t_min = minf(t_min, ty1)
		if ty2 > 0.0:
			t_min = minf(t_min, ty2)
	if t_min >= 1e8:
		return rect.get_center()
	var p: Vector2 = origin + dir * t_min
	return Vector2(
		clampf(p.x, rect.position.x, rect.end.x),
		clampf(p.y, rect.position.y, rect.end.y)
	)


func _resolve_target_world_pos(target: Variant) -> Dictionary:
	if typeof(target) == TYPE_VECTOR2:
		return {"valid": true, "pos": target as Vector2}
	# فحص النوع عبر typeof() أولًا: استخدام `target is Node2D` على مرجع محرَّر
	# يرمي "Left operand of 'is' is a previously freed instance" قبل الوصول للتحقق.
	if typeof(target) != TYPE_OBJECT or not is_instance_valid(target):
		return {"valid": false}
	if not (target is Node2D):
		return {"valid": false}
	var n := target as Node2D
	if not n.is_inside_tree():
		return {"valid": false}
	var sb_v: Variant = n.get("is_in_standby")
	if sb_v is bool and bool(sb_v):
		return {"valid": false}
	# cspell:disable-next-line
	# محطات الاتصال المفعّلة (RelayState.ACTIVE == 3) لا تحتاج مؤشر هدف بعد التفعيل
	var relay_state_value: Variant = n.get("current_state")
	if relay_state_value is int and int(relay_state_value) == 3 and n.has_signal("relay_activated"):
		return {"valid": false}
	return {"valid": true, "pos": n.global_position}


func _compute_group_centroid(nodes: Array) -> Dictionary:
	var sum := Vector2.ZERO
	var count: int = 0
	for item: Variant in nodes:
		# typeof() قبل `is Node2D` لتفادي خطأ المراجع المحرَّرة داخل مصفوفات المجموعات
		if typeof(item) != TYPE_OBJECT or not is_instance_valid(item) or not (item is Node2D):
			continue
		var n := item as Node2D
		if not n.is_inside_tree():
			continue
		var sb_v: Variant = n.get("is_in_standby")
		if sb_v is bool and bool(sb_v):
			continue
		sum += n.global_position
		count += 1
	if count <= 0:
		return {"valid": false}
	return {"valid": true, "pos": sum / float(count)}


func _unhandled_input(event: InputEvent) -> void:
	if _rendered_indicators.is_empty():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var click_pos: Vector2 = mb.position
			for ind: Dictionary in _rendered_indicators:
				var r: Rect2 = (ind["rect"] as Rect2).grow(6.0)
				if r.has_point(click_pos):
					focus_indicator_by_id(str(ind["id"]))
					var vp: Viewport = get_viewport()
					if vp != null:
						vp.set_input_as_handled()
					return


func focus_indicator_by_id(id: String) -> bool:
	if _camera == null or not is_instance_valid(_camera):
		return false
	for ind: Dictionary in _rendered_indicators:
		if str(ind.get("id", "")) == id:
			var wp: Vector2 = ind["world_pos"] as Vector2
			_camera.call("focus_on", wp)
			UI_AUDIO.play_ui(self, "ui_click", -5.0)
			indicator_clicked.emit(id, wp)
			refresh_now()
			return true
	if _objective_markers.has(id):
		var res: Dictionary = _resolve_target_world_pos((_objective_markers[id] as Dictionary).get("target"))
		if bool(res.get("valid", false)):
			var wp2: Vector2 = res["pos"] as Vector2
			_camera.call("focus_on", wp2)
			UI_AUDIO.play_ui(self, "ui_click", -5.0)
			indicator_clicked.emit(id, wp2)
			refresh_now()
			return true
	if _group_markers.has(id):
		var group_result: Dictionary = _compute_group_centroid((_group_markers[id] as Dictionary).get("nodes", []) as Array)
		if bool(group_result.get("valid", false)):
			var wp3: Vector2 = group_result["pos"] as Vector2
			_camera.call("focus_on", wp3)
			UI_AUDIO.play_ui(self, "ui_click", -5.0)
			indicator_clicked.emit(id, wp3)
			refresh_now()
			return true
	return false


func get_offscreen_indicators() -> Array[Dictionary]:
	return _rendered_indicators.duplicate()


func get_offscreen_count() -> int:
	return _rendered_indicators.size()


func _draw() -> void:
	if _rendered_indicators.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	for ind: Dictionary in _rendered_indicators:
		var edge_pos: Vector2 = ind["edge_pos"] as Vector2
		var ang: float = float(ind["angle"])
		var col: Color = ind["color"] as Color
		var is_attack: bool = str(ind["kind"]) == "attack"
		var rect: Rect2 = ind["rect"] as Rect2
		var pulse_spd: float = 8.0 if is_attack else 3.8
		var pulse: float = 0.5 + 0.5 * sin(_pulse_time * pulse_spd)

		# cspell:disable-next-line
		# هالة نبض خلف الشارة
		var halo_col := Color(col.r, col.g, col.b, lerpf(0.14, 0.36, pulse))
		draw_rect(rect.grow(3.0 + pulse * 3.0), halo_col, false, 2.0)

		# cspell:disable-next-line
		# مثلث سهم التوجيه نحو الهدف خارج الكاميرا
		var dir := Vector2.from_angle(ang)
		var perp := Vector2(-dir.y, dir.x)
		var tip: Vector2 = edge_pos + dir * 24.0
		var b1: Vector2 = edge_pos + dir * 13.0 + perp * 7.5
		var b2: Vector2 = edge_pos + dir * 13.0 - perp * 7.5
		draw_colored_polygon(PackedVector2Array([tip, b1, b2]), col)
		draw_polyline(PackedVector2Array([tip, b1, b2, tip]), Color(1.0, 1.0, 1.0, 0.75), 1.2)

		# cspell:disable-next-line
		# البطاقة الرئيسية للمؤشر
		var bg_col := Color(0.14, 0.04, 0.05, 0.92) if is_attack else Color(0.04, 0.08, 0.16, 0.90)
		draw_rect(rect, bg_col, true)
		draw_rect(rect, col, false, 1.8)

		if font != null:
			var txt: String = "%s %s (%dm)" % [str(ind["icon"]), str(ind["label"]), int(ind["distance_m"])]
			var text_pos := Vector2(rect.position.x + 8.0, rect.position.y + 18.0)
			draw_string(font, text_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 14.0, 11, Color("#F8FAFC"))
