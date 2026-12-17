extends Node

## مدير الفصائل المتعددة (RTSMultiFactionDirector):
## يدير الفصائل الأربعة الأخرى في المسرح الخماسي بالتوازي:
## - بناء جميع المنشآت الـ 8 للفصيل فعليًا على هضبته السيادية (16x13).
## - إنتاج وحدات القتال + درون الصيانة + مروحية الإجلاء بأصول كل فصيل الأصيلة.
## - قرارات متعددة الأقطاب (مواجهة بعضهم البعض، السيطرة على Prime Nexus والمحاور، أو تعزيز الحلفاء).
## - توليد أزمات ومبادرات دبلوماسية حية (Flashpoints) بين الفصائل.

signal facility_constructed(faction_id: String, building_key: String, building_node: Node2D)
signal flashpoint_triggered(payload: Dictionary)

const FACTION_CATALOG := preload("res://scripts/core/rts_faction_catalog.gd")
const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const THEATER_DIPLO := preload("res://scripts/core/rts_theater_diplomacy.gd")
const BUILDING_SCRIPT := preload("res://scripts/buildings/rts_building.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")
const MAINT_DRONE_SCRIPT := preload("res://scripts/units/rts_maintenance_drone.gd")
const MEDEVAC_HELI_SCRIPT := preload("res://scripts/units/rts_medevac_helicopter.gd")

const BUILD_SEQUENCE: Array[String] = [
	"power_plant",
	"unit_factory",
	"mining_cave",
	"research_center",
	"diplomatic_tower",
	"bank",
	"financial_market",
]

const FACILITY_COSTS: Dictionary = {
	"power_plant": 110.0,
	"unit_factory": 150.0,
	"mining_cave": 135.0,
	"research_center": 145.0,
	"diplomatic_tower": 170.0,
	"bank": 140.0,
	"financial_market": 165.0,
}

var iso_map: Node2D = null
var buildings_layer: Node2D = null
var units_layer: Node2D = null
var diplomacy: Node = null
var player_faction_id: String = "deus"
var primary_rival_id: String = "ares"
var scenario_id: String = "prophecy_vs_forest"
var max_units_per_faction: int = 5
var enabled: bool = true
@export var pace_multiplier: float = 1.0

var _factions: Dictionary = {} # fid -> state Dictionary
var _flashpoint_timer: float = 55.0
var _opening_grace_timer: float = 40.0
var _flashpoint_cursor: int = 0


func configure(cfg: Dictionary) -> void:
	iso_map = cfg.get("iso_map") as Node2D
	buildings_layer = cfg.get("buildings_layer") as Node2D
	units_layer = cfg.get("units_layer") as Node2D
	diplomacy = cfg.get("diplomacy") as Node
	player_faction_id = str(cfg.get("player_faction_id", "deus")).to_lower()
	primary_rival_id = str(cfg.get("primary_rival_id", "ares")).to_lower()
	scenario_id = str(cfg.get("scenario_id", "prophecy_vs_forest"))
	max_units_per_faction = int(cfg.get("max_units_per_faction", 5))
	enabled = bool(cfg.get("enabled", true))
	_factions.clear()
	_opening_grace_timer = float(cfg.get("opening_grace_sec", 40.0))
	_flashpoint_timer = 55.0
	_flashpoint_cursor = 0


func register_ai_faction(fid: String, sector: Dictionary, hq_node: Node2D, initial_alloys: float = 240.0, blitz_prebuild: bool = false) -> void:
	var low_fid: String = fid.to_lower()
	var build_slots: Array[Vector2i] = []
	for s_v: Variant in (sector.get("build_slots", []) as Array):
		if s_v is Vector2i:
			build_slots.append(s_v as Vector2i)
	var spawns: Array[Vector2i] = []
	for sp_v: Variant in (sector.get("spawns", []) as Array):
		if sp_v is Vector2i:
			spawns.append(sp_v as Vector2i)

	var st: Dictionary = {
		"faction_id": low_fid,
		"sector_index": int(sector.get("index", 1)),
		"hq_cell": sector.get("hq_cell", Vector2i(64, 13)) as Vector2i,
		"hq_node": hq_node,
		"build_slots": build_slots,
		"spawns": spawns,
		"built_keys": ["hq"],
		"building_nodes": [hq_node] if hq_node != null else [],
		"alloys": initial_alloys,
		"income_per_sec": 7.5 * DIFFICULTY.get_enemy_sync_mult(),
		"build_timer": randf_range(16.0, 24.0),
		"train_timer": randf_range(14.0, 20.0),
		"wave_timer": randf_range(38.0, 52.0),
		"train_cursor": 0,
		"support_spawned": false,
		"research_node": null,
	}
	_factions[low_fid] = st

	# كل فصيل ذكي يبدأ فورًا بمحطة الطاقة + دعم صيانة إيزومتري
	force_construct_next_facility(low_fid, true)
	if blitz_prebuild:
		force_construct_next_facility(low_fid, true)
		force_construct_next_facility(low_fid, true)
	_ensure_faction_support_units(low_fid)
	_spawn_initial_garrison(low_fid)


