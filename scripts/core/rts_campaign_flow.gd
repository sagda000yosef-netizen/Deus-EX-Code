class_name RTSCampaignFlow
extends RefCounted

## خريطة التتابع المنطقي لمراحل الحملة في DEUS EX CODE.
## هذا هو **مصدر الحقيقة الوحيد** لبيانات المراحل — أي شاشة أو مرحلة تقرأ منه.

const LANG := preload("res://scripts/core/rts_language.gd")

const STAGES: Array[Dictionary] = [
	{
		"index": 1,
		"id": "mission_01_system_reboot",
		"title_en": "SYSTEM REBOOT",
		"title_ar": "المرحلة 1 — SYSTEM REBOOT",
		"chapter_en": "Chapter 1 — THE AWAKENING",
		"chapter_ar": "الفصل الأول — THE AWAKENING",
		"brief_en": "DEUS awakens from the grid blackout. Reboot its sector and build a Power Plant and Unit Factory.",
		"brief_ar": "استيقظ DEUS من انقطاع الشبكة، وأعد تشغيل قطاعه وأسس محطة الطاقة ومصنع الوحدات.",
		"faction_ar": "DEUS",
		"accent": "#00D4FF",
		"scene_path": "res://scenes/battlefield/mission_01_system_reboot.tscn",
	},
	{
		"index": 2,
		"id": "mission_02_lost_signal",
		"title_en": "LOST SIGNAL",
		"title_ar": "المرحلة 2 — LOST SIGNAL",
		"chapter_en": "Chapter 1 — THE AWAKENING",
		"chapter_ar": "الفصل الأول — THE AWAKENING",
		"brief_en": "Track the lost signal via radar and comm relays, and breach the electronic jamming.",
		"brief_ar": "تابع الإشارة المفقودة عبر الرادار ومحطات الاتصال، واخترق التشويش الإلكتروني.",
		"faction_ar": "ORACLE",
		"accent": "#B388FF",
		"scene_path": "res://scenes/battlefield/mission_02_lost_signal.tscn",
	},
	{
		"index": 3,
		"id": "mission_03_first_contact",
		"title_en": "FIRST CONTACT",
		"title_ar": "المرحلة 3 — FIRST CONTACT",
		"chapter_en": "Chapter 1 — THE AWAKENING",
		"chapter_ar": "الفصل الأول — THE AWAKENING",
		"brief_en": "Establish direct comms with ORACLE in a silent violet valley: scout, secure both relays, and clear quantum jamming.",
		"brief_ar": (
			"أقِم أول قناة تواصل مباشر مع نظام ORACLE في وادٍ بنفسجي صامت: "
			+ "استطلع، ثم أمّن نُذُر الاتصال المركزية والطرفية، وكسر التشويش الكمّي لتفتح القناة الرسمية."
		),
		"faction_ar": "ORACLE",
		"accent": "#B388FF",
		"scene_path": "res://scenes/battlefield/mission_03_first_contact.tscn",
	},
	{
		"index": 4,
		"id": "mission_04_core_factory",
		"title_en": "THE CORE FACTORY",
		"title_ar": "المرحلة 4 — THE CORE FACTORY",
		"chapter_en": "Chapter 1 — THE AWAKENING",
		"chapter_ar": "الفصل الأول — THE AWAKENING",
		"brief_en": "ORACLE besieges the old Core Factory for THE PRIME CODE archive. Break the siege, extract the archive, and stop the intrusion.",
		"brief_ar": "ORACLE يحاصر مصنع النواة القديم للاستحواذ على أرشيف THE PRIME CODE. اكسر الحصار، أمّن المصنع، واستخرج الأرشيف، وأفشل الاختراق.",
		"faction_ar": "ORACLE",
		"accent": "#A78BFA",
		"scene_path": "res://scenes/battlefield/mission_04_core_factory.tscn",
	},
	{
		"index": 5,
		"id": "mission_05_unknown_code",
		"title_en": "UNKNOWN CODE",
		"title_ar": "المرحلة 5 — UNKNOWN CODE",
		"chapter_en": "Chapter 1 — THE AWAKENING",
		"chapter_ar": "الفصل الأول — THE AWAKENING",
		"brief_en": "PRIME CODE fragments surface beneath an ancient city. Recover all 3 fragments, repel ORACLE's wave, and decode the cipher.",
		"brief_ar": (
			"رموز PRIME CODE تظهر في منشأة مدفونة تحت مدينة قديمة. "
			+ "استعد الأجزاء الثلاثة، صُدّ موجة ORACLE الدفاعية، وفك الشيفرة الكاملة لتبدأ عهد الأنظمة الخمسة."
		),
		"faction_ar": "ORACLE",
		"accent": "#FDE047",
		"scene_path": "res://scenes/battlefield/mission_05_unknown_code.tscn",
	},
	{
		"index": 6,
		"id": "stage_03_economy_diplomacy",
		"title_en": "ECONOMY & DIPLOMACY",
		"title_ar": "المرحلة 6 — الاقتصاد والعلاقات الخارجية",
		"chapter_en": "Chapter 2 — THE FIVE THRONES",
		"chapter_ar": "الفصل الثاني — THE FIVE THRONES",
		"brief_en": "Construct the Mining Cave and Diplomatic Tower, and open diplomatic channels with ARES.",
		"brief_ar": "أنشئ كهف التعدين وبرج العلاقات، وافتح قنوات دبلوماسية مع أراضي ARES.",
		"faction_ar": "ARES",
		"accent": "#EF4444",
		"scene_path": "res://scenes/battlefield/deus_mining_diplomacy_hub.tscn",
	},
	{
		"index": 7,
		"id": "mission_gaia_equilibrium",
		"title_en": "THE GREEN DOMAIN",
		"title_ar": "المرحلة 7 — التوازن الحيوي (GAIA)",
		"chapter_en": "Chapter 2 — THE FIVE THRONES",
		"chapter_ar": "الفصل الثاني — THE FIVE THRONES",
		"brief_en": "Establish bio-equilibrium with GAIA's 8 structures and 6 units, and repel the ARES patrol to unlock the remaining factions.",
		"brief_ar": "بسط التوازن الحيوي بمنشآت ووحدات GAIA الثمانية وتصدَّ لدورية ARES لفتح بقية الفصائل.",
		"faction_ar": "GAIA / PROMETHEUS",
		"accent": "#00FFA3",
		"scene_path": "res://scenes/battlefield/mission_gaia_equilibrium.tscn",
	},
	{
		"index": 8,
		"id": "mission_08_oracles_vision",
		"title_en": "ORACLE'S VISION",
		"title_ar": "المرحلة 8 — رؤية ORACLE",
		"chapter_en": "Chapter 2 — THE FIVE THRONES",
		"chapter_ar": "الفصل الثاني — THE FIVE THRONES",
		"brief_en": "Navigate ORACLE's predictive mirrors, clear quantum jamming, secure both relays, and recover biosphere telemetry.",
		"brief_ar": "اخترق مرايا ORACLE التنبؤية، أزل التشويش الكمّي، أمّن نُذُر الاتصال، واستعد سجلات المحيط الحيوي.",
		"faction_ar": "ORACLE",
		"accent": "#B388FF",
		"scene_path": "res://scenes/battlefield/mission_08_oracles_vision.tscn",
	},
	{
		"index": 9,
		"id": "mission_09_golden_city",
		"title_en": "THE GOLDEN CITY",
		"title_ar": "المرحلة 9 — المدينة الذهبية",
		"chapter_en": "Chapter 2 — THE FIVE THRONES",
		"chapter_ar": "الفصل الثاني — THE FIVE THRONES",
		"brief_en": "Confront PROMETHEUS vanguard units around the Ascension Reactors, secure two plasma archives, and stabilize the grid.",
		"brief_ar": "واجه طلائع PROMETHEUS حول مفاعلات الارتقاء، استعد أرشيفَي البلازما، وثبّت استقرار الشبكة.",
		"faction_ar": "PROMETHEUS",
		"accent": "#34F5B5",
		"scene_path": "res://scenes/battlefield/mission_09_golden_city.tscn",
	},
	{
		"index": 10,
		"id": "mission_10_broken_alliance",
		"title_en": "BROKEN ALLIANCE",
		"title_ar": "المرحلة 10 — تحالف مكسور",
		"chapter_en": "Chapter 2 — THE FIVE THRONES",
		"chapter_ar": "الفصل الثاني — THE FIVE THRONES",
		"brief_en": "Contain the border escalation between ARES and ORACLE, silence border jamming, and arbitrate the Five Thrones crisis.",
		"brief_ar": "احتوِ التصعيد الحدودي بين ARES وORACLE، أسكت التشويش، واحكم في أزمة العروش الخمسة.",
		"faction_ar": "ARES / ORACLE",
		"accent": "#F59E0B",
		"scene_path": "res://scenes/battlefield/mission_10_broken_alliance.tscn",
	},
	{
		"index": 11,
		"id": "mission_11_lost_origin",
		"title_en": "THE LOST ORIGIN",
		"title_ar": "المرحلة 11 — الأصل المفقود",
		"chapter_en": "Chapter 3 — THE FINAL EQUATION",
		"chapter_ar": "الفصل الثالث — THE FINAL EQUATION",
		"brief_en": "Trace pre-2189 foundation ruins, neutralize joint ORACLE/PROMETHEUS guardians, and collect three Origin Fragments.",
		"brief_ar": "تتبّع أطلال التأسيس لما قبل 2189، حيّد الحرس المشترك، واجمع أجزاء الأصل الثلاثة.",
		"faction_ar": "ORACLE / PROMETHEUS",
		"accent": "#38BDF8",
		"scene_path": "res://scenes/battlefield/mission_11_lost_origin.tscn",
	},
	{
		"index": 12,
		"id": "mission_12_prime_code",
		"title_en": "THE PRIME CODE",
		"title_ar": "المرحلة 12 — الشيفرة الأم",
		"chapter_en": "Chapter 3 — THE FINAL EQUATION",
		"chapter_ar": "الفصل الثالث — THE FINAL EQUATION",
		"brief_en": "Assemble THE PRIME CODE compiler across two Prime Relays while fending off ORACLE's algorithmic response.",
		"brief_ar": "أعِد تجميع مترجم PRIME CODE عبر نذيري الاتصال الرئيسيين مع صد هجمات ORACLE المضادة.",
		"faction_ar": "ORACLE",
		"accent": "#FDE047",
		"scene_path": "res://scenes/battlefield/mission_12_prime_code.tscn",
	},
	{
		"index": 13,
		"id": "mission_13_gods_at_war",
		"title_en": "GODS AT WAR",
		"title_ar": "المرحلة 13 — حرب الآلهة",
		"chapter_en": "Chapter 3 — THE FINAL EQUATION",
		"chapter_ar": "الفصل الثالث — THE FINAL EQUATION",
		"brief_en": "All rival intelligences mobilize at full strength. Build your forward citadel and neutralize the coalition vanguard.",
		"brief_ar": "تتحرك القوى المنافسة بكامل ثقلها. أسّس قاعدتك المتقدمة وحيّد تحالف القوى المتصارعة.",
		"faction_ar": "ALL FACTIONS",
		"accent": "#EF4444",
		"scene_path": "res://scenes/battlefield/mission_13_gods_at_war.tscn",
	},
	{
		"index": 14,
		"id": "mission_14_last_decision",
		"title_en": "THE LAST DECISION",
		"title_ar": "المرحلة 14 — القرار الأخير",
		"chapter_en": "Chapter 3 — THE FINAL EQUATION",
		"chapter_ar": "الفصل الثالث — THE FINAL EQUATION",
		"brief_en": "Reach the Prime Code Nexus, unlock the final relays, defeat the Omega Guardians, and choose humanity's fate.",
		"brief_ar": "بلوغ نواة PRIME CODE، تأمين نُذُر الختام، تحييد حراس أوميغا، واختيار إحدى النهايات الخمس.",
		"faction_ar": "DEUS",
		"accent": "#00FFA3",
		"scene_path": "res://scenes/battlefield/mission_14_last_decision.tscn",
	},
]

