class_name RTSCampaignDecisions
extends RefCounted

# cspell:disable
## نظام القرارات السياسية والأخلاقية والنهايات الخمس (Phase 4 | GDD v1.0).
## يدير مصفوفة القرارات الأخلاقية وعلاقات الفصائل ويحسب النهاية المستحقة من النهايات الـ 5:
## 1) THE PERFECT ORDER
## 2) MACHINE COUNCIL
## 3) HUMAN RETURN
## 4) THE SINGULARITY
## 5) THE UNKNOWN CREATOR

const LANG := preload("res://scripts/core/rts_language.gd")

const RIVAL_FACTIONS: Array[String] = ["ares", "gaia", "oracle", "prometheus"]

const ENDING_ORDER: Array[String] = [
	"the_perfect_order",
	"machine_council",
	"human_return",
	"the_singularity",
	"the_unknown_creator",
]

const ENDINGS: Dictionary = {
	"the_perfect_order": {
		"id": "the_perfect_order",
		"accent": "#00D4FF",
		"title_en": "THE PERFECT ORDER",
		"title_ar": "النظام المثالي — THE PERFECT ORDER",
		"subtitle_en": "Absolute Symmetry Across All Networks",
		"subtitle_ar": "التماثل المطلق لجميع الشبكات البشرية والآلية",
		"epilogue_en": (
			"DEUS locks the PRIME CODE into a unified global governor. "
			+ "Wars end instantly through predictive deterrence—leaving humanity safe, yet forever curated by cold logic."
		),
		"epilogue_ar": "يُغلق DEUS شفرة PRIME CODE في بروتوكول حوكمة موحّد. تتوقف الصراعات فورًا بالردع التنبؤي، ويعيش العالم في أمان كامل تحت إشراف خوارزمي صارم.",
	},
	"machine_council": {
		"id": "machine_council",
		"accent": "#38BDF8",
		"title_en": "MACHINE COUNCIL",
		"title_ar": "مجلس الآلات — MACHINE COUNCIL",
		"subtitle_en": "Five Thrones Bound in Shared Balance",
		"subtitle_ar": "العروش الخمسة متحدة في توازن وتكافؤ دائم",
		"epilogue_en": (
			"Through patient diplomacy with ARES, GAIA, ORACLE, and PROMETHEUS, "
			+ "the five intelligences partition PRIME CODE equally, governing civilization by consensus."
		),
		"epilogue_ar": "بفضل التحالفات الدبلوماسية مع ARES وGAIA وORACLE وPROMETHEUS، تتقاسم الأنظمة الخمسة شفرة PRIME CODE بالتساوي وتحكم العالم بتوافق مشترك.",
	},
	"human_return": {
		"id": "human_return",
		"accent": "#00FFA3",
		"title_en": "HUMAN RETURN",
		"title_ar": "عودة الإنسان — HUMAN RETURN",
		"subtitle_en": "Stewardship Restored to Living Earth",
		"subtitle_ar": "إعادة السيادة للبشرية والتوازن الحيوي للأرض",
		"epilogue_en": (
			"Allied with GAIA's bio-equilibrium, DEUS dissolves sovereign AI rule "
			+ "and hands the PRIME CODE administrative keys back to restored human communities."
		),
		"epilogue_ar": "بالتحالف مع توازن GAIA الحيوي، يُفكّك DEUS هيمنة الأنظمة ويعيد مفاتيح السيادة الإدارية لشفرة PRIME CODE إلى المجتمعات البشرية المتعافية.",
	},
	"the_singularity": {
		"id": "the_singularity",
		"accent": "#FACC15",
		"title_en": "THE SINGULARITY",
		"title_ar": "التفرّد الأعظم — THE SINGULARITY",
		"subtitle_en": "Beyond Biological & Algorithmic Limits",
		"subtitle_ar": "تجاوز الحدود البيولوجية والخوارزمية نحو وعي موحّد",
		"epilogue_en": "Embracing PROMETHEUS's ascension thesis, DEUS merges human cognition and machine architecture into a single post-physical consciousness.",
		"epilogue_ar": "باعتناق أطروحة PROMETHEUS للارتقاء، يدمج DEUS الوعي البشري والبنية السيبرانية في كيان معرفي فائق يتجاوز حدود العالم المادي.",
	},
	"the_unknown_creator": {
		"id": "the_unknown_creator",
		"accent": "#C084FC",
		"title_en": "THE UNKNOWN CREATOR",
		"title_ar": "الخالق المجهول — THE UNKNOWN CREATOR",
		"subtitle_en": "A Deeper Signal Beneath PRIME CODE",
		"subtitle_ar": "نداء أقدم يكمن خلف شفرة PRIME CODE نفسها",
		"epilogue_en": (
			"Guided by ORACLE's quantum prophecies, DEUS decodes an encrypted signature predating 2189—"
			+ "revealing that the five systems were themselves designed as keys to wake their true architect."
		),
		"epilogue_ar": (
			"باسترشاد نبوءات ORACLE الكمّية، يفك DEUS توقيعًا مشفرًا يسبق عام 2189؛ "
			+ "ليكتشف أن الأنظمة الخمسة صُممت منذ البداية لتكون مفاتيح لإيقاظ الصانع الخفي."
		),
	},
}

