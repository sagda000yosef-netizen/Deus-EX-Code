class_name RTSCommanderAI
extends Node

# cspell:disable
## القائد الاستراتيجي للذكاء الاصطناعي (RTSCommanderAI — Phase 3).
## يدير الاقتصاد الداخلي، تدريب الوحدات، تجميع الموجات، الدفاع عن القاعدة،
## والانسحاب لإعادة المعايرة (STANDBY) بشخصية عقائدية مميزة لكل فصيل.

signal commander_state_changed(new_state: int)
signal wave_launched(unit_count: int, target_pos: Vector2)
signal unit_trained(unit: Node2D, slot_id: String)
signal tactical_alert(msg: String)

const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const FACTION_CATALOG := preload("res://scripts/core/rts_faction_catalog.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")
const LANG := preload("res://scripts/core/rts_language.gd")

enum CommanderState {
	ECONOMY_BUILDUP,
	ARMY_PRODUCTION,
	DEFEND_BASE,
	WAVE_ASSAULT,
	RECALIBRATE,
}

const DOCTRINES: Dictionary = {
	"ares": {
		"title_en": "Heavy Siege",
		"title_ar": "هجوم وحصار ثقيل",
		"aggression": 0.92,
		"wave_size": 2,
		"wave_interval": 15.0,
		"defense_radius": 260.0,
		"retreat_ratio": 0.16,
		"econ_income_mult": 1.05,
		"preferred_slots": ["trooper", "vehicle", "champion"],
		"protocol_heal": 10.0,
	},
	"oracle": {
		"title_en": "Precision Telemetry",
		"title_ar": "استطلاع وهجمات دقيقة",
		"aggression": 0.72,
		"wave_size": 3,
		"wave_interval": 18.0,
		"defense_radius": 310.0,
		"retreat_ratio": 0.28,
		"econ_income_mult": 1.0,
		"preferred_slots": ["trooper", "champion", "vehicle"],
		"protocol_heal": 14.0,
	},
	"gaia": {
		"title_en": "Bio-Equilibrium Defense",
		"title_ar": "دفاع حيوي واستشفاء متواصل",
		"aggression": 0.52,
		"wave_size": 3,
		"wave_interval": 22.0,
		"defense_radius": 350.0,
		"retreat_ratio": 0.34,
		"econ_income_mult": 1.0,
		"preferred_slots": ["trooper", "champion", "trooper", "vehicle"],
		"protocol_heal": 24.0,
	},
	"prometheus": {
		"title_en": "Rapid Ascension",
		"title_ar": "تسارع تقني ووحدات متقدمة",
		"aggression": 0.80,
		"wave_size": 2,
		"wave_interval": 17.0,
		"defense_radius": 280.0,
		"retreat_ratio": 0.22,
		"econ_income_mult": 1.25,
		"preferred_slots": ["champion", "vehicle", "trooper"],
		"protocol_heal": 14.0,
	},
	"deus": {
		"title_en": "Order & Balance",
		"title_ar": "توازن تكتيكي ونظام",
		"aggression": 0.75,
		"wave_size": 3,
		"wave_interval": 18.0,
		"defense_radius": 300.0,
		"retreat_ratio": 0.24,
		"econ_income_mult": 1.05,
		"preferred_slots": ["trooper", "champion", "vehicle"],
		"protocol_heal": 16.0,
	},
}

var enabled: bool = false
var faction_id: String = "ares"
var doctrine_id: String = "ares"
var ai_profile: String = "balanced"
var current_state: int = CommanderState.ECONOMY_BUILDUP

var iso_map: Node2D = null
var units_layer: Node2D = null
var buildings_layer: Node2D = null
var hq_node: Node2D = null
var enemy_hq_node: Node2D = null
var spawn_cells: Array = []
var objective_positions: Array[Vector2] = []
var roster: Array = []
var max_active_units: int = 6

var ai_alloys: float = 120.0
var alloy_income_per_sec: float = 8.0

