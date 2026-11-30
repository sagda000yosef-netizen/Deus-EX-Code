class_name RTSBuildingData
extends Resource

## مورد بيانات منشأة استراتيجية لنظام DEUS EX CODE (GDD v1.0 | Phase 3).

@export var building_id: String = "deus_command_center"
@export var display_name: String = "DEUS Command Center"
@export var display_name_ar: String = "مركز قيادة DEUS"
@export var faction_id: String = "deus"
@export var sprite_path: String = "res://assets/processed/deus/buildings/deus_command_center.png"
@export var sprite_scale: float = 0.22
@export var footprint_cells: Vector2i = Vector2i(3, 3)
@export var alloy_cost: int = 0
@export var energy_output: int = 40
@export var energy_consume: int = 0
@export var alloy_income_per_sec: float = 0.0
@export var can_produce_units: bool = false
@export var max_sync: float = 100.0
