class_name RTSDiplomacyManager
extends Node

## مدير العلاقات الخارجية والسياسية مع الفصائل الأربعة الأخرى (ARES, GAIA, ORACLE, PROMETHEUS).
## يُفعَّل عند بناء "برج العلاقات الخارجية والسياسية" (DEUS Diplomatic Tower) ويؤثر فعليًا في الموارد والسمعة والسياسة.

signal relations_changed(faction_id: String, new_score: int, status_ar: String)
signal diplomatic_event_logged(message_ar: String)
signal dispatch_ready(dispatch: Dictionary)
signal dispatch_resolved(accepted: bool, message_ar: String)
signal reinforcement_dispatched(faction_id: String, squad_spec: Dictionary)

const BRIEFING_INTERVAL_SEC: float = 180.0 # كل 3 دقائق (180 ثانية)
const REINFORCEMENT_COOLDOWN_SEC: float = 75.0

var relations: Dictionary = {
	"ares": -45,
	"gaia": 10,
	"oracle": 5,
	"prometheus": 20,
}

var treaties: Dictionary = {
	"ares": false,
	"gaia": false,
	"oracle": false,
	"prometheus": false,
}

var faction_names_ar: Dictionary = {
	"ares": "ARES — إله الحرب",
	"gaia": "GAIA — أم الحياة",
	"oracle": "ORACLE — العراف",
	"prometheus": "PROMETHEUS — حامل الشعلة",
}

var briefing_active: bool = false
var briefing_timer: float = BRIEFING_INTERVAL_SEC
var pending_dispatch: Dictionary = {}

var _proposal_index: int = 0
var _reinforcement_cooldowns: Dictionary = {
	"oracle": 0.0,
	"gaia": 0.0,
	"prometheus": 0.0,
}
var _economy_ref: Node = null
var _mining_ref: Node2D = null
var _building_mgr_ref: Node2D = null


func bind_telemetry_sources(economy: Node, mining: Node2D, building_mgr: Node2D) -> void:
	_economy_ref = economy
	_mining_ref = mining
	_building_mgr_ref = building_mgr


func start_periodic_briefings(trigger_initial: bool = false) -> void:
	briefing_active = true
	briefing_timer = BRIEFING_INTERVAL_SEC
	if trigger_initial:
		trigger_dispatch_now()


func get_seconds_until_next_dispatch() -> float:
	return maxf(0.0, briefing_timer)


func has_pending_dispatch() -> bool:
	return not pending_dispatch.is_empty()


func _process(delta: float) -> void:
	for fid: String in ["oracle", "gaia", "prometheus"]:
		var cd: float = float(_reinforcement_cooldowns.get(fid, 0.0))
		if cd > 0.0:
			_reinforcement_cooldowns[fid] = maxf(0.0, cd - delta)

	if not briefing_active:
		return
	if not pending_dispatch.is_empty():
		return
	briefing_timer -= delta
	if briefing_timer <= 0.0:
		briefing_timer = BRIEFING_INTERVAL_SEC
		trigger_dispatch_now()