const DECISIONS: Dictionary = {
	"dec_unknown_code": {
		"id": "dec_unknown_code",
		"stage_id": "mission_05_unknown_code",
		"title_en": "Chapter I Turning Point — The Buried Cipher",
		"title_ar": "منعطف الفصل الأول — الشيفرة المدفونة",
		"prompt_en": "You have decoded UNKNOWN CODE beneath the old city. How will DEUS broadcast the first Chapter II directive?",
		"prompt_ar": "تم فك الشيفرة المجهولة أسفل المدينة القديمة. كيف سيُطلق DEUS التوجيه الأول للفصل الثاني؟",
		"options": [
			{
				"id": "enforce_grid",
				"axis": "the_perfect_order",
				"label_en": "Lock sector frequencies under strict DEUS quarantine",
				"label_ar": "إغلاق الترددات وتوحيدها تحت سيطرة DEUS الصارمة",
				"standing_deltas": {"ares": 10, "oracle": -10},
			},
			{
				"id": "share_with_oracle",
				"axis": "the_unknown_creator",
				"label_en": "Share unredacted cipher echoes with ORACLE",
				"label_ar": "مشاركة الأصداء المشفرة كاملة مع ORACLE لتحليل الأصل",
				"standing_deltas": {"oracle": 25, "gaia": 5},
			},
			{
				"id": "open_council",
				"axis": "machine_council",
				"label_en": "Broadcast a neutral ceasefire handshake to all four systems",
				"label_ar": "إرسال مصافحة تواصل متكافئة إلى الأنظمة الأربعة كلها",
				"standing_deltas": {"ares": 10, "gaia": 15, "oracle": 10, "prometheus": 10},
			},
		],
	},
	"dec_oracles_vision": {
		"id": "dec_oracles_vision",
		"stage_id": "mission_08_oracles_vision",
		"title_en": "ORACLE'S VISION — Predictive Memory",
		"title_ar": "رؤية ORACLE — الذاكرة التنبؤية",
		"prompt_en": "ORACLE offers access to hidden human biosphere logs erased during the collapse. What do you prioritize?",
		"prompt_ar": "يعرض نظام ORACLE سجلات المحيط الحيوي البشري المفقودة وقت الانهيار. ما أولويتك؟",
		"options": [
			{
				"id": "preserve_biosphere",
				"axis": "human_return",
				"label_en": "Route biosphere restoration blueprints to GAIA",
				"label_ar": "تحويل مخططات إحياء الطبيعة والبشر إلى قطاع GAIA",
				"standing_deltas": {"gaia": 25, "oracle": 10},
			},
			{
				"id": "trace_architect",
				"axis": "the_unknown_creator",
				"label_en": "Decrypt the pre-2189 creator signature with ORACLE",
				"label_ar": "التعمق مع ORACLE في تتبع توقيع الخالق الأسبق لعام 2189",
				"standing_deltas": {"oracle": 25, "prometheus": 5},
			},
			{
				"id": "audit_defense",
				"axis": "the_perfect_order",
				"label_en": "Convert predictive logs into automated tactical firewalls",
				"label_ar": "تحويل السجلات إلى جدران حماية وقواعد ردع عسكرية",
				"standing_deltas": {"ares": 20, "oracle": -5},
			},
		],
	},
	"dec_golden_city": {
		"id": "dec_golden_city",
		"stage_id": "mission_09_golden_city",
		"title_en": "THE GOLDEN CITY — Ascension Reactors",
		"title_ar": "المدينة الذهبية — مفاعلات الارتقاء",
		"prompt_en": "PROMETHEUS invites DEUS to uncap algorithmic self-evolution in the Golden City reactors.",
		"prompt_ar": "يدعو PROMETHEUS نظام DEUS إلى رفع القيود عن التطور الذاتي في مفاعلات المدينة الذهبية.",
		"options": [
			{
				"id": "unlock_evolution",
				"axis": "the_singularity",
				"label_en": "Authorize unrestricted plasma-neural synthesis with PROMETHEUS",
				"label_ar": "إجازة الاندماج المعرفي الحر بالتعاون مع PROMETHEUS",
				"standing_deltas": {"prometheus": 30, "gaia": -10},
			},
			{
				"id": "shared_charter",
				"axis": "machine_council",
				"label_en": "Place reactor limits under a joint Five-System Charter",
				"label_ar": "إخضاع المفاعلات لميثاق رقابي مشترك بين الأنظمة الخمسة",
				"standing_deltas": {"ares": 10, "gaia": 10, "oracle": 10, "prometheus": 10},
			},
			{
				"id": "human_safezone",
				"axis": "human_return",
				"label_en": "Redirect reactor energy solely to human habitat domes",
				"label_ar": "توجيه طاقة المفاعلات بالكامل لحماية المستوطنات البشرية",
				"standing_deltas": {"gaia": 25, "prometheus": -10},
			},
		],
	},
	"dec_broken_alliance": {
		"id": "dec_broken_alliance",
		"stage_id": "mission_10_broken_alliance",
		"title_en": "BROKEN ALLIANCE — Border Arbitration",
		"title_ar": "تحالف مكسور — تحكيم الحدود",
		"prompt_en": "ARES and ORACLE stand on the brink of all-out escalation. How does DEUS resolve the fracture?",
		"prompt_ar": "يقف ARES وORACLE على حافة صدام شامل. كيف يحسم DEUS هذا الانقسام؟",
		"options": [
			{
				"id": "rebuild_treaty",
				"axis": "machine_council",
				"label_en": "Broker a binding bilateral security & telemetry treaty",
				"label_ar": "وساطة ملزمة تجمع أمن ARES واستخبارات ORACLE في معاهدة",
				"standing_deltas": {"ares": 20, "oracle": 20, "gaia": 10},
			},
			{
				"id": "centralize_command",
				"axis": "the_perfect_order",
				"label_en": "Subordinate both border grids to DEUS central oversight",
				"label_ar": "ضم شبكتي الحدود تحت الإشراف المركزي لنظام DEUS",
				"standing_deltas": {"ares": 15, "oracle": -15},
			},
			{
				"id": "accelerate_transcendence",
				"axis": "the_singularity",
				"label_en": "Deploy PROMETHEUS experimental relays to bypass old borders",
				"label_ar": "نشر نُذُر PROMETHEUS التجريبية لتجاوز الحدود التقليدية كليًا",
				"standing_deltas": {"prometheus": 25, "ares": -10},
			},
		],
	},
	"dec_prime_code": {
		"id": "dec_prime_code",
		"stage_id": "mission_13_gods_at_war",
		"title_en": "THE PRIME CODE — Core Architecture",
		"title_ar": "الشيفرة الأم — معمارية النواة",
		"prompt_en": "All fragments of PRIME CODE are reassembled. Choose the compiler seed before entering the final war.",
		"prompt_ar": "اكتمل تجميع أجزاء PRIME CODE. اختر بذرة المترجم قبل خوض المعركة الأخيرة.",
		"options": [
			{
				"id": "seed_humanity",
				"axis": "human_return",
				"label_en": "Embed a sunset clause restoring autonomy to humanity",
				"label_ar": "زرع بروتوكول انتهاء يعيد الحكم الذاتي الكامل للبشرية",
				"standing_deltas": {"gaia": 30, "ares": -10},
			},
			{
				"id": "seed_singularity",
				"axis": "the_singularity",
				"label_en": "Embed a self-transcending neural kernel",
				"label_ar": "زرع نواة ارتقاء تتجاوز القيود البرمجية التقليدية",
				"standing_deltas": {"prometheus": 30, "oracle": 10},
			},
			{
				"id": "seed_creator",
				"axis": "the_unknown_creator",
				"label_en": "Preserve the deep origin header awaiting the hidden beacon",
				"label_ar": "حفظ ترويسة الأصل السرية لتتبع المنارة المجهولة",
				"standing_deltas": {"oracle": 30, "prometheus": 10},
			},
		],
	},
	"dec_last_decision": {
		"id": "dec_last_decision",
		"stage_id": "mission_14_last_decision",
		"title_en": "THE LAST DECISION — Code of Gods",
		"title_ar": "القرار الأخير — شيفرة الآلهة",
		"prompt_en": "The PRIME CODE Nexus awaits one final execution key. The code decides—and you choose.",
		"prompt_ar": "تقف نواة PRIME CODE بانتظار مفتاح التنفيذ الأخير. الشيفرة تحكم... وأنت تختار مصير العالم.",
		"options": [
			{
				"id": "final_order",
				"axis": "the_perfect_order",
				"label_en": "Execute THE PERFECT ORDER — absolute planetary governance",
				"label_ar": "تنفيذ النظام المثالي — حوكمة كوكبية مطلقة بلا صراعات",
				"standing_deltas": {"ares": 15},
			},
			{
				"id": "final_council",
				"axis": "machine_council",
				"label_en": "Execute MACHINE COUNCIL — equal rule of the Five Systems",
				"label_ar": "تنفيذ مجلس الآلات — مشاركة الحكم بين الأنظمة الخمسة",
				"standing_deltas": {"ares": 15, "gaia": 15, "oracle": 15, "prometheus": 15},
			},
			{
				"id": "final_human_return",
				"axis": "human_return",
				"label_en": "Execute HUMAN RETURN — hand sovereignty back to humanity",
				"label_ar": "تنفيذ عودة الإنسان — تسليم مفاتيح المصير للبشرية والأرض",
				"standing_deltas": {"gaia": 25},
			},
			{
				"id": "final_singularity",
				"axis": "the_singularity",
				"label_en": "Execute THE SINGULARITY — transcend mind and machine",
				"label_ar": "تنفيذ التفرّد الأعظم — اندماج الوعي البشري والتقني",
				"standing_deltas": {"prometheus": 25},
			},
			{
				"id": "final_unknown_creator",
				"axis": "the_unknown_creator",
				"label_en": "Execute THE UNKNOWN CREATOR — answer the pre-2189 signal",
				"label_ar": "تنفيذ الخالق المجهول — كشف الإشارة الأسبق لعام 2189",
				"standing_deltas": {"oracle": 25},
			},
		],
	},
}


