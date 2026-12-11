class_name RTSArenaMechanics
extends Node2D

## وحدة ميكانيكيات الساحات الست الجديدة كليًا:
## 1. bio_dome_sanctuary       — جسور جذور متبدلة في A* + ينبوعا استشفاء sync_level
## 2. orbital_prism_observatory — مناطق تنبؤ مسبق محذّرة + 3 مرايا منشور عاكسة
## 3. maglev_sky_viaducts      — قطار طاقة مغناطيسي دوري + محطة تحويل المسار
## 4. silent_vault_catacombs   — نبضات تعمية كهرومغناطيسية + بوابتا تشفير قابلتان للفتح
## 5. geothermal_rift_foundry  — فوهات ضغط حراري دورية + صمامات تبريد تمنح ALLOYS
## 6. cyber_root_citadel       — مولّدان حيويان يحميان حلقات القلعة ويُسرّعان استشفاء المدافعين

signal mechanic_alert(message_ar: String)

const THEATER_DIPLO := preload("res://scripts/core/rts_theater_diplomacy.gd")

var iso_map: Node2D = null
var units_layer: Node2D = null
var economy: Node = null
var arena_id: String = "bio_dome_sanctuary"
var player_faction_id: String = "deus"
var primary_rival_id: String = "ares"
var player_color: Color = Color("#00FFA3")
var rival_color: Color = Color("#38BDF8")
@export var pace_multiplier: float = 1.0

var _anchors: Dictionary = {}
var _mech_data: Dictionary = {}
var _phase: float = 0.0
var _hud_status_ar: String = ""
var _spring_timer: float = 0.0
var _redraw_timer: float = 0.0

# 1. Bio-Dome
var _bridge_a_open: bool = true
var _bridge_timer: float = 24.0
var _bridge_warned: bool = false

# 2. Orbital Prism
var _predict_timer: float = 7.0
var _predict_warning_active: bool = false
var _predict_world_targets: Array[Vector2] = []
var _prism_owners: Array[String] = ["neutral", "neutral", "neutral"]
var _prism_fire_timer: float = 5.0

# 3. Maglev Sky-Viaducts
var _maglev_timer: float = 20.0
var _maglev_warning: bool = false
var _maglev_diverted: bool = false
var _maglev_sweep_x: float = -1.0
var _maglev_hit_done: bool = false

# 4. Silent Vault Catacombs
var _emp_timer: float = 13.0
var _emp_active_timer: float = 0.0
var _emp_center_world: Vector2 = Vector2.ZERO
var _gate_progress: Array[float] = [0.0, 0.0]
var _gate_opened: Array[bool] = [false, false]

# 5. Geothermal Rift Foundry
var _vent_timer: float = 12.0
var _vent_active_timer: float = 0.0
var _vent_warning: bool = false
var _valve_income_timer: float = 5.0
var _valve_captured: Array[bool] = [false, false, false]

# 6. Cyber-Root Citadel
var _gen_disabled: Array[bool] = [false, false]
var _gen_progress: Array[float] = [0.0, 0.0]


func setup(p_iso_map: Node2D, p_units_layer: Node2D, p_economy: Node, p_arena_id: String, p_player_col: Color, p_rival_col: Color) -> void:
	iso_map = p_iso_map
	units_layer = p_units_layer
	economy = p_economy
	arena_id = p_arena_id
	player_color = p_player_col
	rival_color = p_rival_col
	z_index = 4
	_reset_state()


