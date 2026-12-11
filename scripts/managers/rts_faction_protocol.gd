class_name RTSFactionProtocol
extends Node2D

# cspell:ignore elif floori stylebox minf maxf fmod ceili clampf lerpf
# cspell:disable
## نظام القدرات التكتيكية الفريد لكل فصيل (Faction Protocol — زر [F] أو شريط القيادة).
## • DEUS: ⚡ فرط المزامنة (إخراج فوري من STANDBY + استعادة sync_level + تسريع تبريد البطل)
## • ARES: 🔥 اندفاع حركي (موجة تعطيل + جري وزيادة السرعة والقوة للوحدات الحليفة)
## • GAIA: 🌿 التوازن الحيوي (ترميم جماعي فوري + تجدد حيوي مستمر للمباني والوحدات)
## • ORACLE: 🔮 الرؤية الكمّية (كشف كامل الخريطة عبر ضباب الحرب + تعطيل إلكتروني للأعداء)
## • PROMETHEUS: 🛡️ قبة النور (حقل حماية إيزومتري يعالج الحلفاء ويشوّش الأعداء داخله)
# cspell:enable

signal protocol_activated(faction_id: String, protocol_id: String, title_ar: String)
signal protocol_ready(faction_id: String)

const VFX := preload("res://scripts/managers/rts_visual_fx.gd")
const GAME_FEEL := preload("res://scripts/managers/rts_game_feel.gd")
const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")

# cspell:disable
const PROTOCOLS: Dictionary = {
	"deus": {
		"id": "sync_overclock",
		"title_ar": "فرط المزامنة",
		"short_ar": "⚡ فرط المزامنة",
		"desc_ar": "يُخرج الحلفاء من STANDBY فورًا ويستعيد +35% تزامن ويسرّع سلاح البطل [F]",
		"icon": "⚡",
		"color": Color("#00D4FF"),
		"cooldown": 28.0,
		"duration": 7.0,
		"sfx": "upgrade",
	},
	"ares": {
		"id": "kinetic_surge",
		"title_ar": "اندفاع حركي",
		"short_ar": "🔥 اندفاع حركي",
		"desc_ar": "صدمة تشتيت للأعداء القريبين + زيادة سرعة وقوة هجوم الوحدات الحليفة 6ث [F]",
		"icon": "🔥",
		"color": Color("#FB923C"),
		"cooldown": 26.0,
		"duration": 6.0,
		"sfx": "kinetic_push",
	},
	"gaia": {
		"id": "bio_equilibrium",
		"title_ar": "التوازن الحيوي",
		"short_ar": "🌿 التوازن الحيوي",
		"desc_ar": "ترميم فوري +45 تزامن لكل الوحدات والمباني الحليفة مع تجدد حيوي 6ث [F]",
		"icon": "🌿",
		"color": Color("#00FFA3"),
		"cooldown": 24.0,
		"duration": 6.0,
		"sfx": "light_barrier",
	},
	"oracle": {
		"id": "quantum_reveal",
		"title_ar": "الرؤية الكمّية",
		"short_ar": "🔮 الرؤية الكمّية",
		"desc_ar": "كشف كامل الخريطة عبر الرادار الكمّي وإصابة كل أعداء الساحة بتشويش إلكتروني [F]",
		"icon": "🔮",
		"color": Color("#B388FF"),
		"cooldown": 25.0,
		"duration": 8.0,
		"sfx": "logic_scramble",
	},
	"prometheus": {
		"id": "aegis_dome",
		"title_ar": "قبة النور",
		"short_ar": "🛡️ قبة النور",
		"desc_ar": "درع ضوئي إيزومتري (220px) يعالج الحلفاء ويشوّش الأعداء داخله 7ث [F]",
		"icon": "🛡️",
		"color": Color("#FFD740"),
		"cooldown": 30.0,
		"duration": 7.0,
		"sfx": "light_barrier",
	},
}
# cspell:enable

var faction_id: String = "deus"
var units_layer: Node2D = null
var buildings_layer: Node2D = null
var fog_of_war: Node2D = null
var camera_ref: Camera2D = null

var cooldown_remaining: float = 0.0
var active_remaining: float = 0.0

var _protocol_btn: Button = null
var _banner_panel: PanelContainer = null
var _banner_label: Label = null
var _banner_timer: float = 0.0