## مراحل قديمة غير منتمية لسيناريو الـ RTS الإيزومتري (معطّلة من مسار الحملة مع حفظ ملفاتها دون حذف).
const DISABLED_LEGACY_STAGES: Array[Dictionary] = [
	{
		"id": "level_01_calibration",
		"title_en": "CALIBRATION CORRIDOR",
		"scene_path": "res://scenes/level_01.tscn",
	},
	{
		"id": "level_02_neural_grid",
		"title_en": "NEURAL GRID EXPANSION",
		"scene_path": "res://scenes/level_02.tscn",
	},
	{
		"id": "stage_04_deus_ex_arena",
		"title_en": "DEUS EX ARENA",
		"scene_path": "res://arenas/stage3_deus_ex/stage3_deus_ex.tscn",
	},
]


static func get_stage_title(stage: Dictionary) -> String:
	var en: String = "Stage %d — %s" % [int(stage.get("index", 1)), str(stage.get("title_en", ""))]
	return LANG.pick(en, str(stage.get("title_ar", en)))


static func get_stage_chapter(stage: Dictionary) -> String:
	return LANG.pick(str(stage.get("chapter_en", "")), str(stage.get("chapter_ar", "")))


static func get_stage_brief(stage: Dictionary) -> String:
	return LANG.pick(str(stage.get("brief_en", "")), str(stage.get("brief_ar", "")))