func trigger_dispatch_now() -> Dictionary:
	var alloys_val: int = int(_economy_ref.call("get_alloys_int")) if _economy_ref != null else 0
	var energy_used: int = int(_economy_ref.get("energy_used")) if _economy_ref != null else 0
	var energy_cap: int = int(_economy_ref.get("energy_capacity")) if _economy_ref != null else 0
	var data_val: int = int(_economy_ref.get("data_res")) if _economy_ref != null else 0
	var rare_val: int = int(_mining_ref.get("rare_elements")) if _mining_ref != null else 0
	var caves_cnt: int = int(_mining_ref.call("get_active_cave_count")) if _mining_ref != null else 0
	var yield_mult: float = float(_mining_ref.get("yield_multiplier")) if _mining_ref != null else 1.0
	var buildings_cnt: int = 0
	if _building_mgr_ref != null:
		var blist: Array = _building_mgr_ref.get("_placed_buildings")
		buildings_cnt = blist.size()

	var proposals: Array[Dictionary] = [
		{
			"faction_id": "oracle",
			"title_ar": "مقترح ORACLE: تبادل بيانات استخباراتية",
			"details_ar": "يعرض نظام ORACLE تزويدك بـ +40 DATA مقابل 15 عنصرًا نادرًا من احتياطي التعدين.",
			"action_id": "oracle_data_accord",
			"decline_delta": -8,
		},
		{
			"faction_id": "gaia",
			"title_ar": "مقترح GAIA: ميثاق استدامة التعدين",
			"details_ar": "تعرض GAIA رفع كفاءة استخراج العناصر النادرة (+35%) مقابل 80 معدنًا (ALLOYS).",
			"action_id": "gaia_eco_pact",
			"decline_delta": -10,
		},
		{
			"faction_id": "ares",
			"title_ar": "مقترح ARES: اتفاقية عدم اعتداء مؤقتة",
			"details_ar": "يعرض ARES هدنة حدودية (+35 علاقة) مقابل 100 معدن (ALLOYS).",
			"action_id": "ares_ceasefire",
			"decline_delta": -12,
		},
		{
			"faction_id": "prometheus",
			"title_ar": "مقترح PROMETHEUS: صفقة عناصر نادرة وتطوير",
			"details_ar": "يعرض PROMETHEUS منحك +150 ALLOYS و +30 DATA مقابل 20 عنصرًا نادرًا.",
			"action_id": "prometheus_tech_exchange",
			"decline_delta": -8,
		},
	]
	var prop: Dictionary = proposals[_proposal_index % proposals.size()]
	_proposal_index += 1

	var report_txt: String = (
		"📊 احتياطي القاعدة والمباني (%d منشآت | %d كهف تعدين):\n"
		+ "• احتياطي العناصر النادرة: %d 💎 (كفاءة %.0f%%)\n"
		+ "• المعادن: %d 🔩 | الطاقة: %d/%d ⚡ | البيانات: %d 💾"
	) % [buildings_cnt, caves_cnt, rare_val, yield_mult * 100.0, alloys_val, energy_used, energy_cap, data_val]
	pending_dispatch = {
		"buildings_report_ar": report_txt,
		"proposal": prop,
	}
	briefing_timer = BRIEFING_INTERVAL_SEC
	dispatch_ready.emit(pending_dispatch)
	diplomatic_event_logged.emit("❓ وصل تقرير استراتيجي جديد ومقترح اتفاقية إلى برج الخارجية!")
	return pending_dispatch


func resolve_pending_dispatch(accept: bool) -> Dictionary:
	if pending_dispatch.is_empty():
		return {"ok": false, "msg": "لا توجد اتفاقية معلقة حاليًا."}
	var prop: Dictionary = pending_dispatch.get("proposal", {}) as Dictionary
	var res: Dictionary = {"ok": false, "msg": ""}
	if accept:
		res = execute_action(str(prop.get("action_id", "")), _economy_ref, _mining_ref)
		if bool(res.get("ok")):
			pending_dispatch = {}
			dispatch_resolved.emit(true, str(res.get("msg", "")))
	else:
		var fid: String = str(prop.get("faction_id", ""))
		var pen: int = int(prop.get("decline_delta", -8))
		adjust_relation(fid, pen, "تم رفض مقترح %s (%d علاقة)." % [str(faction_names_ar.get(fid, fid)), pen])
		pending_dispatch = {}
		res = {"ok": true, "msg": "تم رفض المقترح الدبلوماسي."}
		dispatch_resolved.emit(false, str(res["msg"]))
	return res


func get_relation(faction_id: String) -> int:
	return int(relations.get(faction_id, 0))


func get_status_ar(faction_id: String) -> String:
	var score: int = get_relation(faction_id)
	if bool(treaties.get(faction_id, false)) or score >= 60:
		return "حليف (ALLIED)"
	if score >= 20:
		return "ودّي (FRIENDLY)"
	if score > -20:
		return "محايد (NEUTRAL)"
	return "عدائي (HOSTILE)"


func is_allied(faction_id: String) -> bool:
	return bool(treaties.get(faction_id, false)) or get_relation(faction_id) >= 60


func get_reinforcement_cooldown(faction_id: String) -> float:
	return maxf(0.0, float(_reinforcement_cooldowns.get(faction_id, 0.0)))


func can_request_reinforcement(faction_id: String) -> bool:
	return (faction_id in ["oracle", "gaia", "prometheus"]) and is_allied(faction_id) and get_reinforcement_cooldown(faction_id) <= 0.0


