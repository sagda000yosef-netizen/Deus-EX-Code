class_name RTSCyberWarfare
extends Node2D

# cspell:disable
## نظام الحرب الإلكترونية (Cyber Warfare — Phase 3 | GDD v1.0).
## يتيح للاعب 3 قدرات تكتيكية بتكلفة DATA ومدة تهدئة (Cooldown):
## 1) EMP Disrupt [Z]: تعطيل مؤقت لوحدات العدو + تشويش إلكتروني على الجوامر/المباني.
## 2) Deep Scan [X]: كشف ضباب الحرب والوحدات المخفية (Cloaked) في قطاع مستهدف.
## 3) Neural Override [C]: سيطرة مؤقتة على وحدة معادية وتحويل ولائها لفصيل اللاعب.

signal ability_cast(ability_id: String, world_pos: Vector2, affected_count: int)
signal targeting_changed(ability_id: String)
signal status_message(msg: String)

const LANG := preload("res://scripts/core/rts_language.gd")
const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")

const ABILITIES: Dictionary = {
	"emp_disrupt": {
		"cost_data": 25,
		"cooldown": 18.0,
		"radius": 190.0,
		"duration": 5.0,
		"hotkey": "Z",
		"keycode": KEY_Z,
		"icon": "⚡",
		"name_en": "EMP Disrupt",
		"name_ar": "نبضة EMP",
		"color": Color("#38BDF8"),
	},
	"deep_scan": {
		"cost_data": 15,
		"cooldown": 14.0,
		"radius": 280.0,
		"radius_cells": 6,
		"duration": 8.0,
		"hotkey": "X",
		"keycode": KEY_X,
		"icon": "📡",
		"name_en": "Deep Scan",
		"name_ar": "مسح عميق",
		"color": Color("#00FFA3"),
	},
	"neural_override": {
		"cost_data": 40,
		"cooldown": 30.0,
		"radius": 220.0,
		"duration": 8.0,
		"hotkey": "C",
		"keycode": KEY_C,
		"icon": "🧠",
		"name_en": "Neural Override",
		"name_ar": "اختراق عصبي",
		"color": Color("#F472B6"),
	},
}

const ABILITY_ORDER: Array[String] = ["emp_disrupt", "deep_scan", "neural_override"]

var player_faction: String = "deus"
var economy: Node = null
var iso_map: Node2D = null
var units_layer: Node2D = null
var buildings_layer: Node2D = null
var fog_of_war: Node2D = null
var camera_ref: Camera2D = null
var cooldown_mult: float = 1.0
var cost_mult: float = 1.0

var _cooldowns: Dictionary = {
	"emp_disrupt": 0.0,
	"deep_scan": 0.0,
	"neural_override": 0.0,
}
var _pending_ability: String = ""
var _hover_world: Vector2 = Vector2.ZERO
var _active_scans: Array[Dictionary] = [] # {world_pos, cell, radius_cells, remaining, color, radius}
var _pulse_fx: Array[Dictionary] = [] # {world_pos, radius, color, age, max_age}
var _buttons: Dictionary = {} # ability_id -> Button
var _bar_panel: PanelContainer = null
var _toggle_btn: Button = null
var _lang_cb: Callable = Callable()


func _ready() -> void:
	z_index = 25


func _exit_tree() -> void:
	if _lang_cb.is_valid():
		LANG.unsubscribe(_lang_cb)
		_lang_cb = Callable()


func configure(cfg: Dictionary) -> void:
	player_faction = str(cfg.get("player_faction", "deus")).to_lower()
	economy = cfg.get("economy") as Node
	iso_map = cfg.get("iso_map") as Node2D
	units_layer = cfg.get("units_layer") as Node2D
	buildings_layer = cfg.get("buildings_layer") as Node2D
	fog_of_war = cfg.get("fog_of_war") as Node2D
	camera_ref = cfg.get("camera") as Camera2D
	_pending_ability = ""
	for k: String in ABILITY_ORDER:
		_cooldowns[k] = 0.0
	_active_scans.clear()
	_refresh_buttons()


