class_name WeaponData
extends Resource

## تعريف سلاح غير مميت بنظام البيانات (Data-Driven Weapon Resource).
## يدعم أوضاع الضرب القريب (melee) والطلقات السريعة (rapid_projectile) وشعاع الليزر (laser_beam).

@export var weapon_id: String = "kinetic_baton"
@export var display_name_ar: String = "عصا النبضة الحركية"
@export_enum("melee", "rapid_projectile", "laser_beam") var fire_mode: String = "melee"
@export var sync_drain: float = 35.0
@export var cooldown: float = 0.35
@export var range_px: float = 100.0
@export var projectile_speed: float = 860.0
@export var knockback: float = 220.0
@export var auto_fire: bool = false
@export var accent_color: Color = Color("#00F0FF")
@export var weapon_texture_path: String = ""
@export var fire_sfx_id: String = "kinetic_strike"
@export var impact_sfx_id: String = "sync_hit"
@export var equip_sfx_id: String = "weapon_switch"
@export var pitch_min: float = 0.94
@export var pitch_max: float = 1.06
@export var volume_offset_db: float = 0.0