func _build_reinforcement_spec(faction_id: String) -> Dictionary:
	match faction_id:
		"oracle":
			return {
				"faction_id": "oracle",
				"title_ar": "فرقة ليزر ORACLE",
				"tint": Color("#7DD3FC"),
				"building_heal": 0.0,
				"units": [
					{
						"kind": "bot", "sprite_path": "res://assets/processed/oracle/units/oracle_trooper.png",
						"scale": 0.125, "off_y": -22.0, "attack_range": 285.0, "attack_cooldown": 0.70, "max_sync": 110.0,
					},
					{
						"kind": "tank", "sprite_path": "res://assets/processed/oracle/vehicles/oracle_vehicle.png",
						"scale": 0.17, "off_y": -12.0, "attack_range": 300.0, "max_sync": 135.0,
					},
					{
						"kind": "bot", "sprite_path": "res://assets/processed/oracle/units/oracle_champion.png",
						"scale": 0.145, "off_y": -24.0, "attack_range": 295.0, "attack_cooldown": 0.68, "max_sync": 135.0,
					},
				],
			}
		"gaia":
			return {
				"faction_id": "gaia",
				"title_ar": "درع التوازن GAIA",
				"tint": Color("#FDE68A"),
				"building_heal": 20.0,
				"units": [
					{
						"kind": "tank", "sprite_path": "res://assets/processed/gaia/vehicles/gaia_vehicle.png",
						"scale": 0.175, "off_y": -12.0, "max_sync": 150.0, "attack_range": 295.0,
					},
					{
						"kind": "bot", "sprite_path": "res://assets/processed/gaia/units/gaia_champion.png",
						"scale": 0.145, "off_y": -24.0, "max_sync": 135.0, "attack_disruption": 26.0,
					},
					{
						"kind": "bot", "sprite_path": "res://assets/processed/gaia/units/gaia_trooper.png",
						"scale": 0.125, "off_y": -22.0, "max_sync": 110.0,
					},
				],
			}
		"prometheus":
			return {
				"faction_id": "prometheus",
				"title_ar": "فرقة اقتحام PROMETHEUS",
				"tint": Color("#6EE7B7"),
				"building_heal": 0.0,
				"units": [
					{
						"kind": "bot", "sprite_path": "res://assets/processed/prometheus/units/prometheus_trooper.png",
						"scale": 0.125, "off_y": -22.0, "attack_disruption": 24.0, "max_sync": 115.0,
					},
					{
						"kind": "tank", "sprite_path": "res://assets/processed/prometheus/vehicles/prometheus_vehicle.png",
						"scale": 0.17, "off_y": -12.0, "max_sync": 135.0, "attack_range": 280.0,
					},
					{
						"kind": "bot", "sprite_path": "res://assets/processed/prometheus/units/prometheus_champion.png",
						"scale": 0.145, "off_y": -24.0, "attack_disruption": 30.0, "max_sync": 140.0,
					},
				],
			}
	return {}


func request_allied_reinforcement(faction_id: String) -> Dictionary:
	if not (faction_id in ["oracle", "gaia", "prometheus"]):
		return {"ok": false, "msg": "هذا الفصيل لا يوفر تعزيزات عسكرية."}
	if not is_allied(faction_id):
		return {"ok": false, "msg": "يلزم توقيع اتفاقية تحالف مع %s أولاً." % str(faction_names_ar.get(faction_id, faction_id))}
	var cd: float = get_reinforcement_cooldown(faction_id)
	if cd > 0.0:
		return {"ok": false, "msg": "تعزيزات %s في فترة إعادة التجهيز (%d ثانية)." % [faction_id.to_upper(), ceili(cd)]}

	_reinforcement_cooldowns[faction_id] = REINFORCEMENT_COOLDOWN_SEC
	var spec: Dictionary = _build_reinforcement_spec(faction_id)
	reinforcement_dispatched.emit(faction_id, spec)
	var msg_ar: String = "🤝 وصلت %s لدعم الدفاع عن القاعدة!" % str(spec.get("title_ar", faction_id))
	diplomatic_event_logged.emit(msg_ar)
	return {"ok": true, "msg": msg_ar, "spec": spec}


func adjust_relation(faction_id: String, delta_score: int, reason_ar: String) -> int:
	if not relations.has(faction_id):
		return 0
	var next_val: int = clampi(int(relations[faction_id]) + delta_score, -100, 100)
	relations[faction_id] = next_val
	var st: String = get_status_ar(faction_id)
	relations_changed.emit(faction_id, next_val, st)
	diplomatic_event_logged.emit(reason_ar)
	return next_val