func _reset_state() -> void:
	if iso_map == null or not iso_map.has_method("get_arena_anchors"):
		return
	_anchors = iso_map.call("get_arena_anchors") as Dictionary
	_mech_data = _anchors.get("mechanic_data", {}) as Dictionary
	_phase = 0.0

	_bridge_a_open = true
	_bridge_timer = 45.0
	_bridge_warned = false

	_predict_timer = 18.0
	_predict_warning_active = false
	_predict_world_targets.clear()
	_prism_owners = ["neutral", "neutral", "neutral"]
	_prism_fire_timer = 8.0

	_maglev_timer = 38.0
	_maglev_warning = false
	_maglev_diverted = false
	_maglev_sweep_x = -1.0
	_maglev_hit_done = false

	_emp_timer = 28.0
	_emp_active_timer = 0.0
	_emp_center_world = iso_map.call("cell_to_world", Vector2i(14, 13))
	_gate_progress = [0.0, 0.0]
	_gate_opened = [false, false]

	_vent_timer = 26.0
	_vent_active_timer = 0.0
	_vent_warning = false
	_valve_income_timer = 6.0
	_valve_captured = [false, false, false]

	_gen_disabled = [false, false]
	_gen_progress = [0.0, 0.0]

	# تطبيق الحالة الابتدائية لخلايا الملاحة الديناميكية
	match arena_id:
		"bio_dome_sanctuary":
			_apply_bio_bridges(true)
			_hud_status_ar = "🌿 جسر الشمال مفتوح | الينابيع تستعيد sync"
		"orbital_prism_observatory":
			_hud_status_ar = "🔮 مراقبة نبضات التنبؤ | المرايا: 0/3"
		"maglev_sky_viaducts":
			_hud_status_ar = "🚄 مسار القطار: الخط الأوسط (38ث)"
		"silent_vault_catacombs":
			_set_vault_gate(0, false)
			_set_vault_gate(1, false)
			_hud_status_ar = "🔐 بوابات الأرشيف مغلقة (0/2)"
		"geothermal_rift_foundry":
			_hud_status_ar = "🌋 الفوهات هادئة | الصمامات: 0/3"
		"cyber_root_citadel":
			_hud_status_ar = "🛡️ حلقات القلعة نشطة | المولدات العاملة: 2"
	queue_redraw()


func get_mechanic_status_ar() -> String:
	return _hud_status_ar


func toggle_bio_bridges() -> void:
	_apply_bio_bridges(not _bridge_a_open)


func _apply_bio_bridges(open_a: bool) -> void:
	_bridge_a_open = open_a
	if iso_map == null or not iso_map.has_method("set_dynamic_cells_open"):
		return
	var bridge_a: Array[Vector2i] = _to_cell_array(_mech_data.get("bridge_a", []))
	var bridge_b: Array[Vector2i] = _to_cell_array(_mech_data.get("bridge_b", []))
	iso_map.call("set_dynamic_cells_open", bridge_a, open_a)
	iso_map.call("set_dynamic_cells_open", bridge_b, not open_a)


func _set_vault_gate(gate_idx: int, open_state: bool) -> void:
	if iso_map == null or not iso_map.has_method("set_dynamic_cells_open"):
		return
	var key: String = "gate_a" if gate_idx == 0 else "gate_b"
	var cells: Array[Vector2i] = _to_cell_array(_mech_data.get(key, []))
	iso_map.call("set_dynamic_cells_open", cells, open_state)


func _to_cell_array(raw: Variant) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Vector2i:
				out.append(item as Vector2i)
	return out


func _get_active_units(faction_filter: String = "") -> Array[Node2D]:
	var out: Array[Node2D] = []
	if units_layer == null:
		return out
	for ch: Node in units_layer.get_children():
		if not (ch is Node2D) or not is_instance_valid(ch):
			continue
		if not ch.is_in_group("rts_units"):
			continue
		if not faction_filter.is_empty() and str(ch.get("faction_id")) != faction_filter:
			continue
		out.append(ch as Node2D)
	return out


func _get_hostile_units() -> Array[Node2D]:
	var out: Array[Node2D] = []
	var tree: SceneTree = get_tree()
	for u: Node2D in _get_active_units():
		var fid: String = str(u.get("faction_id"))
		if fid == player_faction_id:
			continue
		if THEATER_DIPLO.are_factions_hostile_in_tree(tree, player_faction_id, fid):
			out.append(u)
	return out