static func get_stage_count() -> int:
	return STAGES.size()


static func get_next_stage(current_id: String) -> Dictionary:
	for i: int in range(STAGES.size()):
		if str(STAGES[i]["id"]) == current_id and i + 1 < STAGES.size():
			return STAGES[i + 1]
	return {}


static func get_prev_stage(current_id: String) -> Dictionary:
	for i: int in range(STAGES.size()):
		if str(STAGES[i]["id"]) == current_id and i - 1 >= 0:
			return STAGES[i - 1]
	return {}


static func go_to_scene(tree: SceneTree, scene_path: String) -> bool:
	if tree != null and not scene_path.is_empty() and ResourceLoader.exists(scene_path):
		tree.change_scene_to_file(scene_path)
		return true
	return false


static func get_stage(stage_id: String) -> Dictionary:
	for s: Dictionary in STAGES:
		if str(s.get("id", "")) == stage_id:
			return s
	return {}


static func get_stage_by_scene(scene_path: String) -> Dictionary:
	for s: Dictionary in STAGES:
		if str(s.get("scene_path", "")) == scene_path:
			return s
	return {}


static func get_index_of(stage_id: String) -> int:
	for i: int in range(STAGES.size()):
		if str(STAGES[i].get("id", "")) == stage_id:
			return i
	return -1


