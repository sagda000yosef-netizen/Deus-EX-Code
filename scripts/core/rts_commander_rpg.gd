class_name RTSCommanderRPG
extends RefCounted

# cspell:disable
## نظام تطوير القائد (Commander RPG — Phase 4 | GDD v1.0).
## 4 مسارات دائمة عبر الحملة بحد أقصى 3 مستويات لكل مسار:
## 1) military_command — القيادة العسكرية
## 2) infrastructure — البنية التحتية
## 3) cyber_intelligence — الاستخبارات السيبرانية
## 4) adaptive_intelligence — الذكاء التكيفي

const LANG := preload("res://scripts/core/rts_language.gd")

const MAX_LEVEL: int = 3
const XP_PER_LEVEL: int = 200

const TRACK_ORDER: Array[String] = [
	"military_command",
	"infrastructure",
	"cyber_intelligence",
	"adaptive_intelligence",
]

const TRACKS: Dictionary = {
	"military_command": {
		"id": "military_command",
		"icon": "⚔️",
		"accent": "#38BDF8",
		"title_en": "Military Command",
		"title_ar": "القيادة العسكرية",
		"desc_en": "+10% DEUS unit Sync capacity & +10% Sync disruption per level.",
		"desc_ar": "+10% لسعة تزامن وحدات DEUS وقوة تعطيلها لكل مستوى.",
	},
	"infrastructure": {
		"id": "infrastructure",
		"icon": "🏗️",
		"accent": "#F59E0B",
		"title_en": "Infrastructure",
		"title_ar": "البنية التحتية",
		"desc_en": "+10% starting Alloys/Energy & +8% repair efficiency per level.",
		"desc_ar": "+10% للموارد الافتتاحية وكفاءة صيانة/معايرة +8% لكل مستوى.",
	},
	"cyber_intelligence": {
		"id": "cyber_intelligence",
		"icon": "📡",
		"accent": "#A78BFA",
		"title_en": "Cyber Intelligence",
		"title_ar": "الاستخبارات السيبرانية",
		"desc_en": "+20% DATA income & -10% Cyber Warfare cost/cooldown per level.",
		"desc_ar": "+20% لتوليد DATA وخفض 10% لتكلفة وتهدئة الحرب الإلكترونية لكل مستوى.",
	},
	"adaptive_intelligence": {
		"id": "adaptive_intelligence",
		"icon": "🧬",
		"accent": "#00FFA3",
		"title_en": "Adaptive Intelligence",
		"title_ar": "الذكاء التكيفي",
		"desc_en": "+10% Hero speed/sync, +15% Commander XP & +5 Diplomacy standing per level.",
		"desc_ar": "+10% لسرعة وتزامن البطل، +15% خبرة القائد، و+5 علاقات دبلوماسية لكل مستوى.",
	},
}


static func default_tracks() -> Dictionary:
	return {
		"military_command": 0,
		"infrastructure": 0,
		"cyber_intelligence": 0,
		"adaptive_intelligence": 0,
	}


static func get_all_tracks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tid: String in TRACK_ORDER:
		out.append((TRACKS[tid] as Dictionary).duplicate(true))
	return out


static func get_track(track_id: String) -> Dictionary:
	if TRACKS.has(track_id):
		return (TRACKS[track_id] as Dictionary).duplicate(true)
	return {}


static func get_track_title(track_id: String) -> String:
	var t: Dictionary = TRACKS.get(track_id, {}) as Dictionary
	return LANG.pick(str(t.get("title_en", track_id)), str(t.get("title_ar", track_id)))


static func get_track_desc(track_id: String) -> String:
	var t: Dictionary = TRACKS.get(track_id, {}) as Dictionary
	return LANG.pick(str(t.get("desc_en", "")), str(t.get("desc_ar", "")))


static func sanitize_tracks(raw: Variant) -> Dictionary:
	var clean: Dictionary = default_tracks()
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		for tid: String in TRACK_ORDER:
			clean[tid] = clampi(int(d.get(tid, 0)), 0, MAX_LEVEL)
	return clean


static func compute_modifiers(tracks: Dictionary) -> Dictionary:
	var t: Dictionary = sanitize_tracks(tracks)
	var mil: int = int(t["military_command"])
	var inf: int = int(t["infrastructure"])
	var cyb: int = int(t["cyber_intelligence"])
	var adp: int = int(t["adaptive_intelligence"])
	return {
		"unit_sync_mult": 1.0 + 0.10 * float(mil),
		"unit_disruption_mult": 1.0 + 0.10 * float(mil),
		"start_resource_mult": 1.0 + 0.10 * float(inf),
		"repair_efficiency_mult": 1.0 + 0.08 * float(inf),
		"data_income_mult": 1.0 + 0.20 * float(cyb),
		"cyber_cooldown_mult": maxf(0.65, 1.0 - 0.10 * float(cyb)),
		"cyber_cost_mult": maxf(0.65, 1.0 - 0.10 * float(cyb)),
		"hero_sync_mult": 1.0 + 0.10 * float(adp),
		"hero_speed_mult": 1.0 + 0.10 * float(adp),
		"xp_mult": 1.0 + 0.15 * float(adp),
		"diplomacy_bonus": 5 * adp,
	}
