class_name RTSCampaignFlow
extends RefCounted

## خريطة التتابع المنطقي لمراحل الحملة في DEUS EX CODE.
## هذا هو **مصدر الحقيقة الوحيد** لبيانات المراحل — أي شاشة أو مرحلة تقرأ منه.

const STAGES: Array[Dictionary] = [
	{
		"index": 1,
		"id": "level_01_calibration",
		"title_en": "CALIBRATION CORRIDOR",
		"title_ar": "المرحلة 1 — ممر المعايرة (2.5D)",
		"chapter_ar": "الفصل الأول — THE AWAKENING",
		"brief_ar": "اخترق ممر المعايرة بالبطل، فعّل الطرفيات واجمع شرائح البيانات وتجاوز حارس الساحة.",
		"faction_ar": "DEUS",
		"accent": "#00D4FF",
		"scene_path": "res://scenes/level_01.tscn",
	},
	{
		"index": 2,
		"id": "level_02_neural_grid",
		"title_en": "NEURAL GRID EXPANSION",
		"title_ar": "المرحلة 2 — شبكة التوسع العصبي (2.5D)",
		"chapter_ar": "الفصل الأول — THE AWAKENING",
		"brief_ar": "تقدّم بالبطل عبر الشبكة العصبية واخترق الدرع الحارس لفتح بوابة التشغيل.",
		"faction_ar": "DEUS",
		"accent": "#38BDF8",
		"scene_path": "res://scenes/level_02.tscn",
	},
	{
		"index": 3,
		"id": "mission_01_system_reboot",
		"title_en": "SYSTEM REBOOT",
		"title_ar": "المرحلة 3 — SYSTEM REBOOT",
		"chapter_ar": "الفصل الثاني — THE REBOOT",
		"brief_ar": "استيقظ DEUS من انقطاع الشبكة، وأعد تشغيل قطاعه وأسس محطة الطاقة ومصنع الوحدات.",
		"faction_ar": "DEUS",
		"accent": "#00FFA3",
		"scene_path": "res://scenes/battlefield/mission_01_system_reboot.tscn",
	},
	{
		"index": 4,
		"id": "mission_02_lost_signal",
		"title_en": "LOST SIGNAL",
		"title_ar": "المرحلة 4 — LOST SIGNAL",
		"chapter_ar": "الفصل الثاني — THE REBOOT",
		"brief_ar": "تابع الإشارة المفقودة عبر الرادار ومحطات الاتصال، واخترق التشويش الإلكتروني.",
		"faction_ar": "ORACLE",
		"accent": "#B388FF",
		"scene_path": "res://scenes/battlefield/mission_02_lost_signal.tscn",
	},
	{
		"index": 5,
		"id": "stage_03_economy_diplomacy",
		"title_en": "ECONOMY & DIPLOMACY",
		"title_ar": "المرحلة 5 — الاقتصاد والعلاقات الخارجية",
		"chapter_ar": "الفصل الثالث — THE FIVE THRONES",
		"brief_ar": "أنشئ كهف التعدين وبرج العلاقات، وافتح قنوات دبلوماسية مع أراضي ARES.",
		"faction_ar": "ARES",
		"accent": "#EF4444",
		"scene_path": "res://scenes/battlefield/deus_mining_diplomacy_hub.tscn",
	},
	{
		"index": 6,
		"id": "stage_04_deus_ex_arena",
		"title_en": "DEUS EX ARENA",
		"title_ar": "المرحلة 6 — ساحة الفصائل الخمسة",
		"chapter_ar": "الفصل الثالث — THE FIVE THRONES",
		"brief_ar": "ادخل ساحة Olympiad السلمية لمواجهة الفصائل وتحقيق السيطرة على العقد.",
		"faction_ar": "GAIA / PROMETHEUS",
		"accent": "#FFD740",
		"scene_path": "res://arenas/stage3_deus_ex/stage3_deus_ex.tscn",
	},
]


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


## مسار شاشة خريطة القطاعات (بوابة الحملة).
const SECTOR_MAP_SCENE: String = "res://scenes/campaign/sector_map_screen.tscn"

## مسار مركز سيناريوهات الصراع الحر بين الفصائل الخمسة (3 سيناريوهات × 2 ساحة).
const CONFLICT_HUB_SCENE: String = "res://scenes/battlefield/conflict_scenarios_hub.tscn"

## مسار مهمة فصيل GAIA المتكاملة (8 مبانٍ + 6 وحدات).
const GAIA_MISSION_SCENE: String = "res://scenes/battlefield/mission_gaia_equilibrium.tscn"

## مسار المقدمة السينمائية (شاشة مستقلة بكاميرا/CanvasLayer خاصة بها).
const INTRO_SCENE: String = "res://scenes/intro/deus_intro_screen.tscn"

## مفتاح ProjectSettings (Legacy) — التخزين الفعلي أصبح في ملف الحفظ المحلي.
const INTRO_SEEN_META_KEY: String = "deus/intro/seen"

## مصدر الحقيقة لحالة المقدمة (يُشارك ملف `user://deus_ex_code_save.json`).
const SAVE_MGR := preload("res://core/local_save_manager.gd")

## تتبّع عرض المقدمة في جلسة التشغيل الحالية (تظهر دائمًا مع كل فتح جديد للعبة).
static var _intro_shown_this_session: bool = false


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


## يبني زر "خريطة القطاعات" موحد الشكل لأي شريط HBox.
static func make_map_button(parent: HBoxContainer) -> Button:
	if parent == null:
		return null
	var btn := Button.new()
	btn.name = "SectorMapButton"
	btn.text = "🗺️ الخريطة"
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	btn.pressed.connect(func() -> void:
		return_to_sector_map(Engine.get_main_loop() as SceneTree)
	)
	parent.add_child(btn)
	return btn