func _process(delta: float) -> void:
	var eff_dt: float = delta * maxf(pace_multiplier, 0.0)
	if eff_dt <= 0.0:
		return
	_phase = fmod(_phase + eff_dt * 2.4, TAU)
	if iso_map == null or units_layer == null:
		return
	match arena_id:
		"bio_dome_sanctuary":
			_tick_bio_dome(eff_dt)
		"orbital_prism_observatory":
			_tick_orbital_prism(eff_dt)
		"maglev_sky_viaducts":
			_tick_maglev(eff_dt)
		"silent_vault_catacombs":
			_tick_silent_vault(eff_dt)
		"geothermal_rift_foundry":
			_tick_geothermal(eff_dt)
		"cyber_root_citadel":
			_tick_cyber_citadel(eff_dt)
	_redraw_timer += eff_dt
	if _redraw_timer >= 0.06:
		_redraw_timer = 0.0
		queue_redraw()


func _tick_bio_dome(delta: float) -> void:
	_bridge_timer -= delta
	if _bridge_timer <= 8.0 and not _bridge_warned:
		_bridge_warned = true
		mechanic_alert.emit("🌿 تحذير: جذور القبة تتبدل خلال 8 ثوانٍ — سيتم تحديث المسارات!")
	if _bridge_timer <= 0.0:
		_bridge_timer = 45.0
		_bridge_warned = false
		_apply_bio_bridges(not _bridge_a_open)
		mechanic_alert.emit("🌿 انفتح %s وانغلق الجسر المقابل (تحديث A*)." % ("جسر الشمال" if _bridge_a_open else "جسر الجنوب"))

	_spring_timer += delta
	if _spring_timer >= 0.20:
		var heal_dt: float = _spring_timer
		_spring_timer = 0.0
		var springs: Array[Vector2i] = _to_cell_array(_mech_data.get("springs", []))
		if not springs.is_empty():
			var act_u: Array[Node2D] = _get_active_units()
			for sc: Vector2i in springs:
				var wp: Vector2 = iso_map.call("cell_to_world", sc)
				for u: Node2D in act_u:
					if u.global_position.distance_to(wp) <= 88.0 and u.has_method("restore_sync"):
						u.call("restore_sync", 7.0 * heal_dt)

	_hud_status_ar = "🌿 الجسر النشط: %s (%dث) | ينابيع الاستشفاء فعالة" % [
		"الشمالي" if _bridge_a_open else "الجنوبي", ceili(maxf(0.0, _bridge_timer))
	]


func _tick_orbital_prism(delta: float) -> void:
	_predict_timer -= delta
	if not _predict_warning_active and _predict_timer <= 5.0:
		_predict_warning_active = true
		_predict_world_targets.clear()
		var pool: Array[Vector2i] = _to_cell_array(_mech_data.get("prediction_pool", []))
		for p_unit: Node2D in _get_active_units(player_faction_id):
			if not bool(p_unit.get("is_in_standby")) and _predict_world_targets.size() < 2:
				_predict_world_targets.append(p_unit.global_position)
		if _predict_world_targets.is_empty() and not pool.is_empty():
			_predict_world_targets.append(iso_map.call("cell_to_world", pool[0]))
		mechanic_alert.emit("🔮 إنذار تنبؤ مسبق! ابتعد عن الدوائر المضيئة خلال 5 ثوانٍ!")

	if _predict_timer <= 0.0:
		_predict_timer = 20.0
		_predict_warning_active = false
		for tp: Vector2 in _predict_world_targets:
			for u: Node2D in _get_active_units(player_faction_id):
				if u.global_position.distance_to(tp) <= 84.0 and u.has_method("apply_sync_disruption"):
					u.call("apply_sync_disruption", 22.0)
		_predict_world_targets.clear()

	# المرايا الثلاث: تتحول لصف اللاعب وتطلق شعاعًا عاكسًا نحو أقرب منافس
	var prisms: Array[Vector2i] = _to_cell_array(_mech_data.get("prisms", []))
	var p_units: Array[Node2D] = _get_active_units(player_faction_id)
	var r_units: Array[Node2D] = _get_hostile_units()
	var active_count: int = 0
	for idx: int in range(mini(prisms.size(), _prism_owners.size())):
		var pp: Vector2 = iso_map.call("cell_to_world", prisms[idx])
		for pu: Node2D in p_units:
			if not bool(pu.get("is_in_standby")) and pu.global_position.distance_to(pp) <= 78.0:
				if _prism_owners[idx] != "player":
					_prism_owners[idx] = "player"
					mechanic_alert.emit("🪞 تم تفعيل مرآة المنشور #%d لعكس أشعة المرصد!" % (idx + 1))
				break
		if _prism_owners[idx] == "player":
			active_count += 1

	_prism_fire_timer -= delta
	if _prism_fire_timer <= 0.0 and active_count > 0:
		_prism_fire_timer = 8.0
		for idx: int in range(mini(prisms.size(), _prism_owners.size())):
			if _prism_owners[idx] != "player":
				continue
			var pp: Vector2 = iso_map.call("cell_to_world", prisms[idx])
			var best_r: Node2D = null
			var best_d: float = 340.0
			for ru: Node2D in r_units:
				if bool(ru.get("is_in_standby")):
					continue
				var d: float = pp.distance_to(ru.global_position)
				if d < best_d:
					best_d = d
					best_r = ru
			if best_r != null and best_r.has_method("apply_sync_disruption"):
				best_r.call("apply_sync_disruption", 16.0)

	_hud_status_ar = "🔮 النبضة التنبؤية: %dث | المرايا المعاكسة: %d/3" % [ceili(maxf(0.0, _predict_timer)), active_count]


