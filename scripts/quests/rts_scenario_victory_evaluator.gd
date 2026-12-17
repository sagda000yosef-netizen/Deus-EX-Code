class_name RTSScenarioVictoryEvaluator
extends RefCounted

## تقييم المحاور الاستراتيجية ومسارات النصر الأربعة للمسرح الخماسي (Pentagon Theater).


static func update_objectives(
	delta: float,
	units_layer: Node2D,
	player_faction_id: String,
	theater_diplomacy: Node,
	objective_nodes: Array[Dictionary]
) -> Array[String]:
	var alerts: Array[String] = []
	if units_layer == null:
		return alerts
	var p_units: Array[Node2D] = []
	var hostile_units: Array[Node2D] = []
	for ch: Node in units_layer.get_children():
		if not (ch is Node2D) or not is_instance_valid(ch):
			continue
		var standby_v: Variant = ch.get("is_in_standby")
		if standby_v == null or not (standby_v is bool) or bool(standby_v):
			continue
		var f_id: String = str(ch.get("faction_id"))
		var is_allied_to_p: bool = (
			f_id == player_faction_id
			or (theater_diplomacy != null and bool(theater_diplomacy.call("are_allied", player_faction_id, f_id)))
		)
		if is_allied_to_p:
			p_units.append(ch as Node2D)
		elif theater_diplomacy == null or bool(theater_diplomacy.call("are_hostile", player_faction_id, f_id)):
			hostile_units.append(ch as Node2D)

	var captured_total: int = 0
	for item_idx: int in range(objective_nodes.size()):
		var item: Dictionary = objective_nodes[item_idx]
		if bool(item.get("captured", false)):
			captured_total += 1
			continue
		var wp: Vector2 = item.get("world", Vector2.ZERO) as Vector2
		var p_near: bool = false
		var r_near: bool = false
		for pu: Node2D in p_units:
			if pu.global_position.distance_squared_to(wp) <= 7056.0:
				p_near = true
				break
		for ru: Node2D in hostile_units:
			if ru.global_position.distance_squared_to(wp) <= 7056.0:
				r_near = true
				break
		if p_near and not r_near:
			var prog: float = minf(1.0, float(item.get("progress", 0.0)) + delta * 0.28)
			item["progress"] = prog
			if prog >= 1.0:
				item["captured"] = true
				captured_total += 1
				alerts.append(
					"💠 تم تأمين محور استراتيجي في المسرح الخماسي (%d/%d)!"
					% [captured_total, objective_nodes.size()]
				)
	return alerts


static func evaluate_victory_paths(
	objective_nodes: Array[Dictionary],
	ai_hq_nodes: Dictionary,
	theater_diplomacy: Node,
	player_faction_id: String,
	player_built_keys: Dictionary,
	economy: Node
) -> String:
	# 1) مسار Prime Nexus Convergence
	var cap: int = 0
	for item: Dictionary in objective_nodes:
		if bool(item.get("captured", false)):
			cap += 1
	if not objective_nodes.is_empty() and cap >= objective_nodes.size():
		return "نصر تفرّد النواة المركزية (Prime Nexus Convergence) — تأمين جميع المحاور!"

	# 2) مسار هيمنة التزامن: تحييد جميع المقرات المعادية حاليًا إلى STANDBY
	var hostile_hq_count: int = 0
	var active_hostile_hqs: int = 0
	for fid: String in ai_hq_nodes.keys():
		var hq_v: Variant = ai_hq_nodes[fid]
		if not is_instance_valid(hq_v) or not (hq_v is Node2D):
			continue
		var hq_n: Node2D = hq_v as Node2D
		var is_host: bool = true
		if theater_diplomacy != null:
			is_host = bool(theater_diplomacy.call("are_hostile", player_faction_id, fid))
		if is_host:
			hostile_hq_count += 1
			if not bool(hq_n.get("is_in_standby")):
				active_hostile_hqs += 1
	if hostile_hq_count > 0 and active_hostile_hqs == 0:
		return "نصر هيمنة التزامن — تحييد كافة المقرات المعادية إلى وضع STANDBY!"

	# 3) مسار التحالف الدبلوماسي الأعظم
	if bool(player_built_keys.get("diplomatic_tower", false)) and theater_diplomacy != null:
		if int(theater_diplomacy.call("count_allies_for", player_faction_id)) >= 3:
			return "نصر التحالف الدبلوماسي الأعظم — بناء برج الخارجية وتوحيد 3 فصائل حليفة!"

	# 4) مسار التفوق العلمي والاقتصادي
	if player_built_keys.size() >= 6 and economy != null:
		if int(economy.get("alloys")) >= 1200 and int(economy.get("data_res")) >= 200:
			return "نصر التفوق العلمي والاقتصادي — إعمار 6+ منشآت وبلوغ ذروة السبائك والبيانات!"

	return ""