func execute_action(action_id: String, economy: Node, mining: Node2D) -> Dictionary:
	## ينفّذ قرارًا سياسيًا حقيقيًا له كلفة وأثر مباشر على الموارد والعلاقات
	var result: Dictionary = {"ok": false, "msg": ""}
	match action_id:
		"oracle_data_accord":
			# اتفاقية تبادل بيانات مع ORACLE: تكلف 15 عنصرًا نادرًا -> تمنح +40 DATA و +25 علاقة مع ORACLE
			if mining == null or not bool(mining.call("spend_rare_elements", 15)):
				result["msg"] = "يلزم 15 عنصرًا نادرًا لإبرام اتفاقية البيانات مع ORACLE."
				return result
			var was_oracle_ally: bool = is_allied("oracle")
			if economy != null:
				economy.set("data_res", int(economy.get("data_res")) + 40)
				economy.call("_emit_now")
			treaties["oracle"] = true
			adjust_relation("oracle", 25, "تم توقيع اتفاقية تبادل المعرفة مع ORACLE (+40 DATA).")
			if not was_oracle_ally:
				_reinforcement_cooldowns["oracle"] = 25.0
				reinforcement_dispatched.emit("oracle", _build_reinforcement_spec("oracle"))
			result = {"ok": true, "msg": "تم توقيع اتفاقية ORACLE بنجاح (+40 DATA)"}

		"gaia_eco_pact":
			# ميثاق التوازن البيئي مع GAIA: يكلف 80 ALLOYS -> يرفع إنتاج كهف التعدين +35% وعلاقة GAIA +30
			if economy == null or not bool(economy.call("spend_alloys", 80)):
				result["msg"] = "يلزم 80 معدنًا (ALLOYS) لإبرام الميثاق البيئي مع GAIA."
				return result
			var was_gaia_ally: bool = is_allied("gaia")
			if mining != null:
				var cur_m: float = float(mining.get("yield_multiplier"))
				mining.call("set_yield_multiplier", cur_m + 0.35)
			treaties["gaia"] = true
			adjust_relation("gaia", 30, "ميثاق GAIA البيئي مفعّل: كفاءة تعدين البلورات النادرة ارتفعت (+35%).")
			if not was_gaia_ally:
				_reinforcement_cooldowns["gaia"] = 25.0
				reinforcement_dispatched.emit("gaia", _build_reinforcement_spec("gaia"))
			result = {"ok": true, "msg": "تم تفعيل ميثاق GAIA البيئي (+35% تعدين)"}

		"ares_ceasefire":
			# هدنة تكتيكية مع ARES: تكلف 100 ALLOYS -> ترفع علاقة ARES +35 وتخفض التوتر العسكري
			if economy == null or not bool(economy.call("spend_alloys", 100)):
				result["msg"] = "يلزم 100 معدن (ALLOYS) لتمويل الهدنة التكتيكية مع ARES."
				return result
			treaties["ares"] = true
			adjust_relation("ares", 35, "تم إبرام هدنة تكتيكية مؤقتة مع ARES وتخفيض التوتر الحدودي.")
			result = {"ok": true, "msg": "تم توقيع هدنة ARES بنجاح"}

		"prometheus_tech_exchange":
			# تبادل تقني مع PROMETHEUS: يكلف 20 عنصرًا نادرًا -> يمنح +150 ALLOYS و +30 DATA و +25 علاقة
			if mining == null or not bool(mining.call("spend_rare_elements", 20)):
				result["msg"] = "يلزم 20 عنصرًا نادرًا للتبادل التقني مع PROMETHEUS."
				return result
			var was_prom_ally: bool = is_allied("prometheus")
			if economy != null:
				economy.set("alloys", float(economy.get("alloys")) + 150.0)
				economy.set("data_res", int(economy.get("data_res")) + 30)
				economy.call("_emit_now")
			treaties["prometheus"] = true
			adjust_relation("prometheus", 25, "تم التبادل التقني مع PROMETHEUS (+150 ALLOYS, +30 DATA).")
			if not was_prom_ally:
				_reinforcement_cooldowns["prometheus"] = 25.0
				reinforcement_dispatched.emit("prometheus", _build_reinforcement_spec("prometheus"))
			result = {"ok": true, "msg": "تم التبادل التقني مع PROMETHEUS بنجاح"}

		_:
			result["msg"] = "إجراء دبلوماسي غير معروف: " + action_id

	return result