var _wave_timer: float = 0.0
var _wave_max: float = 0.65
var _wave_origin: Vector2 = Vector2.ZERO
var _wave_color: Color = Color("#00D4FF")

var _dome_active: bool = false
var _dome_center: Vector2 = Vector2.ZERO
var _dome_radius: float = 220.0
var _dome_pulse: float = 0.0

var _tick_accumulator: float = 0.0
var _ares_buffed_units: Array[Dictionary] = [] # {unit, original_disruption, original_run_speed_multiplier}
var _oracle_fog_sources: Array[Dictionary] = []


func _ready() -> void:
	z_index = 22


func configure(
	faction: String,
	target_units_layer: Node2D,
	target_buildings_layer: Node2D = null,
	target_fog: Node2D = null,
	target_camera: Camera2D = null
) -> void:
	units_layer = target_units_layer
	buildings_layer = target_buildings_layer
	fog_of_war = target_fog
	camera_ref = target_camera
	set_faction(faction)


func set_faction(new_faction_id: String) -> void:
	_clear_active_effects()
	var fid: String = new_faction_id.to_lower()
	faction_id = fid if PROTOCOLS.has(fid) else "deus"
	cooldown_remaining = 0.0
	active_remaining = 0.0
	_refresh_button_ui()


func get_protocol_spec() -> Dictionary:
	return PROTOCOLS.get(faction_id, PROTOCOLS["deus"]) as Dictionary


func can_activate() -> bool:
	return cooldown_remaining <= 0.0


func mount_ui(top_hbox: HBoxContainer, hud_root: Control) -> Button:
	if top_hbox != null and (_protocol_btn == null or not is_instance_valid(_protocol_btn)):
		_protocol_btn = Button.new()
		_protocol_btn.name = "FactionProtocolButton"
		_protocol_btn.focus_mode = Control.FOCUS_NONE
		DeusUiKit.style_button(_protocol_btn, 11)
		_protocol_btn.pressed.connect(func() -> void:
			if not activate_protocol():
				UI_AUDIO.play_ui(self, "ui_error", -4.0)
		)
		top_hbox.add_child(_protocol_btn)
		_refresh_button_ui()

	if hud_root != null and (_banner_panel == null or not is_instance_valid(_banner_panel)):
		_banner_panel = PanelContainer.new()
		_banner_panel.name = "ProtocolBanner"
		_banner_panel.visible = false
		_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_banner_panel.offset_left = -210.0
		_banner_panel.offset_top = 104.0
		_banner_panel.offset_right = 210.0
		_banner_panel.offset_bottom = 144.0
		hud_root.add_child(_banner_panel)

		_banner_label = Label.new()
		_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DeusUiKit.style_label(_banner_label, 14, DeusUiKit.C_ACCENT)
		_banner_panel.add_child(_banner_label)

	return _protocol_btn


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_F and not k.ctrl_pressed and not k.alt_pressed:
			if activate_protocol():
				get_viewport().set_input_as_handled()


func _find_focus_origin() -> Vector2:
	var tree: SceneTree = get_tree()
	if tree != null:
		var hero: Node2D = tree.get_first_node_in_group("deus_hero") as Node2D
		if hero != null and is_instance_valid(hero):
			return hero.global_position
	var allies: Array[Node2D] = _get_allied_units()
	if not allies.is_empty():
		return allies[0].global_position
	if camera_ref != null and is_instance_valid(camera_ref):
		return camera_ref.global_position
	return Vector2.ZERO


func _get_allied_units() -> Array[Node2D]:
	var out: Array[Node2D] = []
	var seen: Dictionary = {}
	if units_layer != null and is_instance_valid(units_layer):
		for child: Node in units_layer.get_children():
			if child is Node2D and is_instance_valid(child):
				var fid_v: Variant = child.get("faction_id")
				if fid_v != null and str(fid_v) == "deus":
					seen[child.get_instance_id()] = true
					out.append(child as Node2D)
	var tree: SceneTree = get_tree()
	if tree != null:
		for n: Node in tree.get_nodes_in_group("faction_deus"):
			if n is Node2D and is_instance_valid(n) and n.is_in_group("rts_units"):
				if not seen.has(n.get_instance_id()):
					seen[n.get_instance_id()] = true
					out.append(n as Node2D)
	return out