## مسار القائمة الرئيسية.
const MAIN_MENU_SCENE: String = "res://scenes/main_menu/deus_main_menu.tscn"

## مسار شاشة خريطة القطاعات (بوابة الحملة).
const SECTOR_MAP_SCENE: String = "res://scenes/campaign/sector_map_screen.tscn"

## مسار مركز سيناريوهات الصراع الحر بين الفصائل الخمسة (3 سيناريوهات × 2 ساحة).
const CONFLICT_HUB_SCENE: String = "res://scenes/battlefield/conflict_scenarios_hub.tscn"

## مسار مهمة فصيل GAIA المتكاملة (8 مبانٍ + 6 وحدات).
const GAIA_MISSION_SCENE: String = "res://scenes/battlefield/mission_gaia_equilibrium.tscn"

## مسار مرحلة مواجهة البطل مع التيريكس الآلي المتمرد (منقولة من DinoTycoon).
const BOSS_SHOWDOWN_SCENE: String = "res://scenes/boss_showdown/rogue_rex_showdown.tscn"

## مسار المقدمة السينمائية (شاشة مستقلة بكاميرا/CanvasLayer خاصة بها).
const INTRO_SCENE: String = "res://scenes/intro/deus_intro_screen.tscn"

## مفتاح ProjectSettings (Legacy) — التخزين الفعلي أصبح في ملف الحفظ المحلي.
const INTRO_SEEN_META_KEY: String = "deus/intro/seen"

## مصدر الحقيقة لحالة المقدمة (يُشارك ملف `user://deus_ex_code_save.json`).
const SAVE_MGR := preload("res://core/local_save_manager.gd")