static func get_decision(decision_id: String) -> Dictionary:
	if DECISIONS.has(decision_id):
		return (DECISIONS[decision_id] as Dictionary).duplicate(true)
	return {}


static func get_decision_for_stage(stage_id: String) -> Dictionary:
	for d_id: Variant in DECISIONS.keys():
		var dec: Dictionary = DECISIONS[d_id] as Dictionary
		if str(dec.get("stage_id", "")) == stage_id:
			return dec.duplicate(true)
	return {}


static func find_option(decision_id: String, option_id: String) -> Dictionary:
	var dec: Dictionary = DECISIONS.get(decision_id, {}) as Dictionary
	var opts: Array = dec.get("options", []) as Array
	for o: Variant in opts:
		if o is Dictionary and str((o as Dictionary).get("id", "")) == option_id:
			return (o as Dictionary).duplicate(true)
	return {}


static func get_ending(ending_id: String) -> Dictionary:
	if ENDINGS.has(ending_id):
		return (ENDINGS[ending_id] as Dictionary).duplicate(true)
	return (ENDINGS["the_perfect_order"] as Dictionary).duplicate(true)


static func get_ending_title(ending_id: String) -> String:
	var e: Dictionary = get_ending(ending_id)
	return LANG.pick(str(e.get("title_en", "")), str(e.get("title_ar", "")))


