class_name RTSMarketResearchSystem
extends Node

## نظام البنك المركزي + السوق المالي الديناميكي + مركز الأبحاث التكنولوجية لـ DEUS EX CODE.

signal finance_updated(credits: int, market_event_ar: String)
signal research_unlocked(tech_id: String, title_ar: String)
signal system_notice(message_ar: String)

var credits: float = 600.0 # الرصيد المالي الأولي كبداية
var bank_count: int = 0
var research_center_count: int = 0
var market_count: int = 0

var vault_deposit_active: bool = false
var vault_deposit_timer: float = 0.0
var vault_deposit_amount: int = 0
var active_loan_debt: int = 0

# أسعار السوق المالي (مقابل CREDITS لكل حزمة)
var alloy_price: int = 45 # لكل 50 ALLOYS
var data_price: int = 60  # لكل 20 DATA
var rare_price: int = 90  # لكل 10 RARE ELEMENTS
var current_market_event_ar: String = "استقرار نسبي في أسواق عام 2189"

var unlocked_techs: Dictionary = {
	"rail_rifle": false,
	"shield_matrix": false,
	"deep_core_drill": false,
	"oracle_forecast": false,
}

var _economy_ref: Node = null
var _mining_ref: Node2D = null
var _tick_timer: float = 0.0
var _market_timer: float = 25.0
var _event_idx: int = 0


func bind_refs(economy: Node, mining: Node2D) -> void:
	_economy_ref = economy
	_mining_ref = mining


func register_building_id(building_id: String) -> void:
	match building_id:
		"deus_bank":
			bank_count += 1
			system_notice.emit("🏦 تم تشغيل بنك DEUS المركزي — يولّد اعتمادات مالية ويفتح الودائع والقروض.")
		"deus_research_center":
			research_center_count += 1
			system_notice.emit("🔬 تم تشغيل مركز أبحاث DEUS — يولّد DATA ويفتح 4 ترقيات تكنولوجية.")
		"deus_financial_market":
			market_count += 1
			system_notice.emit("📈 تم تشغيل السوق المالي DEUS — يمكنك الآن بيع وشراء الموارد بالأسعار الحية.")
	finance_updated.emit(get_credits_int(), current_market_event_ar)


func get_credits_int() -> int:
	return int(credits)


func can_afford_credits(amount: int) -> bool:
	return amount <= 0 or int(credits) >= amount


func add_credits(amount: int, reason_ar: String = "") -> void:
	if amount <= 0:
		return
	credits += float(amount)
	finance_updated.emit(get_credits_int(), current_market_event_ar)
	if not reason_ar.is_empty():
		system_notice.emit("💵 +%d$ — %s" % [amount, reason_ar])


func spend_credits(amount: int, reason_ar: String = "") -> bool:
	if amount <= 0:
		return true
	if int(credits) < amount:
		system_notice.emit("الرصيد المالي غير كافٍ (المطلوب %d$، المتاح %d$)." % [amount, get_credits_int()])
		return false
	credits -= float(amount)
	finance_updated.emit(get_credits_int(), current_market_event_ar)
	if not reason_ar.is_empty():
		system_notice.emit("💸 -%d$ — %s" % [amount, reason_ar])
	return true


func on_mining_shipment_delivered(rare_amount: int) -> void:
	var credit_bonus: int = maxi(10, rare_amount * 4)
	add_credits(credit_bonus, "عائد شحنة تعدين (%d عناصر نادرة)" % rare_amount)


func market_sell_alloys_pack() -> bool:
	if market_count <= 0:
		system_notice.emit("ابنِ السوق المالي DEUS أولاً لتنفيذ الصفقات.")
		return false
	if _economy_ref == null or not bool(_economy_ref.call("spend_alloys", 50)):
		system_notice.emit("يلزم 50 معدنًا (ALLOYS) للبيع في السوق المالي.")
		return false
	add_credits(alloy_price, "تجارة: بيع 50 معدن في السوق المالي")
	return true


