class_name RTSProgressionTree
extends Node

## شجرة التدرج المنطقي والترقيات المشروطة (Tiered Build + Research + Building Upgrades Lv.1..Lv.3).
## كل منشأة وكل ترقية لها شروط منطقية واضحة: مبنى سابق + مرحلة اقتصادية + مهارة مكتسبة من مركز الأبحاث.

signal tree_updated()
signal building_upgraded(building_id: String, new_level: int, effect_ar: String)
signal skill_researched(skill_id: String, title_ar: String)
signal notice_emitted(message_ar: String)

var building_levels: Dictionary = {
	"deus_power_plant": 1,
	"deus_unit_factory": 1,
	"deus_mining_cave": 1,
	"deus_bank": 1,
	"deus_research_center": 1,
	"deus_financial_market": 1,
	"deus_diplomatic_tower": 1,
}

var unlocked_skills: Dictionary = {
	"grid_overclock": false,
	"deep_core_drill": false,
	"rail_rifle": false,
	"quantum_ledger": false,
	"shield_matrix": false,
	"oracle_forecast": false,
}

var _building_mgr: Node2D = null
var _economy: Node = null
var _mining: Node2D = null
var _market_research: Node = null


func bind_systems(building_mgr: Node2D, economy: Node, mining: Node2D, market_research: Node) -> void:
	_building_mgr = building_mgr
	_economy = economy
	_mining = mining
	_market_research = market_research


func get_building_rules() -> Array[Dictionary]:
	return [
		{
			"id": "deus_power_plant",
			"tier": 1,
			"name_ar": "محطة طاقة DEUS",
			"req_buildings": [],
			"req_credits": 80,
			"credit_cost": 80,
			"req_skill": "",
			"cost_label": "120 🔩 + 80$",
		},
		{
			"id": "deus_unit_factory",
			"tier": 2,
			"name_ar": "مصنع وحدات DEUS",
			"req_buildings": ["deus_power_plant"],
			"req_credits": 140,
			"credit_cost": 140,
			"req_skill": "",
			"cost_label": "180 🔩 + 140$",
		},
		{
			"id": "deus_mining_cave",
			"tier": 2,
			"name_ar": "كهف تعدين العناصر النادرة",
			"req_buildings": ["deus_power_plant"],
			"req_credits": 110,
			"credit_cost": 110,
			"req_skill": "",
			"cost_label": "150 🔩 + 110$",
		},
		{
			"id": "deus_bank",
			"tier": 3,
			"name_ar": "بنك DEUS المركزي",
			"req_buildings": ["deus_mining_cave"],
			"req_credits": 120,
			"credit_cost": 120,
			"req_skill": "",
			"cost_label": "140 🔩 + 120$",
		},
		{
			"id": "deus_research_center",
			"tier": 3,
			"name_ar": "مركز أبحاث DEUS",
			"req_buildings": ["deus_mining_cave"],
			"req_credits": 130,
			"credit_cost": 130,
			"req_skill": "",
			"cost_label": "160 🔩 + 130$",
		},
		{
			"id": "deus_financial_market",
			"tier": 4,
			"name_ar": "السوق المالي DEUS",
			"req_buildings": ["deus_bank"],
			"req_credits": 200,
			"credit_cost": 160,
			"req_skill": "",
			"cost_label": "180 🔩 + 160$",
		},
		{
			"id": "deus_diplomatic_tower",
			"tier": 4,
			"name_ar": "برج العلاقات الخارجية",
			"req_buildings": ["deus_bank", "deus_research_center"],
			"req_credits": 220,
			"credit_cost": 180,
			"req_skill": "",
			"cost_label": "200 🔩 + 180$",
		},
	]


func get_building_credit_cost(building_id: String) -> int:
	for r: Dictionary in get_building_rules():
		if str(r["id"]) == building_id:
			return int(r.get("credit_cost", 0))
	return 0


