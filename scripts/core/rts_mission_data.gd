class_name RTSMissionData
extends Resource

## مورد بيانات عام قابل لإعادة الاستخدام لجميع مهام الحملة (Data-Driven Campaign Missions).

@export var mission_id: String = "mission_02_lost_signal"
@export var chapter_title_ar: String = "الفصل الأول: THE AWAKENING"
@export var mission_title_ar: String = "المهمة 2: LOST SIGNAL"
@export_multiline var briefing_ar: String = ""
@export var deus_hq_cell: Vector2i = Vector2i(3, 3)
@export var relay_alpha_cell: Vector2i = Vector2i(10, 7)
@export var relay_beta_cell: Vector2i = Vector2i(16, 14)
@export var jammer_cell: Vector2i = Vector2i(17, 11)
@export var stranded_squad_cell: Vector2i = Vector2i(18, 17)
@export var starting_energy: int = 80
@export var starting_alloys: int = 380