func set_rpg_modifiers(cd_mult: float, c_mult: float) -> void:
	cooldown_mult = clampf(cd_mult, 0.5, 1.5)
	cost_mult = clampf(c_mult, 0.5, 1.5)
	_refresh_buttons()


func _effective_cost(spec: Dictionary) -> int:
	return maxi(1, int(round(float(spec.get("cost_data", 0)) * cost_mult)))


func _effective_cooldown(spec: Dictionary) -> float:
	return maxf(2.0, float(spec.get("cooldown", 15.0)) * cooldown_mult)


func get_pending_ability() -> String:
	return _pending_ability


func set_pending_ability(ability_id: String) -> void:
	if ability_id.is_empty():
		if not _pending_ability.is_empty():
			_pending_ability = ""
			targeting_changed.emit("")
			queue_redraw()
		return
	var chk: Dictionary = can_cast(ability_id)
	if not bool(chk.get("ok", false)):
		_emit_cannot_cast(ability_id, str(chk.get("reason", "")))
		return
	_pending_ability = ability_id
	targeting_changed.emit(ability_id)
	var spec: Dictionary = ABILITIES[ability_id] as Dictionary
	var ab_name: String = LANG.pick(str(spec["name_en"]), str(spec["name_ar"]))
	status_message.emit(LANG.pick(
		"🎯 Select target on map for %s (Right-Click to cancel)" % ab_name,
		"🎯 اختر نقطة على الخريطة لتنفيذ %s (كليك يمين للإلغاء)" % ab_name
	))
	queue_redraw()


func can_cast(ability_id: String) -> Dictionary:
	if not ABILITIES.has(ability_id):
		return {"ok": false, "reason": "unknown"}
	var cd: float = float(_cooldowns.get(ability_id, 0.0))
	if cd > 0.0:
		return {"ok": false, "reason": "cooldown", "cooldown": cd}
	var spec: Dictionary = ABILITIES[ability_id] as Dictionary
	var cost: int = _effective_cost(spec)
	if economy != null and economy.has_method("can_afford_data") and not bool(economy.call("can_afford_data", cost)):
		return {"ok": false, "reason": "insufficient_data", "cost": cost}
	return {"ok": true, "reason": ""}


func get_cooldown_remaining(ability_id: String) -> float:
	return float(_cooldowns.get(ability_id, 0.0))


func get_active_scan_sources() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in _active_scans:
		if iso_map != null:
			out.append({"cell": s.get("cell", Vector2i.ZERO), "radius": int(s.get("radius_cells", 6))})
	return out


func cast_ability(ability_id: String, world_pos: Vector2) -> Dictionary:
	var chk: Dictionary = can_cast(ability_id)
	if not bool(chk.get("ok", false)):
		_emit_cannot_cast(ability_id, str(chk.get("reason", "")))
		return {"ok": false, "reason": str(chk.get("reason", "")), "affected_count": 0}

	var spec: Dictionary = ABILITIES[ability_id] as Dictionary
	var cost: int = _effective_cost(spec)
	if economy != null and economy.has_method("spend_data"):
		if not bool(economy.call("spend_data", cost)):
			return {"ok": false, "reason": "insufficient_data", "affected_count": 0}

	var cd_val: float = _effective_cooldown(spec)
	var radius: float = float(spec.get("radius", 180.0))
	var duration: float = float(spec.get("duration", 5.0))
	var col: Color = spec.get("color", Color("#38BDF8")) as Color
	var affected: int = 0

	if ability_id == "emp_disrupt":
		affected = _execute_emp_disrupt(world_pos, radius, duration)
	elif ability_id == "deep_scan":
		affected = _execute_deep_scan(world_pos, radius, int(spec.get("radius_cells", 6)), duration, col)
	elif ability_id == "neural_override":
		affected = _execute_neural_override(world_pos, radius, duration)
		if affected <= 0:
			# إرجاع التكلفة إذا لم توجد وحدة صالحة ضمن النطاق
			if economy != null and economy.has_method("add_data"):
				economy.call("add_data", cost)
			_pending_ability = ""
			targeting_changed.emit("")
			status_message.emit(LANG.pick(
				"⚠️ No active enemy unit inside Neural Override radius (DATA refunded)",
				"⚠️ لا توجد وحدة عدو نشطة داخل نطاق الاختراق العصبي (تم استرداد DATA)"
			))
			_refresh_buttons()
			queue_redraw()
			return {"ok": false, "reason": "no_target", "affected_count": 0}

	_cooldowns[ability_id] = cd_val
	_pending_ability = ""
	targeting_changed.emit("")
	_pulse_fx.append({"world_pos": world_pos, "radius": radius, "color": col, "age": 0.0, "max_age": 0.75})

	var ab_name: String = LANG.pick(str(spec["name_en"]), str(spec["name_ar"]))
	status_message.emit(LANG.pick(
		"%s %s deployed (%d targets)" % [str(spec["icon"]), ab_name, affected],
		"%s تم تفعيل %s (%d أهداف)" % [str(spec["icon"]), ab_name, affected]
	))
	_play_sfx("logic_scramble" if ability_id != "deep_scan" else "upgrade", world_pos)
	ability_cast.emit(ability_id, world_pos, affected)
	_refresh_buttons()
	queue_redraw()
	return {"ok": true, "reason": "", "affected_count": affected}