func _get_rival_units() -> Array[Node2D]:
	var out: Array[Node2D] = []
	var seen: Dictionary = {}
	if units_layer != null and is_instance_valid(units_layer):
		for child: Node in units_layer.get_children():
			if child is Node2D and is_instance_valid(child):
				var fid_v: Variant = child.get("faction_id")
				if fid_v != null and str(fid_v) != "deus" and not str(fid_v).is_empty():
					seen[child.get_instance_id()] = true
					out.append(child as Node2D)
	var tree: SceneTree = get_tree()
	if tree != null:
		for grp: String in ["faction_ares", "faction_gaia", "faction_oracle", "faction_prometheus"]:
			for n: Node in tree.get_nodes_in_group(grp):
				if n is Node2D and is_instance_valid(n) and n.is_in_group("rts_units"):
					if not seen.has(n.get_instance_id()):
						seen[n.get_instance_id()] = true
						out.append(n as Node2D)
	return out


func _get_allied_buildings() -> Array[Node2D]:
	var out: Array[Node2D] = []
	if buildings_layer != null and is_instance_valid(buildings_layer):
		for child: Node in buildings_layer.get_children():
			if child is Node2D and is_instance_valid(child) and child.has_method("repair_sync"):
				var fid_v: Variant = child.get("faction_id")
				if fid_v == null or str(fid_v) == "deus":
					out.append(child as Node2D)
	return out


func activate_protocol() -> bool:
	if not can_activate():
		return false
	var spec: Dictionary = get_protocol_spec()
	var col: Color = spec["color"] as Color
	var origin: Vector2 = _find_focus_origin()

	cooldown_remaining = float(spec["cooldown"])
	active_remaining = float(spec["duration"])
	_tick_accumulator = 0.0
	_wave_origin = origin
	_wave_color = col
	_wave_timer = _wave_max

	match faction_id:
		"deus":
			_apply_deus_overclock(col)
		"ares":
			_apply_ares_surge(origin, col)
		"gaia":
			_apply_gaia_equilibrium(col)
		"oracle":
			_apply_oracle_reveal(col)
		"prometheus":
			_dome_active = true
			_dome_center = origin
			_apply_prometheus_pulse(col)

	_play_protocol_feedback(spec, col)
	_refresh_button_ui()
	protocol_activated.emit(faction_id, str(spec["id"]), str(spec["title_ar"]))
	queue_redraw()
	return true


func _apply_deus_overclock(col: Color) -> void:
	for u: Node2D in _get_allied_units():
		if bool(u.get("is_in_standby")):
			if u.has_method("_exit_standby"):
				u.call("_exit_standby")
			else:
				u.set("is_in_standby", false)
				u.set("sync_level", float(u.get("max_sync")))
		elif u.has_method("restore_sync"):
			u.call("restore_sync", 35.0)
		elif u.get("sync_level") != null and u.get("max_sync") != null:
			u.set("sync_level", minf(float(u.get("max_sync")), float(u.get("sync_level")) + 35.0))
		VFX.spawn_standby_ring_burst(units_layer if units_layer != null else self, u.global_position, col)
	for b: Node2D in _get_allied_buildings():
		b.call("repair_sync", 25.0)


func _apply_ares_surge(origin: Vector2, col: Color) -> void:
	_revert_ares_buffs()
	for r: Node2D in _get_rival_units():
		if bool(r.get("is_in_standby")):
			continue
		if r.global_position.distance_to(origin) <= 320.0 and r.has_method("apply_sync_disruption"):
			r.call("apply_sync_disruption", 22.0)
			VFX.spawn_impact_burst(units_layer if units_layer != null else self, r.global_position, col, 10, 120.0)
	for u: Node2D in _get_allied_units():
		if bool(u.get("is_in_standby")):
			continue
		var entry: Dictionary = {
			"unit": u,
			"has_disruption": u.get("attack_disruption") != null,
			"original_disruption": float(u.get("attack_disruption")) if u.get("attack_disruption") != null else 0.0,
			"has_run_speed_multiplier": u.get("run_speed_multiplier") != null,
			"original_run_speed_multiplier": float(u.get("run_speed_multiplier")) if u.get("run_speed_multiplier") != null else 1.0,
		}
		if entry["has_disruption"]:
			u.set("attack_disruption", float(entry["original_disruption"]) * 1.30)
		if entry["has_run_speed_multiplier"]:
			u.set("run_speed_multiplier", float(entry["original_run_speed_multiplier"]) * 1.28)
		if u.has_method("set_run_mode"):
			u.call("set_run_mode", true)
		_ares_buffed_units.append(entry)