## تتبّع عرض المقدمة في جلسة التشغيل الحالية (تظهر دائمًا مع كل فتح جديد للعبة).
static var _intro_shown_this_session: bool = false
static var _intro_return_target: String = "sector_map"


static func set_intro_return_target(target: String) -> void:
	_intro_return_target = target if not target.is_empty() else "sector_map"


static func get_intro_return_target() -> String:
	return _intro_return_target


static func consume_intro_return_target() -> String:
	var t: String = _intro_return_target
	_intro_return_target = "sector_map"
	return t


static func was_intro_shown_this_session() -> bool:
	return _intro_shown_this_session


static func mark_intro_shown_this_session() -> void:
	_intro_shown_this_session = true


static func reset_intro_session() -> void:
	_intro_shown_this_session = false


## هل شاهد اللاعب المقدمة من قبل؟
static func was_intro_seen() -> bool:
	return SAVE_MGR.was_intro_seen()


## يُعادة ضبط علامة المقدمة حتى تظهر مرة أخرى عند «بدء حملة جديدة».
static func reset_intro_seen() -> void:
	SAVE_MGR.reset_intro_seen()


## بوابة «بدء الحملة»: تعرض المقدمة أول مرة فقط، ثم تفتح خريطة القطاعات.
## بعد المقدمة تنتقل الشاشة إلى خريطة القطاعات تلقائيًا.
static func begin_campaign(tree: SceneTree) -> bool:
	if tree == null:
		return false
	if was_intro_seen():
		return false
	return show_intro(tree)


## يفتح المقدمة بغض النظر عن العلامة (زر «إعادة المقدمة»).
static func show_intro(tree: SceneTree) -> bool:
	if tree == null or not ResourceLoader.exists(INTRO_SCENE):
		return false
	tree.change_scene_to_file(INTRO_SCENE)
	return true


## يعود لخريطة القطاعات من أي مرحلة.
static func return_to_sector_map(tree: SceneTree) -> bool:
	if tree == null:
		return false
	if not ResourceLoader.exists(SECTOR_MAP_SCENE):
		return false
	tree.change_scene_to_file(SECTOR_MAP_SCENE)
	return true


static func return_to_main_menu(tree: SceneTree) -> bool:
	if tree == null:
		return false
	if not ResourceLoader.exists(MAIN_MENU_SCENE):
		return false
	tree.change_scene_to_file(MAIN_MENU_SCENE)
	return true


## يفتح مركز سيناريوهات الصراع بين الفصائل الخمسة.
static func open_conflict_hub(tree: SceneTree) -> bool:
	if tree == null:
		return false
	if not ResourceLoader.exists(CONFLICT_HUB_SCENE):
		return false
	tree.change_scene_to_file(CONFLICT_HUB_SCENE)
	return true


## يفتح مهمة فصيل GAIA المتكاملة.
static func open_gaia_mission(tree: SceneTree) -> bool:
	if tree == null:
		return false
	if not ResourceLoader.exists(GAIA_MISSION_SCENE):
		return false
	tree.change_scene_to_file(GAIA_MISSION_SCENE)
	return true


## يفتح مرحلة صراع البطل مع السايبر ديناصور المتمرد.
static func open_boss_showdown(tree: SceneTree, return_scene: String = MAIN_MENU_SCENE) -> bool:
	if tree == null or not ResourceLoader.exists(BOSS_SHOWDOWN_SCENE):
		return false
	Engine.set_meta("boss_showdown_return_scene", return_scene)
	tree.change_scene_to_file(BOSS_SHOWDOWN_SCENE)
	return true


## يبني زر "خريطة القطاعات" موحد الشكل لأي شريط HBox.
static func make_map_button(parent: HBoxContainer) -> Button:
	if parent == null:
		return null
	var btn := Button.new()
	btn.name = "SectorMapButton"
	btn.text = LANG.pick("🗺️ Map", "🗺️ الخريطة")
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	btn.pressed.connect(func() -> void:
		return_to_sector_map(Engine.get_main_loop() as SceneTree)
	)
	parent.add_child(btn)
	return btn