func _process(delta: float) -> void:
	_tick_timer += delta
	if _tick_timer >= 1.0:
		_tick_timer -= 1.0
		var changed: bool = false
		# عائد البنك الدوري (اعتمادات + فائدة بسيطة)
		if bank_count > 0:
			var income: float = float(bank_count) * 8.0 + minf(credits * 0.005, 15.0)
			if active_loan_debt > 0:
				var repay: int = mini(active_loan_debt, 5)
				active_loan_debt -= repay
				income = maxf(2.0, income - float(repay))
			credits += income
			changed = true

		# توليد DATA تلقائي من مركز الأبحاث
		if research_center_count > 0 and _economy_ref != null:
			_economy_ref.set("data_res", int(_economy_ref.get("data_res")) + research_center_count * 2)
			_economy_ref.call("_emit_now")

		# متابعة وديعة الخزينة الكمّية (30 ثانية -> +25% أرباح)
		if vault_deposit_active:
			vault_deposit_timer -= 1.0
			if vault_deposit_timer <= 0.0:
				var payout: int = roundi(float(vault_deposit_amount) * 1.25)
				credits += float(payout)
				vault_deposit_active = false
				vault_deposit_amount = 0
				changed = true
				system_notice.emit("🏦 نضجت وديعة الخزينة الكمّية! تم إضافة +%d CREDITS إلى رصيدك." % payout)

		if changed:
			finance_updated.emit(get_credits_int(), current_market_event_ar)

	if market_count > 0:
		_market_timer -= delta
		if _market_timer <= 0.0:
			_market_timer = 25.0
			rotate_market_event()


func rotate_market_event() -> void:
	var events: Array[Dictionary] = [
		{"msg": "⚔️ تصعيد من ARES: ارتفاع أسعار المعادن (+40%)", "alloy": 65, "data": 55, "rare": 90},
		{"msg": "🔮 عاصفة بيانات ORACLE: قفزة في سعر DATA (+50%)", "alloy": 45, "data": 90, "rare": 95},
		{"msg": "🌿 اضطراب بيئي من GAIA: ذروة سعر العناصر النادرة!", "alloy": 40, "data": 60, "rare": 135},
		{"msg": "🔥 طفرة تصنيع PROMETHEUS: توازن وفرص شراء قوية", "alloy": 35, "data": 50, "rare": 80},
	]
	var ev: Dictionary = events[_event_idx % events.size()]
	_event_idx += 1
	alloy_price = int(ev["alloy"])
	data_price = int(ev["data"])
	rare_price = int(ev["rare"])
	current_market_event_ar = str(ev["msg"])
	finance_updated.emit(get_credits_int(), current_market_event_ar)
	system_notice.emit("📈 السوق المالي: " + current_market_event_ar)


func start_quantum_deposit(amount: int = 120) -> bool:
	if bank_count <= 0:
		system_notice.emit("ابنِ بنك DEUS المركزي أولاً لفتح الودائع.")
		return false
	if vault_deposit_active or int(credits) < amount:
		system_notice.emit("رصيد الاعتمادات غير كافٍ أو توجد وديعة نشطة بالفعل.")
		return false
	credits -= float(amount)
	vault_deposit_active = true
	vault_deposit_amount = amount
	vault_deposit_timer = 30.0
	finance_updated.emit(get_credits_int(), current_market_event_ar)
	system_notice.emit("🏦 تم إيداع %d CREDITS في الخزينة الكمّية (عائد +25%% بعد 30 ثانية)." % amount)
	return true


func take_war_credit(amount: int = 150) -> bool:
	if bank_count <= 0:
		system_notice.emit("ابنِ بنك DEUS المركزي أولاً لطلب قرض حربي.")
		return false
	if active_loan_debt > 0:
		system_notice.emit("سدد القرض الحربي الحالي (%d) قبل طلب قرض جديد." % active_loan_debt)
		return false
	credits += float(amount)
	active_loan_debt = roundi(float(amount) * 1.15)
	finance_updated.emit(get_credits_int(), current_market_event_ar)
	system_notice.emit("🏦 تم صرف قرض حربي فوري +%d CREDITS (يُسدد تلقائيًا من عوائد البنك)." % amount)
	return true