func _execute_emp_disrupt(world_pos: Vector2, radius: float, duration: float) -> int:
	var affected: int = 0
	for u: Node2D in _iter_hostile_nodes(units_layer):
		if u.global_position.distance_to(world_pos) <= radius:
			if u.has_method("apply_emp_disable"):
				u.call("apply_emp_disable", duration)
				affected += 1
			elif u.has_method("apply_sync_disruption"):
				u.call("apply_sync_disruption", 30.0)
				affected += 1
	for b: Node2D in _iter_hostile_nodes(buildings_layer):
		if b.global_position.distance_to(world_pos) <= radius and b.has_method("apply_sync_disruption"):
			b.call("apply_sync_disruption", 25.0)
			affected += 1
	return affected


func _execute_deep_scan(world_pos: Vector2, radius: float, radius_cells: int, duration: float, col: Color) -> int:
	var cell: Vector2i = Vector2i(10, 10)
	if iso_map != null and iso_map.has_method("world_to_cell"):
		cell = iso_map.call("world_to_cell", world_pos)
	_active_scans.append({
		"world_pos": world_pos,
		"cell": cell,
		"radius_cells": radius_cells,
		"radius": radius,
		"remaining": duration,
		"color": col,
	})
	var revealed: int = 1
	for u: Node2D in _iter_hostile_nodes(units_layer):
		if u.global_position.distance_to(world_pos) <= radius:
			u.visible = true
			if u.has_method("reveal_from_cloak"):
				u.call("reveal_from_cloak", duration)
			revealed += 1
	return revealed


func _execute_neural_override(world_pos: Vector2, radius: float, duration: float) -> int:
	var best_unit: Node2D = null
	var best_dist: float = radius
	for u: Node2D in _iter_hostile_nodes(units_layer):
		if not u.has_method("apply_neural_override"):
			continue
		var d: float = u.global_position.distance_to(world_pos)
		if d <= best_dist:
			best_dist = d
			best_unit = u
	if best_unit == null:
		return 0
	if bool(best_unit.call("apply_neural_override", player_faction, duration)):
		return 1
	return 0


func _iter_hostile_nodes(layer: Node2D) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if layer == null or not is_instance_valid(layer):
		return out
	for child: Node in layer.get_children():
		if not (child is Node2D) or not is_instance_valid(child):
			continue
		var fv: Variant = child.get("faction_id")
		if fv == null or str(fv) == player_faction:
			continue
		var sb: Variant = child.get("is_in_standby")
		if sb != null and bool(sb):
			continue
		out.append(child as Node2D)
	return out