var _spawn_callable: Callable = Callable()
var _wave_timer: float = 14.0
var _protocol_timer: float = 18.0
var _recal_timer: float = 1.5
var _slot_cursor: int = 0
var _spawn_serial: int = 0


func configure(cfg: Dictionary) -> void:
	faction_id = str(cfg.get("faction_id", "ares")).to_lower()
	doctrine_id = str(cfg.get("doctrine_id", faction_id)).to_lower()
	if not DOCTRINES.has(doctrine_id):
		doctrine_id = "ares"

	iso_map = cfg.get("iso_map") as Node2D
	units_layer = cfg.get("units_layer") as Node2D
	buildings_layer = cfg.get("buildings_layer") as Node2D
	hq_node = cfg.get("hq_node") as Node2D
	enemy_hq_node = cfg.get("enemy_hq_node") as Node2D

	spawn_cells = (cfg.get("spawn_cells", []) as Array).duplicate()
	objective_positions.clear()
	for v: Variant in (cfg.get("objective_positions", []) as Array):
		if v is Vector2:
			objective_positions.append(v as Vector2)

	roster = (cfg.get("roster", []) as Array).duplicate()
	if roster.is_empty():
		roster = _build_default_roster(doctrine_id)

	max_active_units = maxi(1, int(cfg.get("max_active_units", 6)))
	ai_alloys = float(cfg.get("starting_alloys", 120.0))
	alloy_income_per_sec = float(cfg.get("alloy_income_per_sec", 8.0))

	var sc: Variant = cfg.get("spawn_callable", Callable())
	_spawn_callable = sc as Callable if sc is Callable else Callable()

	var doc: Dictionary = get_doctrine()
	ai_profile = str(cfg.get("ai_profile", "balanced")).to_lower()
	if not (ai_profile in ["balanced", "aggressive", "defensive"]):
		ai_profile = "balanced"
	var cd_mult: float = DIFFICULTY.get_ai_protocol_cooldown_mult() * _get_profile_wave_mult()
	_wave_timer = float(doc.get("wave_interval", 18.0)) * cd_mult
	_protocol_timer = 18.0 * cd_mult
	_recal_timer = 1.2
	_slot_cursor = 0
	enabled = bool(cfg.get("enabled", true))
	_set_state(CommanderState.ECONOMY_BUILDUP)


func get_doctrine() -> Dictionary:
	return DOCTRINES.get(doctrine_id, DOCTRINES["ares"]) as Dictionary


func _get_profile_wave_mult() -> float:
	if ai_profile == "aggressive":
		return 0.78
	if ai_profile == "defensive":
		return 1.25
	return 1.0


func _get_profile_income_mult() -> float:
	return 1.15 if ai_profile == "aggressive" else 1.0


func _get_profile_defense_mult() -> float:
	return 1.25 if ai_profile == "defensive" else 1.0


func get_state_name() -> String:
	match current_state:
		CommanderState.ECONOMY_BUILDUP:
			return "ECONOMY_BUILDUP"
		CommanderState.ARMY_PRODUCTION:
			return "ARMY_PRODUCTION"
		CommanderState.DEFEND_BASE:
			return "DEFEND_BASE"
		CommanderState.WAVE_ASSAULT:
			return "WAVE_ASSAULT"
		CommanderState.RECALIBRATE:
			return "RECALIBRATE"
	return "ECONOMY_BUILDUP"


func get_alloys() -> int:
	return int(ai_alloys)


func get_active_unit_count() -> int:
	return _collect_faction_units(true).size()


func _process(delta: float) -> void:
	if not enabled:
		return
	step_ai(delta)