func _spawn_initial_garrison(fid: String) -> void:
	var specs: Array[Dictionary] = FACTION_CATALOG.get_unit_specs(fid)
	if specs.is_empty():
		return
	for slot_idx: int in range(mini(3, specs.size())):
		_spawn_combat_unit_for_faction(fid, specs[slot_idx], slot_idx)


func _ensure_faction_support_units(fid: String) -> void:
	if not _factions.has(fid) or units_layer == null or iso_map == null:
		return
	var st: Dictionary = _factions[fid] as Dictionary
	if bool(st.get("support_spawned", false)):
		return
	st["support_spawned"] = true
	var hq_v: Variant = st.get("hq_node")
	if not is_instance_valid(hq_v) or not (hq_v is Node2D):
		return
	var hq: Node2D = hq_v as Node2D

	var maint_tex: String = "res://assets/processed/%s/units/%s_maintenance_drone.png" % [fid, fid]
	var heli_tex: String = "res://assets/processed/%s/vehicles/%s_medevac_helicopter.png" % [fid, fid]
	if ResourceLoader.exists(maint_tex):
		var md: Node2D = MAINT_DRONE_SCRIPT.new() as Node2D
		md.name = "%s_MaintenanceDrone" % fid.to_upper()
		md.set("hq_node", hq)
		md.set("faction_id", fid)
		md.set("front_texture_path", maint_tex)
		md.set("back_texture_path", maint_tex.replace(".png", "_back.png"))
		md.set("enable_ore_hauling", true)
		var ai_cave_ids: Array[String] = ["%s_mining_cave" % fid]
		md.set("mining_cave_ids", ai_cave_ids)
		md.position = hq.global_position + Vector2(36.0, 22.0)
		units_layer.add_child(md)

	if ResourceLoader.exists(heli_tex):
		var heli: Node2D = MEDEVAC_HELI_SCRIPT.new() as Node2D
		heli.name = "%s_MedevacHelicopter" % fid.to_upper()
		heli.set("hq_node", hq)
		heli.set("faction_id", fid)
		heli.set("front_texture_path", heli_tex)
		heli.set("back_texture_path", heli_tex.replace(".png", "_back.png"))
		heli.set("research_building_id", "%s_research_center" % fid)
		heli.position = hq.global_position + Vector2(-42.0, -34.0)
		units_layer.add_child(heli)


func force_construct_next_facility(fid: String, free_cost: bool = false) -> Node2D:
	var low_fid: String = fid.to_lower()
	if not _factions.has(low_fid) or buildings_layer == null or iso_map == null:
		return null
	var st: Dictionary = _factions[low_fid] as Dictionary
	var built: Array = st.get("built_keys", []) as Array
	var next_key: String = ""
	for k: String in BUILD_SEQUENCE:
		if not (k in built):
			next_key = k
			break
	if next_key.is_empty():
		return null

	var cost: float = float(FACILITY_COSTS.get(next_key, 120.0))
	if not free_cost and float(st.get("alloys", 0.0)) < cost:
		return null

	var slot_idx: int = maxi(0, built.size() - 1)
	var slots: Array = st.get("build_slots", []) as Array
	if slot_idx >= slots.size():
		return null
	var cell: Vector2i = slots[slot_idx] as Vector2i

	var b_res: Resource = FACTION_CATALOG.load_building_data(low_fid, next_key)
	if b_res == null:
		return null

	if not free_cost:
		st["alloys"] = float(st["alloys"]) - cost

	var b_node: StaticBody2D = BUILDING_SCRIPT.new() as StaticBody2D
	b_node.name = "%s_%s" % [low_fid.to_upper(), next_key]
	b_node.set("building_data", b_res)
	b_node.set("faction_id", low_fid)
	b_node.set("grid_cell", cell)
	b_node.position = iso_map.call("cell_to_world", cell)
	buildings_layer.add_child(b_node)

	built.append(next_key)
	var b_nodes: Array = st.get("building_nodes", []) as Array
	b_nodes.append(b_node)
	if next_key == "mining_cave" or next_key == "bank":
		st["income_per_sec"] = float(st.get("income_per_sec", 10.0)) + 4.0
	if next_key == "research_center":
		st["research_node"] = b_node

	facility_constructed.emit(low_fid, next_key, b_node)
	return b_node