func _revert_ares_buffs() -> void:
	for entry: Dictionary in _ares_buffed_units:
		var u_v: Variant = entry.get("unit")
		if not is_instance_valid(u_v) or not (u_v is Node2D):
			continue
		var u: Node2D = u_v as Node2D
		if bool(entry.get("has_disruption", false)):
			u.set("attack_disruption", float(entry["original_disruption"]))
		if bool(entry.get("has_run_speed_multiplier", false)):
			u.set("run_speed_multiplier", float(entry["original_run_speed_multiplier"]))
	_ares_buffed_units.clear()


func _apply_gaia_equilibrium(col: Color) -> void:
	var fx_parent: Node = units_layer if units_layer != null else self
	for u: Node2D in _get_allied_units():
		if bool(u.get("is_in_standby")) and u.has_method("_exit_standby"):
			u.call("_exit_standby")
		elif u.has_method("restore_sync"):
			u.call("restore_sync", 45.0)
		elif u.get("sync_level") != null and u.get("max_sync") != null:
			u.set("sync_level", minf(float(u.get("max_sync")), float(u.get("sync_level")) + 45.0))
		VFX.spawn_standby_ring_burst(fx_parent, u.global_position, col)
		GAME_FEEL.show_float_number(fx_parent, u.global_position, 45.0, col, " 🌿")
	for b: Node2D in _get_allied_buildings():
		b.call("repair_sync", 45.0)


func _apply_oracle_reveal(col: Color) -> void:
	if fog_of_war != null and is_instance_valid(fog_of_war) and fog_of_war.has_method("refresh_visibility"):
		var map_sz: Vector2i = fog_of_war.get("map_size") as Vector2i
		var center_cell := Vector2i(
			floori(float(map_sz.x) * 0.5),
			floori(float(map_sz.y) * 0.5)
		)
		var rad: int = maxi(map_sz.x, map_sz.y) + 4
		_oracle_fog_sources = [{"cell": center_cell, "radius": rad}]
		fog_of_war.call("refresh_visibility", _oracle_fog_sources)

	var fx_parent: Node = units_layer if units_layer != null else self
	for r: Node2D in _get_rival_units():
		if bool(r.get("is_in_standby")):
			continue
		if r.has_method("apply_sync_disruption"):
			r.call("apply_sync_disruption", 18.0)
			VFX.spawn_impact_burst(fx_parent, r.global_position, col, 9, 100.0)


func _apply_prometheus_pulse(col: Color) -> void:
	var fx_parent: Node = units_layer if units_layer != null else self
	for u: Node2D in _get_allied_units():
		if u.global_position.distance_to(_dome_center) <= _dome_radius:
			if u.has_method("restore_sync"):
				u.call("restore_sync", 14.0)
			elif u.get("sync_level") != null and u.get("max_sync") != null:
				u.set("sync_level", minf(float(u.get("max_sync")), float(u.get("sync_level")) + 14.0))
			VFX.spawn_impact_burst(fx_parent, u.global_position, col, 5, 65.0)
	for r: Node2D in _get_rival_units():
		if bool(r.get("is_in_standby")):
			continue
		if r.global_position.distance_to(_dome_center) <= _dome_radius and r.has_method("apply_sync_disruption"):
			r.call("apply_sync_disruption", 12.0)


func _play_protocol_feedback(spec: Dictionary, col: Color) -> void:
	if camera_ref != null and is_instance_valid(camera_ref):
		GAME_FEEL.shake_camera(camera_ref, 5.5, 0.25)

	var tree: SceneTree = get_tree()
	if tree != null:
		var deck: Node = tree.get_first_node_in_group("rts_audio_deck")
		if deck != null and deck.has_method("play_sfx"):
			deck.call("play_sfx", str(spec.get("sfx", "upgrade")), 0.96, 1.04, 1.5)

	if _banner_panel != null and _banner_label != null:
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.03, 0.07, 0.14, 0.92)
		st.border_color = col
		st.set_border_width_all(2)
		st.set_corner_radius_all(8)
		_banner_panel.add_theme_stylebox_override("panel", st)
		# cspell:disable-next-line
		_banner_label.text = "%s — تم تفعيل البروتوكول!" % str(spec["short_ar"])
		_banner_label.add_theme_color_override("font_color", col)
		_banner_panel.visible = true
		_banner_timer = 2.4