func get_unit_credit_cost(unit_id: String) -> int:
	match unit_id:
		"deus_recon_drone": return 50
		"deus_combat_bot": return 75
		"deus_medium_tank": return 130
		"deus_civilian_engineer", "deus_maintenance_drone": return 45
		"deus_civilian_drone", "deus_medevac_helicopter": return 55
	if unit_id.ends_with("_maintenance_drone"):
		return 45
	if unit_id.ends_with("_medevac_helicopter"):
		return 55
	if unit_id.ends_with("_vehicle") or unit_id.ends_with("_assault_tank"):
		return 130
	return 50


func get_research_skills() -> Array[Dictionary]:
	return [
		{
			"id": "grid_overclock", "name_ar": "مهارة: هندسة الشبكة الكهربائية",
			"data_cost": 15, "rare_cost": 5, "effect_ar": "تفتح ترقية محطة الطاقة Lv.2 (+60 ⚡)",
		},
		{
			"id": "deep_core_drill", "name_ar": "مهارة: حفّار الأعماق البلوري",
			"data_cost": 20, "rare_cost": 8, "effect_ar": "تفتح ترقية كهف التعدين Lv.2 (+50% نادر)",
		},
		{
			"id": "rail_rifle", "name_ar": "مهارة: مدافع Rail Rifle",
			"data_cost": 25, "rare_cost": 10, "effect_ar": "تفتح ترقية مصنع الوحدات والدبابة المتقدمة",
		},
		{
			"id": "quantum_ledger", "name_ar": "مهارة: السجل المالي الكمّي",
			"data_cost": 25, "rare_cost": 10, "effect_ar": "تفتح ترقية بنك DEUS Lv.2 (مضاعفة العائد)",
		},
		{
			"id": "shield_matrix", "name_ar": "مهارة: مصفوفة التزامن والدروع",
			"data_cost": 30, "rare_cost": 12,
			"effect_ar": "تفتح ترقية مركز الأبحاث Lv.2 (مضاعفة DATA)",
		},
		{
			"id": "oracle_forecast", "name_ar": "مهارة: التنبؤ الاستراتيجي (ORACLE)",
			"data_cost": 35, "rare_cost": 14,
			"effect_ar": "تفتح ترقية السوق المالي وبرج الخارجية Lv.2",
		},
	]


func get_upgrade_rules() -> Array[Dictionary]:
	return [
		{
			"building_id": "deus_power_plant", "name_ar": "ترقية محطة الطاقة",
			"req_skill": "grid_overclock", "alloy_cost": 100, "credit_cost": 100,
			"effect_ar": "+60 سعة طاقة ⚡",
		},
		{
			"building_id": "deus_mining_cave", "name_ar": "ترقية كهف التعدين",
			"req_skill": "deep_core_drill", "alloy_cost": 120, "credit_cost": 120,
			"effect_ar": "+50% إنتاج عناصر نادرة 💎",
		},
		{
			"building_id": "deus_unit_factory", "name_ar": "ترقية مصنع الوحدات",
			"req_skill": "rail_rifle", "alloy_cost": 140, "credit_cost": 130,
			"effect_ar": "+25% قوة النبضات القتالية ⚔️",
		},
		{
			"building_id": "deus_bank", "name_ar": "ترقية بنك DEUS",
			"req_skill": "quantum_ledger", "alloy_cost": 130, "credit_cost": 160,
			"effect_ar": "مضاعفة عوائد البنك الدورية 💵",
		},
		{
			"building_id": "deus_research_center", "name_ar": "ترقية مركز الأبحاث",
			"req_skill": "shield_matrix", "alloy_cost": 130, "credit_cost": 150,
			"effect_ar": "مضاعفة توليد DATA 💾",
		},
		{
			"building_id": "deus_financial_market", "name_ar": "ترقية السوق المالي",
			"req_skill": "oracle_forecast", "alloy_cost": 160, "credit_cost": 180,
			"effect_ar": "+25% أرباح بيع العناصر النادرة 📈",
		},
		{
			"building_id": "deus_diplomatic_tower", "name_ar": "ترقية برج الخارجية",
			"req_skill": "oracle_forecast", "alloy_cost": 180, "credit_cost": 200,
			"effect_ar": "تعزيز النفوذ والعلاقات الدبلوماسية 🏛️",
		},
	]