func _tick_maglev(delta: float) -> void:
	# محطة تحويل المسار
	var sw_cell: Vector2i = _mech_data.get("switch_cell", Vector2i(13, 6)) as Vector2i
	var sw_world: Vector2 = iso_map.call("cell_to_world", sw_cell)
	if not _maglev_diverted:
		for pu: Node2D in _get_active_units(player_faction_id):
			if not bool(pu.get("is_in_standby")) and pu.global_position.distance_to(sw_world) <= 72.0:
				_maglev_diverted = true
				mechanic_alert.emit("🔀 تم تحويل قطار الطاقة المغناطيسي نحو جناح الخصم!")
				break

	var map_sz: Vector2i = iso_map.get("map_size") as Vector2i
	var max_x: int = maxi(1, map_sz.x - 1)
	if _maglev_sweep_x >= 0.0:
		_maglev_sweep_x += delta * 16.0
		var track_rows: Array = _mech_data.get("track_y_alt" if _maglev_diverted else "track_y_mid", [37, 38]) as Array
		var train_cell := Vector2i(clampi(int(_maglev_sweep_x), 0, max_x), int(track_rows[0]))
		var train_world: Vector2 = iso_map.call("cell_to_world", train_cell)
		if not _maglev_hit_done:
			for u: Node2D in _get_active_units():
				var uc: Vector2i = iso_map.call("world_to_cell", u.global_position)
				if uc.y in track_rows and absi(uc.x - train_cell.x) <= 2:
					if u.has_method("apply_sync_disruption"):
						u.call("apply_sync_disruption", 48.0)
			if train_world.length() >= 0.0 and _maglev_sweep_x >= float(max_x):
				_maglev_hit_done = true
		if _maglev_sweep_x >= float(max_x + 1):
			_maglev_sweep_x = -1.0
			_maglev_timer = 38.0
			_maglev_warning = false
			_maglev_hit_done = false
	else:
		_maglev_timer -= delta
		if _maglev_timer <= 7.0 and not _maglev_warning:
			_maglev_warning = true
			mechanic_alert.emit("🚄 تحذير: قطار الطاقة المغناطيسي يعبر %s خلال 7 ثوانٍ!" % ("الجسر العلوي المحوّل" if _maglev_diverted else "المسار الأوسط"))
		if _maglev_timer <= 0.0:
			_maglev_sweep_x = 0.0
			_maglev_hit_done = false

	_hud_status_ar = "🚄 مسار القطار: %s | العبور القادم: %dث" % [
		"محوّل للخصم" if _maglev_diverted else "المسار الأوسط",
		0 if _maglev_sweep_x >= 0.0 else ceili(maxf(0.0, _maglev_timer))
	]