func _spawn_combat_unit_for_faction(fid: String, spec: Dictionary, spawn_idx: int) -> CharacterBody2D:
	if not _factions.has(fid) or units_layer == null or iso_map == null:
		return null
	var st: Dictionary = _factions[fid] as Dictionary
	var spawns: Array = st.get("spawns", []) as Array
	var cell: Vector2i = st.get("hq_cell", Vector2i(64, 13)) as Vector2i
	if not spawns.is_empty():
		cell = spawns[spawn_idx % spawns.size()] as Vector2i
	var res_path: String = str(spec.get("res_path", ""))
	var u_res: Resource = load(res_path) as Resource if not res_path.is_empty() and ResourceLoader.exists(res_path) else null
	if u_res == null:
		return null

	var u: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	u.name = "%s_%s_%d" % [fid.to_upper(), str(spec.get("slot", "trooper")), units_layer.get_child_count() + 1]
	u.set("unit_data", u_res)
	u.set("faction_id", fid)
	u.set("visual_faction_id", fid)
	u.set("player_controlled_faction", player_faction_id)
	var sp: String = str(spec.get("sprite_path", ""))
	if not sp.is_empty():
		u.set("sprite_path", sp)
		u.set("back_sprite_path", sp.replace(".png", "_back.png"))
	var jitter := Vector2(randf_range(-16.0, 16.0), randf_range(-10.0, 10.0))
	u.position = iso_map.call("clamp_world_position", iso_map.call("cell_to_world", cell) + jitter)

	var br: Node = COMBAT_BRAIN_SCRIPT.new()
	br.name = "RTSAvatarBrain"
	br.set("target_buildings", true)
	u.add_child(br)
	units_layer.add_child(u)
	return u


func get_active_units_for(fid: String) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var tree: SceneTree = get_tree()
	if tree == null:
		return out
	for n: Node in tree.get_nodes_in_group("faction_" + fid.to_lower()):
		if n is Node2D and is_instance_valid(n) and n.get_script() == COMBAT_UNIT_SCRIPT:
			out.append(n as Node2D)
	return out


func get_built_count(fid: String) -> int:
	var low: String = fid.to_lower()
	if not _factions.has(low):
		return 0
	return ((_factions[low] as Dictionary).get("built_keys", []) as Array).size()


func get_ai_faction_ids() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in _factions.keys():
		out.append(str(k))
	return out


func _process(delta: float) -> void:
	if not enabled:
		return
	step_director(delta)


func step_director(delta: float) -> void:
	var eff_dt: float = delta * maxf(pace_multiplier, 0.0)
	if eff_dt <= 0.0:
		return
	_opening_grace_timer = maxf(0.0, _opening_grace_timer - eff_dt)
	for fid: String in get_ai_faction_ids():
		_step_single_faction(fid, eff_dt)

	_flashpoint_timer -= eff_dt
	if _flashpoint_timer <= 0.0:
		_flashpoint_timer = 75.0
		trigger_next_flashpoint()


func _step_single_faction(fid: String, delta: float) -> void:
	var st: Dictionary = _factions[fid] as Dictionary
	var hq_v: Variant = st.get("hq_node")
	if not is_instance_valid(hq_v) or not (hq_v is Node2D):
		return
	var hq: Node2D = hq_v as Node2D
	if bool(hq.get("is_in_standby")):
		return

	st["alloys"] = float(st.get("alloys", 0.0)) + float(st.get("income_per_sec", 10.0)) * delta

	st["build_timer"] = float(st.get("build_timer", 20.0)) - delta
	if float(st["build_timer"]) <= 0.0:
		st["build_timer"] = 28.0
		force_construct_next_facility(fid, false)

	var built: Array = st.get("built_keys", []) as Array
	if "unit_factory" in built:
		st["train_timer"] = float(st.get("train_timer", 14.0)) - delta
		if float(st["train_timer"]) <= 0.0:
			st["train_timer"] = 20.0
			var active_units: Array[Node2D] = get_active_units_for(fid)
			if active_units.size() < max_units_per_faction and float(st["alloys"]) >= 75.0:
				var specs: Array[Dictionary] = FACTION_CATALOG.get_unit_specs(fid)
				if not specs.is_empty():
					var cur: int = int(st.get("train_cursor", 0))
					var sp: Dictionary = specs[cur % specs.size()]
					st["train_cursor"] = cur + 1
					st["alloys"] = float(st["alloys"]) - 75.0
					_spawn_combat_unit_for_faction(fid, sp, cur)

	if _opening_grace_timer <= 0.0:
		st["wave_timer"] = float(st.get("wave_timer", 30.0)) - delta
		if float(st["wave_timer"]) <= 0.0:
			st["wave_timer"] = 30.0
			_dispatch_tactical_wave(fid)