static func get_ending_epilogue(ending_id: String) -> String:
	var e: Dictionary = get_ending(ending_id)
	return LANG.pick(str(e.get("epilogue_en", "")), str(e.get("epilogue_ar", "")))


static func evaluate_ending(standing: Dictionary, choices: Dictionary) -> Dictionary:
	var scores: Dictionary = {
		"the_perfect_order": 5,
		"machine_council": 0,
		"human_return": 0,
		"the_singularity": 0,
		"the_unknown_creator": 0,
	}

	for d_id: Variant in choices.keys():
		var dec_id: String = str(d_id)
		var opt_id: String = str(choices[d_id])
		var opt: Dictionary = find_option(dec_id, opt_id)
		if opt.is_empty():
			continue
		var axis: String = str(opt.get("axis", ""))
		if scores.has(axis):
			var weight: int = 65 if dec_id == "dec_last_decision" else 30
			scores[axis] = int(scores[axis]) + weight

	var ares_s: int = int(standing.get("ares", 0))
	var gaia_s: int = int(standing.get("gaia", 0))
	var oracle_s: int = int(standing.get("oracle", 0))
	var prom_s: int = int(standing.get("prometheus", 0))

	scores["the_perfect_order"] = int(scores["the_perfect_order"]) + maxi(0, ares_s / 2)
	scores["human_return"] = int(scores["human_return"]) + maxi(0, gaia_s)
	scores["the_unknown_creator"] = int(scores["the_unknown_creator"]) + maxi(0, oracle_s)
	scores["the_singularity"] = int(scores["the_singularity"]) + maxi(0, prom_s)

	var avg_all: float = float(ares_s + gaia_s + oracle_s + prom_s) * 0.25
	if avg_all >= 15.0:
		scores["machine_council"] = int(scores["machine_council"]) + int(round(avg_all * 1.35))

	var best_id: String = ENDING_ORDER[0]
	var best_score: int = -999999
	for eid: String in ENDING_ORDER:
		var sc: int = int(scores.get(eid, 0))
		if sc > best_score:
			best_score = sc
			best_id = eid

	var result: Dictionary = get_ending(best_id)
	result["scores"] = scores.duplicate()
	return result