func _tick_silent_vault(delta: float) -> void:
	_emp_timer -= delta
	if _emp_timer <= 0.0:
		_emp_timer = 32.0
		_emp_active_timer = 4.5
		mechanic_alert.emit("⚡ نبضة تعمية كهرومغناطيسية في قلب الأرشيف — رصد الخصم تقلّص!")
	if _emp_active_timer > 0.0:
		_emp_active_timer = maxf(0.0, _emp_active_timer - delta)
		for ru: Node2D in _get_hostile_units():
			if ru.global_position.distance_to(_emp_center_world) <= 240.0:
				var brain: Node = ru.get_node_or_null("RTSAvatarBrain")
				if brain != null:
					brain.set("vision_range", 145.0)
	else:
		for ru: Node2D in _get_hostile_units():
			var brain: Node = ru.get_node_or_null("RTSAvatarBrain")
			if brain != null:
				brain.set("vision_range", 290.0)

	var open_count: int = 0
	for g_idx: int in range(2):
		if _gate_opened[g_idx]:
			open_count += 1
			continue
		var key: String = "gate_a" if g_idx == 0 else "gate_b"
		var g_cells: Array[Vector2i] = _to_cell_array(_mech_data.get(key, []))
		if g_cells.is_empty():
			continue
		var gw: Vector2 = iso_map.call("cell_to_world", g_cells[0])
		var near_player: bool = false
		for pu: Node2D in _get_active_units(player_faction_id):
			if not bool(pu.get("is_in_standby")) and pu.global_position.distance_to(gw) <= 95.0:
				near_player = true
				break
		if near_player:
			_gate_progress[g_idx] = minf(1.0, _gate_progress[g_idx] + delta * 0.30)
			if _gate_progress[g_idx] >= 1.0:
				_gate_opened[g_idx] = true
				_set_vault_gate(g_idx, true)
				open_count += 1
				mechanic_alert.emit("🔓 تم فك تشفير بوابة الأرشيف #%d وفتح الممر الأوسط في A*!" % (g_idx + 1))

	_hud_status_ar = "🔐 بوابات التشفير المفتوحة: %d/2 | نبضة التعمية: %s" % [
		open_count, "نشطة" if _emp_active_timer > 0.0 else ("%dث" % ceili(maxf(0.0, _emp_timer)))
	]


func _tick_geothermal(delta: float) -> void:
	var vents: Array[Vector2i] = _to_cell_array(_mech_data.get("vents", []))
	if _vent_active_timer > 0.0:
		_vent_active_timer = maxf(0.0, _vent_active_timer - delta)
		for vc: Vector2i in vents:
			var vw: Vector2 = iso_map.call("cell_to_world", vc)
			for u: Node2D in _get_active_units():
				if u.global_position.distance_to(vw) <= 90.0 and u.has_method("apply_sync_disruption"):
					u.call("apply_sync_disruption", 11.0 * delta)
		if _vent_active_timer <= 0.0:
			_vent_timer = 28.0
			_vent_warning = false
	else:
		_vent_timer -= delta
		if _vent_timer <= 5.5 and not _vent_warning:
			_vent_warning = true
			mechanic_alert.emit("🌋 ارتفاع الضغط الحراري! ابتعد عن الفوهات خلال 5.5ث!")
		if _vent_timer <= 0.0:
			_vent_active_timer = 4.0

	var valves: Array[Vector2i] = _to_cell_array(_mech_data.get("valves", []))
	var cap_cnt: int = 0
	for idx: int in range(mini(valves.size(), _valve_captured.size())):
		var vw: Vector2 = iso_map.call("cell_to_world", valves[idx])
		if not _valve_captured[idx]:
			for pu: Node2D in _get_active_units(player_faction_id):
				if not bool(pu.get("is_in_standby")) and pu.global_position.distance_to(vw) <= 78.0:
					_valve_captured[idx] = true
					mechanic_alert.emit("⚙️ تم تأمين صمام التبريد #%d — تحويل الحرارة إلى ALLOYS!" % (idx + 1))
					break
		if _valve_captured[idx]:
			cap_cnt += 1

	if cap_cnt > 0:
		_valve_income_timer -= delta
		if _valve_income_timer <= 0.0:
			_valve_income_timer = 6.0
			if economy != null and economy.has_method("add_salvage_resources"):
				economy.call("add_salvage_resources", cap_cnt * 12, 0)

	_hud_status_ar = "🌋 الضغط الحراري: %s | صمامات التبريد: %d/3 (+%d ALLOYS/6ث)" % [
		"ثوران نشط!" if _vent_active_timer > 0.0 else ("%dث" % ceili(maxf(0.0, _vent_timer))),
		cap_cnt, cap_cnt * 12
	]