func step_ai(delta: float) -> void:
	if units_layer == null or not is_instance_valid(units_layer):
		return

	var doc: Dictionary = get_doctrine()
	var income_mult: float = float(doc.get("econ_income_mult", 1.0)) * _get_difficulty_econ_mult() * _get_profile_income_mult()
	ai_alloys += alloy_income_per_sec * income_mult * delta

	_wave_timer = maxf(0.0, _wave_timer - delta)
	_protocol_timer = maxf(0.0, _protocol_timer - delta)
	_recal_timer = maxf(0.0, _recal_timer - delta)

	var active_units: Array[Node2D] = _collect_faction_units(true)

	# 1. أولوية الدفاع عن القاعدة عند اقتراب تهديد من المقر
	if _try_base_defense(active_units, doc):
		_set_state(CommanderState.DEFEND_BASE)
		return

	# 2. فحص انسحاب الوحدات المتضررة وإعادة التموضع/الاستشفاء العقائدي
	var retreated: int = 0
	if _recal_timer <= 0.0:
		_recal_timer = 1.6
		retreated = _handle_recalibration(active_units, doc)

	# 3. تدريب وحدات جديدة ضمن السقف المسموح
	var trained_any: bool = _try_train_unit(active_units, doc)
	if trained_any:
		_set_state(CommanderState.ARMY_PRODUCTION)

	# 4. إطلاق موجة هجوم منظمة عندما يتوفر عدد جاهز من الوحدات
	if _wave_timer <= 0.0:
		if _try_launch_wave(active_units, doc):
			_set_state(CommanderState.WAVE_ASSAULT)
			return

	if retreated > 0:
		_set_state(CommanderState.RECALIBRATE)
	elif not trained_any:
		_set_state(CommanderState.ECONOMY_BUILDUP)


func _collect_faction_units(active_only: bool) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if units_layer == null or not is_instance_valid(units_layer):
		return out
	for child: Node in units_layer.get_children():
		if not (child is Node2D) or not is_instance_valid(child):
			continue
		var fv: Variant = child.get("faction_id")
		if fv == null or str(fv) != faction_id:
			continue
		var sb: Variant = child.get("is_in_standby")
		if sb == null:
			continue
		if active_only and bool(sb):
			continue
		out.append(child as Node2D)
	return out


func _try_base_defense(active_units: Array[Node2D], doc: Dictionary) -> bool:
	if hq_node == null or not is_instance_valid(hq_node) or active_units.is_empty():
		return false
	var def_radius: float = float(doc.get("defense_radius", 290.0)) * _get_profile_defense_mult()
	var hq_pos: Vector2 = hq_node.global_position
	var nearest_threat: Node2D = null
	var best_d: float = def_radius

	for child: Node in units_layer.get_children():
		if not (child is Node2D) or not is_instance_valid(child):
			continue
		var fv: Variant = child.get("faction_id")
		if fv == null or str(fv) == faction_id:
			continue
		var sb: Variant = child.get("is_in_standby")
		if sb == null or bool(sb):
			continue
		if child.has_method("is_currently_cloaked") and bool(child.call("is_currently_cloaked")):
			continue
		var d: float = hq_pos.distance_to((child as Node2D).global_position)
		if d <= best_d:
			best_d = d
			nearest_threat = child as Node2D

	if nearest_threat == null:
		return false

	for u: Node2D in active_units:
		var brain: Node = u.get_node_or_null("RTSAvatarBrain")
		if brain != null and brain.has_method("issue_attack_order"):
			var st: int = int(brain.get("current_state"))
			if st != 2 and st != 6: # غير منشغل بالقتال أو التراجع
				brain.call("issue_attack_order", nearest_threat)
	return true