func mount_ui(hud_root: Control, bottom_offset: float = -82.0) -> PanelContainer:
	if hud_root == null:
		return null
	if _bar_panel != null and is_instance_valid(_bar_panel):
		return _bar_panel

	var resolved_bottom: float = maxf(bottom_offset, -82.0)
	_bar_panel = PanelContainer.new()
	_bar_panel.name = "CyberWarfareBar"
	_bar_panel.visible = false
	_bar_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_bar_panel.offset_left = 242.0
	_bar_panel.offset_top = resolved_bottom - 34.0
	_bar_panel.offset_right = 647.0
	_bar_panel.offset_bottom = resolved_bottom

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.07, 0.16, 0.88)
	sb.border_color = Color(0.22, 0.74, 0.97, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	_bar_panel.add_theme_stylebox_override("panel", sb)
	hud_root.add_child(_bar_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	_bar_panel.add_child(hbox)

	_buttons.clear()
	for ab_id: String in ABILITY_ORDER:
		var btn := Button.new()
		btn.name = "CyberBtn_" + ab_id
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void: set_pending_ability(ab_id))
		hbox.add_child(btn)
		_buttons[ab_id] = btn

	_toggle_btn = Button.new()
	_toggle_btn.name = "CyberWarfareToggleButton"
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_toggle_btn.offset_left = 242.0
	_toggle_btn.offset_right = 352.0
	_toggle_btn.offset_top = -38.0
	_toggle_btn.offset_bottom = -10.0
	_toggle_btn.add_theme_font_size_override("font_size", 11)
	_toggle_btn.pressed.connect(func() -> void:
		if _bar_panel != null and is_instance_valid(_bar_panel):
			_bar_panel.visible = not _bar_panel.visible
			_refresh_toggle_text()
	)
	hud_root.add_child(_toggle_btn)

	if not _lang_cb.is_valid():
		_lang_cb = func(_l: String) -> void:
			_refresh_buttons()
			_refresh_toggle_text()
			if _bar_panel != null and is_instance_valid(_bar_panel):
				LANG.apply_direction(_bar_panel)
		LANG.subscribe(_lang_cb)
	LANG.apply_direction(_bar_panel)
	_refresh_buttons()
	_refresh_toggle_text()
	return _bar_panel


func _refresh_toggle_text() -> void:
	if _toggle_btn == null or not is_instance_valid(_toggle_btn):
		return
	var open: bool = _bar_panel != null and _bar_panel.visible
	_toggle_btn.text = LANG.pick(
		"⚡ Cyber ▾" if open else "⚡ Cyber ▴",
		"⚡ سيبر ▾" if open else "⚡ سيبر ▴"
	)


func _process(delta: float) -> void:
	var dirty_ui: bool = false
	for ab_id: String in ABILITY_ORDER:
		var cd: float = float(_cooldowns.get(ab_id, 0.0))
		if cd > 0.0:
			_cooldowns[ab_id] = maxf(0.0, cd - delta)
			dirty_ui = true

	for i: int in range(_active_scans.size() - 1, -1, -1):
		var sc: Dictionary = _active_scans[i]
		var rem: float = float(sc.get("remaining", 0.0)) - delta
		if rem <= 0.0:
			_active_scans.remove_at(i)
		else:
			sc["remaining"] = rem

	for j: int in range(_pulse_fx.size() - 1, -1, -1):
		var pf: Dictionary = _pulse_fx[j]
		var age: float = float(pf.get("age", 0.0)) + delta
		if age >= float(pf.get("max_age", 0.75)):
			_pulse_fx.remove_at(j)
		else:
			pf["age"] = age

	if dirty_ui:
		_refresh_buttons()
	if not _active_scans.is_empty() or not _pulse_fx.is_empty() or not _pending_ability.is_empty():
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and not k.ctrl_pressed and not k.alt_pressed:
			if k.keycode == KEY_ESCAPE and not _pending_ability.is_empty():
				set_pending_ability("")
				get_viewport().set_input_as_handled()
				return
			for ab_id: String in ABILITY_ORDER:
				var spec: Dictionary = ABILITIES[ab_id] as Dictionary
				if k.keycode == int(spec.get("keycode", 0)):
					set_pending_ability(ab_id)
					get_viewport().set_input_as_handled()
					return
	elif not _pending_ability.is_empty():
		if event is InputEventMouseMotion:
			_hover_world = get_global_mouse_position()
			queue_redraw()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				set_pending_ability("")
				get_viewport().set_input_as_handled()
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_hover_world = get_global_mouse_position()
				cast_ability(_pending_ability, _hover_world)
				get_viewport().set_input_as_handled()


func _draw() -> void:
	for pf: Dictionary in _pulse_fx:
		var t: float = clampf(float(pf["age"]) / maxf(float(pf["max_age"]), 0.01), 0.0, 1.0)
		var col: Color = pf["color"] as Color
		var wp: Vector2 = pf["world_pos"] as Vector2
		var r: float = lerpf(24.0, float(pf["radius"]), t)
		draw_set_transform(wp, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 42, Color(col.r, col.g, col.b, 1.0 - t), 3.4)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for sc: Dictionary in _active_scans:
		var scol: Color = sc["color"] as Color
		var swp: Vector2 = sc["world_pos"] as Vector2
		var sr: float = float(sc.get("radius", 240.0))
		draw_set_transform(swp, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, sr * 0.65, Color(scol.r, scol.g, scol.b, 0.08))
		draw_arc(Vector2.ZERO, sr * 0.65, 0.0, TAU, 36, Color(scol.r, scol.g, scol.b, 0.55), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not _pending_ability.is_empty() and ABILITIES.has(_pending_ability):
		var spec: Dictionary = ABILITIES[_pending_ability] as Dictionary
		var pcol: Color = spec["color"] as Color
		var pr: float = float(spec.get("radius", 180.0))
		draw_set_transform(_hover_world, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, pr, Color(pcol.r, pcol.g, pcol.b, 0.10))
		draw_arc(Vector2.ZERO, pr, 0.0, TAU, 42, Color(pcol.r, pcol.g, pcol.b, 0.85), 2.4)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _refresh_buttons() -> void:
	for ab_id: String in ABILITY_ORDER:
		var btn: Button = _buttons.get(ab_id) as Button
		if btn == null or not is_instance_valid(btn):
			continue
		var spec: Dictionary = ABILITIES[ab_id] as Dictionary
		var cost: int = _effective_cost(spec)
		var cd: float = float(_cooldowns.get(ab_id, 0.0))
		var hk: String = str(spec.get("hotkey", ""))
		var icon: String = str(spec.get("icon", ""))
		var label_str: String = LANG.pick(str(spec["name_en"]), str(spec["name_ar"]))
		if cd > 0.0:
			btn.text = "%s %s (%.0fs)" % [icon, label_str, ceilf(cd)]
		else:
			btn.text = "%s [%s] %s (%d💾)" % [icon, hk, label_str, cost]
		var chk: Dictionary = can_cast(ab_id)
		btn.disabled = not bool(chk.get("ok", false))
		if _pending_ability == ab_id:
			btn.modulate = Color("#FDE047")
		else:
			btn.modulate = Color.WHITE


func _emit_cannot_cast(ability_id: String, reason: String) -> void:
	var spec: Dictionary = ABILITIES.get(ability_id, {}) as Dictionary
	var ab_name: String = LANG.pick(str(spec.get("name_en", ability_id)), str(spec.get("name_ar", ability_id)))
	if reason == "cooldown":
		status_message.emit(LANG.pick(
			"⏳ %s recharging (%.0fs)" % [ab_name, ceilf(float(_cooldowns.get(ability_id, 0.0)))],
			"⏳ %s قيد إعادة الشحن (%.0fث)" % [ab_name, ceilf(float(_cooldowns.get(ability_id, 0.0)))]
		))
	elif reason == "insufficient_data":
		var need_cost: int = _effective_cost(spec)
		status_message.emit(LANG.pick(
			"💾 Need %d DATA for %s" % [need_cost, ab_name],
			"💾 يلزم %d DATA لتفعيل %s" % [need_cost, ab_name]
		))
	_play_sfx("ui_error", Vector2.ZERO)


func _play_sfx(sfx_id: String, world_pos: Vector2) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var deck: Node = tree.get_first_node_in_group("rts_audio_deck")
	if deck != null:
		if world_pos != Vector2.ZERO and deck.has_method("play_sfx_at"):
			deck.call("play_sfx_at", sfx_id, world_pos)
		elif deck.has_method("play_sfx"):
			deck.call("play_sfx", sfx_id)
	elif sfx_id == "ui_error":
		UI_AUDIO.play_ui(self, "ui_error", -4.0)