func _tick_cyber_citadel(delta: float) -> void:
	var gens: Array[Vector2i] = _to_cell_array(_mech_data.get("generators", []))
	var active_gens: int = 0
	for idx: int in range(mini(gens.size(), _gen_disabled.size())):
		if _gen_disabled[idx]:
			continue
		active_gens += 1
		var gw: Vector2 = iso_map.call("cell_to_world", gens[idx])
		for pu: Node2D in _get_active_units(player_faction_id):
			if not bool(pu.get("is_in_standby")) and pu.global_position.distance_to(gw) <= 84.0:
				_gen_progress[idx] = minf(1.0, _gen_progress[idx] + delta * 0.35)
				if _gen_progress[idx] >= 1.0:
					_gen_disabled[idx] = true
					active_gens -= 1
					mechanic_alert.emit("🛡️ تم فصل المولّد الحيوي #%d وإسقاط حلقة الدرع!" % (idx + 1))
				break

	if active_gens > 0:
		var center_c: Vector2i = _mech_data.get("citadel_center", Vector2i(38, 38)) as Vector2i
		var center_w: Vector2 = iso_map.call("cell_to_world", center_c)
		for ru: Node2D in _get_hostile_units():
			if ru.global_position.distance_to(center_w) <= 220.0 and ru.has_method("restore_sync"):
				ru.call("restore_sync", float(active_gens) * 4.5 * delta)

	_hud_status_ar = "🛡️ مولّدات الحصن العاملة: %d/2 | استشفاء المدافعين: %s" % [
		active_gens, "نشط" if active_gens > 0 else "معطّل (القلب مكشوف)"
	]