func _has_built(building_id: String) -> bool:
	if _building_mgr == null:
		return false
	return bool(_building_mgr.call("has_building", building_id))


func _get_credits() -> int:
	if _market_research == null:
		return 0
	return int(_market_research.call("get_credits_int"))


func check_building_unlock(building_id: String) -> Dictionary:
	for rule: Dictionary in get_building_rules():
		if str(rule["id"]) == building_id:
			var missing: Array[String] = []
			for req_b: String in rule["req_buildings"]:
				if not _has_built(req_b):
					missing.append(_friendly_building_name(req_b))
			var req_c: int = int(rule["req_credits"])
			if req_c > 0 and _get_credits() < req_c:
				missing.append("رصيد %d$" % req_c)
			var req_sk: String = str(rule["req_skill"])
			if not req_sk.is_empty() and not bool(unlocked_skills.get(req_sk, false)):
				missing.append("مهارة " + req_sk)
			if missing.is_empty():
				return {"unlocked": true, "reason": "جاهز للبناء (Tier %d)" % int(rule["tier"])}
			return {"unlocked": false, "reason": "يتطلب: " + " + ".join(missing)}
	return {"unlocked": true, "reason": ""}


func check_unit_unlock(unit_id: String) -> Dictionary:
	var c_cost: int = get_unit_credit_cost(unit_id)
	if unit_id == "deus_civilian_engineer" or unit_id == "deus_maintenance_drone":
		if _get_credits() < c_cost:
			return {"unlocked": false, "reason": "يتطلب رصيد %d$" % c_cost}
		return {"unlocked": true, "reason": "درون هندسة (+10%% تعدين | " + str(c_cost) + "$)"}
	if unit_id == "deus_civilian_drone" or unit_id == "deus_medevac_helicopter":
		if not _has_built("deus_power_plant"):
			return {"unlocked": false, "reason": "يتطلب بناء محطة الطاقة أولاً"}
		if _get_credits() < c_cost:
			return {"unlocked": false, "reason": "يتطلب رصيد %d$" % c_cost}
		return {"unlocked": true, "reason": "مروحية إسناد وصيانة (" + str(c_cost) + "$)"}
	if not _has_built("deus_unit_factory"):
		return {"unlocked": false, "reason": "يتطلب بناء مصنع وحدات DEUS أولاً"}
	if unit_id == "deus_medium_tank" and not bool(unlocked_skills.get("rail_rifle", false)):
		return {"unlocked": false, "reason": "يتطلب مهارة: مدافع Rail Rifle من مركز الأبحاث"}
	if _get_credits() < c_cost:
		return {"unlocked": false, "reason": "يتطلب رصيد %d$" % c_cost}
	return {"unlocked": true, "reason": "جاهز للإنتاج (%d$)" % c_cost}


func research_skill(skill_id: String) -> Dictionary:
	if not _has_built("deus_research_center"):
		var msg := "يجب بناء مركز أبحاث DEUS أولاً لاكتساب المهارات."
		notice_emitted.emit(msg)
		return {"ok": false, "msg": msg}
	if bool(unlocked_skills.get(skill_id, false)):
		return {"ok": false, "msg": "المهارة مكتسبة بالفعل."}

	for sk: Dictionary in get_research_skills():
		if str(sk["id"]) == skill_id:
			var d_cost: int = int(sk["data_cost"])
			var r_cost: int = int(sk["rare_cost"])
			var cur_d: int = int(_economy.get("data_res")) if _economy != null else 0
			var cur_r: int = int(_mining.get("rare_elements")) if _mining != null else 0
			if cur_d < d_cost or cur_r < r_cost:
				var err := "يلزم %d DATA و %d عنصر نادر لاكتساب: %s" % [d_cost, r_cost, str(sk["name_ar"])]
				notice_emitted.emit(err)
				return {"ok": false, "msg": err}
			_economy.set("data_res", cur_d - d_cost)
			_economy.call("_emit_now")
			_mining.call("spend_rare_elements", r_cost)
			unlocked_skills[skill_id] = true
			var ok_msg := "🔬 تم اكتساب %s!" % str(sk["name_ar"])
			skill_researched.emit(skill_id, str(sk["name_ar"]))
			notice_emitted.emit(ok_msg)
			tree_updated.emit()
			return {"ok": true, "msg": ok_msg}
	return {"ok": false, "msg": "مهارة غير معروفة."}