func market_sell_rare_pack() -> bool:
	if market_count <= 0:
		system_notice.emit("ابنِ السوق المالي DEUS أولاً لتنفيذ الصفقات.")
		return false
	if _mining_ref == null or not bool(_mining_ref.call("spend_rare_elements", 10)):
		system_notice.emit("يلزم 10 عناصر نادرة للبيع في السوق المالي.")
		return false
	credits += float(rare_price)
	finance_updated.emit(get_credits_int(), current_market_event_ar)
	system_notice.emit("📈 تم بيع 10 عناصر نادرة مقابل +%d CREDITS." % rare_price)
	return true


func market_buy_alloys_pack() -> bool:
	if market_count <= 0:
		system_notice.emit("ابنِ السوق المالي DEUS أولاً لتنفيذ الصفقات.")
		return false
	if int(credits) < alloy_price or _economy_ref == null:
		system_notice.emit("رصيد الاعتمادات غير كافٍ لشراء حزمة المعادن (%d CREDITS)." % alloy_price)
		return false
	credits -= float(alloy_price)
	_economy_ref.set("alloys", float(_economy_ref.get("alloys")) + 50.0)
	_economy_ref.call("_emit_now")
	finance_updated.emit(get_credits_int(), current_market_event_ar)
	system_notice.emit("📈 تم شراء +50 ALLOYS مقابل %d CREDITS." % alloy_price)
	return true


func market_buy_data_pack() -> bool:
	if market_count <= 0:
		system_notice.emit("ابنِ السوق المالي DEUS أولاً لتنفيذ الصفقات.")
		return false
	if int(credits) < data_price or _economy_ref == null:
		system_notice.emit("رصيد الاعتمادات غير كافٍ لشراء حزمة البيانات (%d CREDITS)." % data_price)
		return false
	credits -= float(data_price)
	_economy_ref.set("data_res", int(_economy_ref.get("data_res")) + 20)
	_economy_ref.call("_emit_now")
	finance_updated.emit(get_credits_int(), current_market_event_ar)
	system_notice.emit("📈 تم شراء +20 DATA مقابل %d CREDITS." % data_price)
	return true


func unlock_research(tech_id: String) -> bool:
	if research_center_count <= 0:
		system_notice.emit("ابنِ مركز أبحاث DEUS أولاً لفتح الترقيات.")
		return false
	if bool(unlocked_techs.get(tech_id, false)):
		system_notice.emit("هذا البحث مكتمل بالفعل.")
		return false

	var data_cost: int = 25
	var rare_cost: int = 10
	var title_ar: String = tech_id
	match tech_id:
		"deep_core_drill":
			data_cost = 25; rare_cost = 10; title_ar = "حفّار العمق (+50% تعدين عناصر نادرة)"
		"rail_rifle":
			data_cost = 35; rare_cost = 10; title_ar = "تسليح Rail Rifle (+25% قوة النبضات)"
		"shield_matrix":
			data_cost = 30; rare_cost = 12; title_ar = "مصفوفة الدروع (تعزيز التزامن)"
		"oracle_forecast":
			data_cost = 40; rare_cost = 15; title_ar = "تنبؤ السوق المالي (كشف اتجاه الأسعار)"
		_:
			return false

	var cur_data: int = int(_economy_ref.get("data_res")) if _economy_ref != null else 0
	var cur_rare: int = int(_mining_ref.get("rare_elements")) if _mining_ref != null else 0
	if cur_data < data_cost or cur_rare < rare_cost:
		system_notice.emit("يلزم %d DATA و %d عنصر نادر لإتمام بحث: %s" % [data_cost, rare_cost, title_ar])
		return false

	_economy_ref.set("data_res", cur_data - data_cost)
	_economy_ref.call("_emit_now")
	_mining_ref.call("spend_rare_elements", rare_cost)
	unlocked_techs[tech_id] = true

	if tech_id == "deep_core_drill" and _mining_ref != null:
		_mining_ref.call("set_yield_multiplier", float(_mining_ref.get("yield_multiplier")) + 0.50)

	research_unlocked.emit(tech_id, title_ar)
	system_notice.emit("🔬 اكتمل البحث بنجاح: " + title_ar)
	return true