func _handle_recalibration(active_units: Array[Node2D], doc: Dictionary) -> int:
	var retreat_ratio: float = float(doc.get("retreat_ratio", 0.24))
	var retreated: int = 0
	for u: Node2D in active_units:
		var cur_s: Variant = u.get("sync_level")
		var max_s: Variant = u.get("max_sync")
		if cur_s == null or max_s == null or float(max_s) <= 1.0:
			continue
		var ratio: float = float(cur_s) / float(max_s)
		if ratio <= retreat_ratio:
			var brain: Node = u.get_node_or_null("RTSAvatarBrain")
			if brain != null and hq_node != null and is_instance_valid(hq_node):
				var st: int = int(brain.get("current_state"))
				if st != 6 and u.global_position.distance_to(hq_node.global_position) > 140.0:
					brain.call("issue_move_order", hq_node.global_position, true)
					retreated += 1

	if _protocol_timer <= 0.0 and not active_units.is_empty():
		var heal_amt: float = float(doc.get("protocol_heal", 14.0))
		var healed_count: int = 0
		for u: Node2D in active_units:
			var cur_s2: float = float(u.get("sync_level"))
			var max_s2: float = float(u.get("max_sync"))
			if cur_s2 < max_s2 and u.has_method("repair_sync"):
				u.call("repair_sync", heal_amt)
				healed_count += 1
		if healed_count > 0:
			_protocol_timer = float(doc.get("wave_interval", 18.0)) * DIFFICULTY.get_ai_protocol_cooldown_mult()
			tactical_alert.emit(LANG.pick(
				"⚠️ %s Commander recalibrated %d units (+%.0f Sync)" % [doctrine_id.to_upper(), healed_count, heal_amt],
				"⚠️ قائد %s أعاد معايرة %d وحدات (+%.0f تزامن)" % [doctrine_id.to_upper(), healed_count, heal_amt]
			))
	return retreated


func _try_train_unit(active_units: Array[Node2D], doc: Dictionary) -> bool:
	if active_units.size() >= max_active_units or roster.is_empty():
		return false
	var spec: Dictionary = _pick_next_roster_spec(doc)
	if spec.is_empty():
		return false
	var cost: float = float(spec.get("cost_alloys", 65))
	if ai_alloys < cost:
		return false
	var scell: Vector2i = _pick_spawn_cell()
	var slot_id: String = str(spec.get("slot", "trooper"))
	_spawn_serial += 1
	var u_name: String = "%s_Cmd_%d" % [doctrine_id.to_upper(), _spawn_serial]
	var spawned: Node2D = null
	if _spawn_callable.is_valid():
		spawned = _spawn_callable.call(spec, scell, u_name) as Node2D
	else:
		spawned = _default_spawn_unit(spec, scell, u_name)
	if spawned == null:
		return false
	ai_alloys -= cost
	_slot_cursor += 1
	unit_trained.emit(spawned, slot_id)
	return true


func _try_launch_wave(active_units: Array[Node2D], doc: Dictionary) -> bool:
	var wave_req: int = maxi(1, int(doc.get("wave_size", 2)))
	var ready: Array[Node2D] = []
	for u: Node2D in active_units:
		var brain: Node = u.get_node_or_null("RTSAvatarBrain")
		if brain == null:
			continue
		var st: int = int(brain.get("current_state"))
		if st == 0 or st == 1: # IDLE or MOVING
			ready.append(u)
	if ready.size() < wave_req:
		return false

	var target_pos: Vector2 = _pick_wave_target(doc)
	if target_pos == Vector2.ZERO and hq_node != null:
		target_pos = hq_node.global_position
	for u: Node2D in ready:
		var brain: Node = u.get_node_or_null("RTSAvatarBrain")
		if brain != null:
			if brain.has_method("issue_attack_move_order"):
				brain.call("issue_attack_move_order", target_pos, true)
			else:
				brain.call("issue_move_order", target_pos, true)

	_wave_timer = float(doc.get("wave_interval", 18.0)) * DIFFICULTY.get_ai_protocol_cooldown_mult() * _get_profile_wave_mult()
	wave_launched.emit(ready.size(), target_pos)
	tactical_alert.emit(LANG.pick(
		"⚔️ %s Commander launched %d-unit wave (%s)" % [doctrine_id.to_upper(), ready.size(), str(doc.get("title_en", ""))],
		"⚔️ قائد %s أطلق موجة من %d وحدات (%s)" % [doctrine_id.to_upper(), ready.size(), str(doc.get("title_ar", ""))]
	))
	return true


