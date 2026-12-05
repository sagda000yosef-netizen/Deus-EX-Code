class_name RTSDifficulty
extends RefCounted

## نظام مستويات الصعوبة الثلاثي لـ DEUS EX CODE (تكتيكي / متوازن / متقدم).
## - يضبط سعة تزامن الخصوم وقوة تعطيلهم والموارد الابتدائية وسرعة بروتوكول الخصم والتراجع التكتيكي.
## - الافتراضي دائماً: المستوى 1 ("متوازن") بمعاملات 1.0 لضمان اتزان الحملة والاختبارات.

const SAVE_MGR := preload("res://core/local_save_manager.gd")
const LANG := preload("res://scripts/core/rts_language.gd")

const SAVE_KEY: String = "difficulty_tier"
const META_KEY: String = "deus_difficulty_tier"

const TIERS: Array[Dictionary] = [
	{
		"id": "tactical",
		"label_en": "Tactical (Easy)",
		"label_ar": "تكتيكي (سهل)",
		"enemy_sync_mult": 0.85,
		"enemy_disruption_mult": 0.78,
		"player_resource_mult": 1.25,
		"ai_protocol_cooldown_mult": 1.45,
		"ai_retreat_enabled": false,
		"star_bonus_points": 0,
	},
	{
		"id": "balanced",
		"label_en": "Balanced",
		"label_ar": "متوازن",
		"enemy_sync_mult": 1.0,
		"enemy_disruption_mult": 1.0,
		"player_resource_mult": 1.0,
		"ai_protocol_cooldown_mult": 1.0,
		"ai_retreat_enabled": true,
		"star_bonus_points": 0,
	},
	{
		"id": "advanced",
		"label_en": "Advanced (Expert)",
		"label_ar": "متقدم (خبير)",
		"enemy_sync_mult": 1.20,
		"enemy_disruption_mult": 1.22,
		"player_resource_mult": 0.90,
		"ai_protocol_cooldown_mult": 0.78,
		"ai_retreat_enabled": true,
		"star_bonus_points": 1,
	},
]


static func get_tier() -> int:
	if Engine.has_meta(META_KEY):
		return clampi(int(Engine.get_meta(META_KEY)), 0, TIERS.size() - 1)
	return 1


static func set_tier(tier: int, persist: bool = true) -> void:
	var clamped: int = clampi(tier, 0, TIERS.size() - 1)
	Engine.set_meta(META_KEY, clamped)
	if persist:
		var data: Dictionary = SAVE_MGR.load_game_data()
		data[SAVE_KEY] = clamped
		SAVE_MGR.save_game_data(data)


static func apply_saved_at_boot() -> void:
	var data: Dictionary = SAVE_MGR.load_game_data()
	var saved_tier: int = 1
	if data.has(SAVE_KEY):
		saved_tier = clampi(int(data.get(SAVE_KEY, 1)), 0, TIERS.size() - 1)
	Engine.set_meta(META_KEY, saved_tier)


static func get_spec(tier: int = -1) -> Dictionary:
	var idx: int = get_tier() if tier < 0 else clampi(tier, 0, TIERS.size() - 1)
	return TIERS[idx]


static func get_label(tier: int = -1) -> String:
	var spec: Dictionary = get_spec(tier)
	return LANG.pick(str(spec.get("label_en", "Balanced")), str(spec.get("label_ar", "متوازن")))


static func get_label_ar(tier: int = -1) -> String:
	return str(get_spec(tier).get("label_ar", "متوازن"))


static func get_enemy_sync_mult() -> float:
	return float(get_spec().get("enemy_sync_mult", 1.0))


static func get_enemy_disruption_mult() -> float:
	return float(get_spec().get("enemy_disruption_mult", 1.0))


static func get_player_resource_mult() -> float:
	return float(get_spec().get("player_resource_mult", 1.0))


static func get_ai_protocol_cooldown_mult() -> float:
	return float(get_spec().get("ai_protocol_cooldown_mult", 1.0))


static func is_ai_retreat_enabled() -> bool:
	return bool(get_spec().get("ai_retreat_enabled", true))


static func get_star_bonus_points() -> int:
	return int(get_spec().get("star_bonus_points", 0))