func _clear_active_effects() -> void:
	_revert_ares_buffs()
	_dome_active = false
	_oracle_fog_sources.clear()


func _process(delta: float) -> void:
	var was_on_cd: bool = cooldown_remaining > 0.0
	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
		if was_on_cd and cooldown_remaining <= 0.0:
			UI_AUDIO.play_ui(self, "protocol_ready", -4.0)
			protocol_ready.emit(faction_id)
		_refresh_button_ui()

	if active_remaining > 0.0:
		active_remaining = maxf(0.0, active_remaining - delta)
		_tick_accumulator += delta
		if faction_id == "deus":
			var tree: SceneTree = get_tree()
			if tree != null:
				var hero: Node = tree.get_first_node_in_group("deus_hero")
				if hero != null and hero.get("_fire_cooldown") != null:
					hero.set("_fire_cooldown", maxf(0.0, float(hero.get("_fire_cooldown")) - delta * 0.8))
		if _tick_accumulator >= 1.0:
			_tick_accumulator -= 1.0
			if faction_id == "gaia":
				for u: Node2D in _get_allied_units():
					if u.has_method("restore_sync"):
						u.call("restore_sync", 8.0)
				for b: Node2D in _get_allied_buildings():
					b.call("repair_sync", 8.0)
			elif faction_id == "prometheus" and _dome_active:
				_apply_prometheus_pulse(Color("#FFD740"))
			elif faction_id == "oracle" and fog_of_war != null and not _oracle_fog_sources.is_empty():
				fog_of_war.call("refresh_visibility", _oracle_fog_sources)
		if active_remaining <= 0.0:
			_clear_active_effects()
			queue_redraw()

	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
		if _banner_timer <= 0.0 and _banner_panel != null:
			_banner_panel.visible = false

	if _wave_timer > 0.0:
		_wave_timer = maxf(0.0, _wave_timer - delta)
		queue_redraw()
	if _dome_active:
		_dome_pulse = fmod(_dome_pulse + delta * 3.2, TAU)
		queue_redraw()


func _refresh_button_ui() -> void:
	if _protocol_btn == null or not is_instance_valid(_protocol_btn):
		return
	var spec: Dictionary = get_protocol_spec()
	var col: Color = spec["color"] as Color
	_protocol_btn.tooltip_text = str(spec["desc_ar"])

	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.10, 0.19, 0.94) if can_activate() else Color(0.04, 0.06, 0.11, 0.78)
	st.border_color = col if can_activate() else Color(0.4, 0.48, 0.58, 0.55)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.content_margin_left = 8.0
	st.content_margin_right = 8.0
	_protocol_btn.add_theme_stylebox_override("normal", st)

	if can_activate():
		_protocol_btn.disabled = false
		_protocol_btn.text = "%s [F]" % str(spec["short_ar"])
		_protocol_btn.add_theme_color_override("font_color", col)
	else:
		_protocol_btn.disabled = true
		_protocol_btn.text = "%s (%dث)" % [str(spec["icon"]), ceili(cooldown_remaining)]
		_protocol_btn.add_theme_color_override("font_color", Color("#94A3B8"))


func _draw() -> void:
	if _wave_timer > 0.0:
		var t: float = 1.0 - clampf(_wave_timer / maxf(_wave_max, 0.01), 0.0, 1.0)
		var r: float = lerpf(24.0, 340.0, t)
		var a: float = 1.0 - t
		draw_set_transform(_wave_origin, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(_wave_color.r, _wave_color.g, _wave_color.b, a * 0.85), 4.5, true)
		draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, a * 0.55), 2.2, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _dome_active:
		var pulse_a: float = 0.14 + (sin(_dome_pulse) * 0.5 + 0.5) * 0.08
		draw_set_transform(_dome_center, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, _dome_radius, Color(1.0, 0.84, 0.25, pulse_a))
		draw_arc(Vector2.ZERO, _dome_radius, 0.0, TAU, 48, Color("#FFD740"), 3.0, true)
		draw_arc(Vector2.ZERO, _dome_radius * 0.85, _dome_pulse, _dome_pulse + PI, 24, Color(1.0, 0.96, 0.75, 0.55), 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