func _draw() -> void:
	if iso_map == null:
		return
	var pulse: float = sin(_phase) * 0.5 + 0.5
	match arena_id:
		"bio_dome_sanctuary":
			for sc: Vector2i in _to_cell_array(_mech_data.get("springs", [])):
				var p: Vector2 = iso_map.call("cell_to_world", sc)
				draw_set_transform(p, 0.0, Vector2(1.0, 0.5))
				draw_circle(Vector2.ZERO, 44.0 + pulse * 6.0, Color(0.0, 1.0, 0.64, 0.14))
				draw_arc(Vector2.ZERO, 52.0, 0.0, TAU, 32, Color("#00FFA3"), 2.2)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		"orbital_prism_observatory":
			for tp: Vector2 in _predict_world_targets:
				draw_set_transform(tp, 0.0, Vector2(1.0, 0.5))
				draw_circle(Vector2.ZERO, 76.0, Color(0.95, 0.25, 0.35, 0.22 + pulse * 0.18))
				draw_arc(Vector2.ZERO, 78.0, 0.0, TAU, 36, Color("#FF3366"), 2.6)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var prisms: Array[Vector2i] = _to_cell_array(_mech_data.get("prisms", []))
			for idx: int in range(mini(prisms.size(), _prism_owners.size())):
				var pp: Vector2 = iso_map.call("cell_to_world", prisms[idx])
				var col: Color = player_color if _prism_owners[idx] == "player" else Color("#94A3B8")
				draw_circle(pp + Vector2(0.0, -14.0), 10.0, col)
				draw_arc(pp + Vector2(0.0, -14.0), 16.0, 0.0, TAU, 24, col, 2.0)

		"maglev_sky_viaducts":
			var sw_c: Vector2i = _mech_data.get("switch_cell", Vector2i(13, 6)) as Vector2i
			var sw_w: Vector2 = iso_map.call("cell_to_world", sw_c)
			var sw_col: Color = Color("#00FFA3") if _maglev_diverted else Color("#F59E0B")
			draw_set_transform(sw_w, 0.0, Vector2(1.0, 0.5))
			draw_arc(Vector2.ZERO, 36.0, 0.0, TAU, 24, sw_col, 2.4)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var track_rows: Array = _mech_data.get("track_y_alt" if _maglev_diverted else "track_y_mid", [37, 38]) as Array
			var max_draw_x: int = maxi(1, (iso_map.get("map_size") as Vector2i).x - 1)
			if _maglev_warning or _maglev_sweep_x >= 0.0:
				var p_start: Vector2 = iso_map.call("cell_to_world", Vector2i(0, int(track_rows[0])))
				var p_end: Vector2 = iso_map.call("cell_to_world", Vector2i(max_draw_x, int(track_rows[0])))
				draw_line(p_start, p_end, Color(0.98, 0.57, 0.24, 0.35 + pulse * 0.25), 14.0, true)
			if _maglev_sweep_x >= 0.0:
				var train_p: Vector2 = iso_map.call("cell_to_world", Vector2i(clampi(int(_maglev_sweep_x), 0, max_draw_x), int(track_rows[0])))
				draw_circle(train_p + Vector2(0.0, -8.0), 18.0, Color("#F59E0B"))
				draw_circle(train_p + Vector2(0.0, -8.0), 9.0, Color.WHITE)

		"silent_vault_catacombs":
			if _emp_active_timer > 0.0:
				draw_set_transform(_emp_center_world, 0.0, Vector2(1.0, 0.5))
				draw_circle(Vector2.ZERO, 220.0, Color(0.70, 0.53, 1.0, 0.14))
				draw_arc(Vector2.ZERO, 220.0, 0.0, TAU, 48, Color("#B388FF"), 2.4)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for g_idx: int in range(2):
				var key: String = "gate_a" if g_idx == 0 else "gate_b"
				var g_cells: Array[Vector2i] = _to_cell_array(_mech_data.get(key, []))
				if g_cells.is_empty():
					continue
				var gw: Vector2 = iso_map.call("cell_to_world", g_cells[0])
				var col: Color = Color("#00FFA3") if _gate_opened[g_idx] else Color("#B388FF")
				draw_arc(gw + Vector2(0.0, -10.0), 26.0, -PI * 0.5, -PI * 0.5 + TAU * (_gate_progress[g_idx] if not _gate_opened[g_idx] else 1.0), 24, col, 3.0)

		"geothermal_rift_foundry":
			for vc: Vector2i in _to_cell_array(_mech_data.get("vents", [])):
				var vw: Vector2 = iso_map.call("cell_to_world", vc)
				var alpha: float = 0.34 if _vent_active_timer > 0.0 else (0.18 + pulse * 0.12 if _vent_warning else 0.08)
				var r_col := Color(0.98, 0.35, 0.18, alpha)
				draw_set_transform(vw, 0.0, Vector2(1.0, 0.5))
				draw_circle(Vector2.ZERO, 76.0, r_col)
				draw_arc(Vector2.ZERO, 78.0, 0.0, TAU, 32, Color("#FB923C"), 2.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		"cyber_root_citadel":
			var center_c: Vector2i = _mech_data.get("citadel_center", Vector2i(16, 14)) as Vector2i
			var center_w: Vector2 = iso_map.call("cell_to_world", center_c)
			draw_set_transform(center_w, 0.0, Vector2(1.0, 0.5))
			if not _gen_disabled[0]:
				draw_arc(Vector2.ZERO, 175.0, 0.0, TAU, 48, Color(0.98, 0.75, 0.14, 0.45), 3.0)
			if not _gen_disabled[1]:
				draw_arc(Vector2.ZERO, 260.0, 0.0, TAU, 56, Color(0.30, 0.87, 0.50, 0.40), 3.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var gens: Array[Vector2i] = _to_cell_array(_mech_data.get("generators", []))
			for idx: int in range(mini(gens.size(), _gen_disabled.size())):
				var gw: Vector2 = iso_map.call("cell_to_world", gens[idx])
				var g_col: Color = Color("#64748B") if _gen_disabled[idx] else Color("#FBBF24")
				draw_circle(gw + Vector2(0.0, -14.0), 12.0, g_col)
				if not _gen_disabled[idx] and _gen_progress[idx] > 0.0:
					draw_arc(gw + Vector2(0.0, -14.0), 20.0, -PI * 0.5, -PI * 0.5 + TAU * _gen_progress[idx], 24, Color("#00FFA3"), 3.0)