func check_upgrade_unlock(building_id: String) -> Dictionary:
	var cur_lv: int = int(building_levels.get(building_id, 1))
	if cur_lv >= 3:
		return {"unlocked": false, "reason": "أقصى مستوى (Lv.3)"}
	if not _has_built(building_id):
		return {"unlocked": false, "reason": "ابنِ المنشأة أولاً"}
	for rule: Dictionary in get_upgrade_rules():
		if str(rule["building_id"]) == building_id:
			var sk: String = str(rule["req_skill"])
			if not sk.is_empty() and not bool(unlocked_skills.get(sk, false)):
				return {"unlocked": false, "reason": "يتطلب بحث مهارة: " + _friendly_skill_name(sk)}
			var a_cost: int = int(rule["alloy_cost"]) * cur_lv
			var c_cost: int = int(rule["credit_cost"]) * cur_lv
			var cur_a: int = int(_economy.call("get_alloys_int")) if _economy != null else 0
			var cur_c: int = _get_credits()
			if cur_a < a_cost or cur_c < c_cost:
				return {"unlocked": false, "reason": "التكلفة: %d 🔩 + %d$" % [a_cost, c_cost]}
			return {"unlocked": true, "reason": "جاهز للترقية إلى Lv.%d (%d 🔩 + %d$)" % [cur_lv + 1, a_cost, c_cost]}
	return {"unlocked": false, "reason": "غير متاح"}


func upgrade_building(building_id: String) -> Dictionary:
	var chk: Dictionary = check_upgrade_unlock(building_id)
	if not bool(chk["unlocked"]):
		notice_emitted.emit("لا يمكن الترقية: " + str(chk["reason"]))
		return {"ok": false, "msg": str(chk["reason"])}

	var cur_lv: int = int(building_levels.get(building_id, 1))
	for rule: Dictionary in get_upgrade_rules():
		if str(rule["building_id"]) == building_id:
			var a_cost: int = int(rule["alloy_cost"]) * cur_lv
			var c_cost: int = int(rule["credit_cost"]) * cur_lv
			_economy.call("spend_alloys", a_cost)
			_market_research.call("spend_credits", c_cost, "ترقية %s" % _friendly_building_name(building_id))

			var new_lv: int = cur_lv + 1
			building_levels[building_id] = new_lv
			_apply_upgrade_effect(building_id)
			var msg := "⬆️ تمت ترقية %s إلى Lv.%d (%s)" % [_friendly_building_name(building_id), new_lv, str(rule["effect_ar"])]
			building_upgraded.emit(building_id, new_lv, str(rule["effect_ar"]))
			notice_emitted.emit(msg)
			tree_updated.emit()
			return {"ok": true, "msg": msg}
	return {"ok": false, "msg": "خطأ في الترقية."}


func _apply_upgrade_effect(building_id: String) -> void:
	match building_id:
		"deus_power_plant":
			if _economy != null:
				_economy.call("register_building", 60, 0, 0.0)
		"deus_mining_cave":
			if _mining != null:
				_mining.call("set_yield_multiplier", float(_mining.get("yield_multiplier")) + 0.50)
		"deus_bank":
			if _market_research != null:
				_market_research.set("bank_count", int(_market_research.get("bank_count")) + 1)
		"deus_research_center":
			if _market_research != null:
				_market_research.set("research_center_count", int(_market_research.get("research_center_count")) + 1)
		"deus_financial_market":
			if _market_research != null:
				_market_research.set("rare_price", roundi(float(_market_research.get("rare_price")) * 1.25))


func _friendly_building_name(bid: String) -> String:
	for r: Dictionary in get_building_rules():
		if str(r["id"]) == bid:
			return str(r["name_ar"])
	return bid


func _friendly_skill_name(sid: String) -> String:
	for s: Dictionary in get_research_skills():
		if str(s["id"]) == sid:
			return str(s["name_ar"])
	return sid
