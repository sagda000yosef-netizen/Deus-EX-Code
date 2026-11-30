class_name DummyArchetypeData
extends Resource

## ملف تعريف نموذج دمية التدريب السلمية (Kinetic/Brain Data-Driven Archetype).
## يعتمد نظام التزامن (sync_level) وفترة إعادة المعايرة (STANDBY) لمدة 5 ثوانٍ دون عنف.

@export var archetype_id: String = "hvy01_sentinel"
@export var display_name: String = "HVY-01 Training Sentinel"
@export var max_sync: float = 100.0
@export var move_speed: float = 115.0
@export var patrol_radius: float = 135.0
@export var standby_duration: float = 5.0
@export var sprite_path: String = "res://assets/cyberforge/characters/HVY-01_crimson_character.png"
@export var pulse_resistance: float = 1.0