func _dispatch_tactical_wave(fid: String) -> void:
	if iso_map == null:
		return
	var active_units: Array[Node2D] = get_active_units_for(fid)
	if active_units.is_empty():
		return

	var target_world: Vector2 = iso_map.call("cell_to_world", Vector2i(38, 38))
	var st: Dictionary = _factions[fid] as Dictionary
	var hq_v: Variant = st.get("hq_node")
	var my_hq_pos: Vector2 = (hq_v as Node2D).global_position if (is_instance_valid(hq_v) and hq_v is Node2D) else target_world

	# 1) الدفاع عن الهضبة إذا اقترب فصيل عدائي
	var tree: SceneTree = get_tree()
	if tree != null:
		for u_any: Node in tree.get_nodes_in_group("rts_units"):
			if not (u_any is Node2D) or not is_instance_valid(u_any):
				continue
			var uf: String = str(u_any.get("faction_id"))
			if uf == fid or not THEATER_DIPLO.are_factions_hostile_in_tree(tree, fid, uf):
				continue
			if (u_any as Node2D).global_position.distance_to(my_hq_pos) <= 340.0:
				for au: Node2D in active_units:
					if not bool(au.get("is_in_standby")):
						var br: Node = au.get_node_or_null("RTSAvatarBrain")
						if br != null and br.has_method("issue_attack_order"):
							br.call("issue_attack_order", u_any as Node2D)
				return

	# 2) حليف اللاعب؟ يدعم محور Prime Nexus أو نقطة الاشتباك الوسطى
	if diplomacy != null and bool(diplomacy.call("are_allied", fid, player_faction_id)):
		target_world = iso_map.call("cell_to_world", Vector2i(38, 38))
	else:
		# اختيار أهدف ذكية بين Prime Nexus ومحاور الاتصالات أو أقرب مقر عدائي
		var relays: Array = iso_map.call("get_relay_cells") as Array if iso_map.has_method("get_relay_cells") else []
		if randf() < 0.45 and not relays.is_empty():
			var rc: Vector2i = relays[randi() % relays.size()] as Vector2i
			target_world = iso_map.call("cell_to_world", rc)
		else:
			target_world = iso_map.call("cell_to_world", Vector2i(38, 38))

	for idx: int in range(active_units.size()):
		var au: Node2D = active_units[idx]
		if bool(au.get("is_in_standby")):
			continue
		var br: Node = au.get_node_or_null("RTSAvatarBrain")
		if br != null and br.has_method("issue_attack_move_order"):
			var offset := Vector2(float((idx % 3) - 1) * 42.0, float(floori(float(idx) / 3.0)) * 34.0)
			br.call("issue_attack_move_order", target_world + offset, false)


func trigger_next_flashpoint() -> Dictionary:
	var ai_ids: Array[String] = get_ai_faction_ids()
	if ai_ids.is_empty():
		return {}
	var pick_fid: String = ""
	for offset: int in range(ai_ids.size()):
		var candidate: String = ai_ids[(_flashpoint_cursor + offset) % ai_ids.size()]
		if candidate != primary_rival_id:
			pick_fid = candidate
			break
	if pick_fid.is_empty():
		pick_fid = ai_ids[0]
	_flashpoint_cursor += 1

	var templates: Array[Dictionary] = [
		{
			"faction_id": pick_fid,
			"title_ar": "📡 مبادرة قطاع %s: ممر الهدنة الذكي" % pick_fid.to_upper(),
			"body_ar": "يعرض قائد %s فتح ممر آمن وتبادل بيانات مقابل تعهد بعدم استهداف هضبته (+35 علاقة)." % pick_fid.to_upper(),
			"accept_label_ar": "قبول (+35 علاقة)",
			"standing_delta": 35,
			"bonus_data": 20,
		},
		{
			"faction_id": pick_fid,
			"title_ar": "🔋 نداء توازن الطاقة مع %s" % pick_fid.to_upper(),
			"body_ar": "يريد %s تأمين محاور Prime Nexus ضد %s. الموافقة تعزز التحالف (+40 علاقة و +40 🔩)." % [pick_fid.to_upper(), primary_rival_id.to_upper()],
			"accept_label_ar": "تأمين المحور (+40 علاقة)",
			"standing_delta": 40,
			"bonus_alloys": 40,
		},
	]
	var payload: Dictionary = templates[_flashpoint_cursor % templates.size()]
	flashpoint_triggered.emit(payload)
	return payload