func _pick_next_roster_spec(doc: Dictionary) -> Dictionary:
	var prefs: Array = doc.get("preferred_slots", []) as Array
	if not prefs.is_empty():
		var target_slot: String = str(prefs[_slot_cursor % prefs.size()])
		for item: Variant in roster:
			if item is Dictionary and str((item as Dictionary).get("slot", "")) == target_slot:
				return item as Dictionary
	return roster[_slot_cursor % roster.size()] as Dictionary


func _pick_spawn_cell() -> Vector2i:
	if not spawn_cells.is_empty():
		var chosen: Variant = spawn_cells[_spawn_serial % spawn_cells.size()]
		if chosen is Vector2i:
			return chosen as Vector2i
	if hq_node != null and iso_map != null and iso_map.has_method("world_to_cell"):
		var hq_cell: Vector2i = iso_map.call("world_to_cell", hq_node.global_position)
		return hq_cell + Vector2i(-2, 1)
	return Vector2i(14, 14)


func _pick_wave_target(doc: Dictionary) -> Vector2:
	var aggr: float = float(doc.get("aggression", 0.72))
	if (aggr >= 0.84 or objective_positions.is_empty()) and enemy_hq_node != null and is_instance_valid(enemy_hq_node):
		return enemy_hq_node.global_position
	if not objective_positions.is_empty():
		return objective_positions[randi() % objective_positions.size()]
	if enemy_hq_node != null and is_instance_valid(enemy_hq_node):
		return enemy_hq_node.global_position
	return Vector2.ZERO


func _default_spawn_unit(spec: Dictionary, cell: Vector2i, node_name: String) -> CharacterBody2D:
	if units_layer == null:
		return null
	var slot_id: String = str(spec.get("slot", "trooper"))
	var udata: Resource = FACTION_CATALOG.load_unit_data(doctrine_id, slot_id)
	var unit: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	unit.name = node_name
	unit.set("unit_data", udata)
	unit.set("faction_id", faction_id)
	unit.set("visual_faction_id", doctrine_id)
	var sp: String = str(spec.get("sprite", spec.get("sprite_path", "")))
	if not sp.is_empty():
		unit.set("sprite_path", sp)
	unit.set("custom_sprite_scale", float(spec.get("sprite_scale", spec.get("scale", 0.125))))
	unit.set("sprite_offset_y", float(spec.get("offset_y", -20.0)))
	if iso_map != null and iso_map.has_method("cell_to_world"):
		unit.position = iso_map.call("cell_to_world", cell)

	var brain: Node = COMBAT_BRAIN_SCRIPT.new()
	brain.name = "RTSAvatarBrain"
	brain.set("target_buildings", true)
	unit.add_child(brain)
	units_layer.add_child(unit)
	return unit


func _build_default_roster(doc_fid: String) -> Array:
	var cat_units: Array[Dictionary] = FACTION_CATALOG.get_unit_specs(doc_fid)
	var out: Array = []
	for u: Dictionary in cat_units:
		var u_res: Resource = FACTION_CATALOG.load_unit_data(doc_fid, str(u.get("slot", "trooper")))
		var cost_a: int = int(u_res.get("alloy_cost")) if u_res != null else 65
		out.append({
			"slot": str(u.get("slot", "trooper")),
			"sprite": str(u.get("sprite_path", "")),
			"cost_alloys": cost_a,
			"scale": float(u.get("scale", 0.125)),
			"offset_y": float(u.get("offset_y", -20.0)),
		})
	return out


func _get_difficulty_econ_mult() -> float:
	var tier: int = DIFFICULTY.get_tier()
	if tier >= 2:
		return 1.20
	if tier == 0:
		return 0.85
	return 1.0


func _set_state(next_state: int) -> void:
	if current_state == next_state:
		return
	current_state = next_state
	commander_state_changed.emit(current_state)
