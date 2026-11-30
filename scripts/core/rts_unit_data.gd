class_name RTSUnitData
extends Resource

## مورد بيانات وحدة عسكرية استراتيجية لنظام DEUS EX CODE (GDD v1.0).
## متوافق مع قواعد AGENTS.md: يستخدم sync_level (0..100) ومدة STANDBY = 5.0 ثوانٍ.

@export var unit_id: String = "deus_combat_bot"
@export var display_name: String = "Combat Bot"
@export var display_name_ar: String = "روبوت قتالي"
@export var faction_id: String = "deus"
@export_enum("recon", "infantry_robot", "medium_tank", "heavy", "support") var unit_class: String = "infantry_robot"
@export var move_speed: float = 170.0
@export var acceleration: float = 950.0
@export var collision_radius: float = 16.0
@export var selection_radius: float = 24.0
@export var max_sync: float = 100.0
@export var standby_duration: float = 5.0
@export var alloy_cost: int = 75
@export var energy_upkeep: int = 5
@export var primary_color: Color = Color("#00D4FF")
@export var trim_color: Color = Color("#F8FAFC")
