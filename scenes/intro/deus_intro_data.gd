class_name DeusIntroData
extends RefCounted

# cspell:disable
## بيانات لوحات المقدمة السينمائية السبعة ومسارات الأصول المستخدمة في استعراضها.

const ASSET_DEUS_EMBLEM: String = "res://assets/processed/deus/icons/deus_emblem.svg"
const ASSET_ARES_EMBLEM: String = "res://assets/processed/ares/icons/ares_emblem.svg"
const ASSET_GAIA_EMBLEM: String = "res://assets/processed/gaia/icons/gaia_emblem.svg"
const ASSET_DEUS_CC: String = "res://assets/processed/deus/buildings/deus_command_center.png"
const ASSET_DEUS_BOT: String = "res://assets/processed/deus/units/deus_combat_bot.png"
const ASSET_DEUS_RECON: String = "res://assets/processed/deus/units/deus_recon_drone.png"
const ASSET_DEUS_TANK: String = "res://assets/processed/deus/vehicles/deus_medium_tank.png"
const ASSET_DEUS_HERO_ART: String = "res://assets/pixel_olympics/characters/char_cyber_athlete_cyan.png"
const ASSET_DEUS_OPERATOR: String = "res://assets/cyberforge/characters/active_NR-07_character.png"
const ASSET_DEUS_HERO_FRAMES: String = "res://data/animations/hero_sprite_frames.tres"

const ASSET_ARES_HQ: String = "res://assets/processed/ares/buildings/ares_hq.png"
const ASSET_ARES_MECH: String = "res://assets/processed/ares/units/ares_heavy_mech.png"
const ASSET_ARES_BOT: String = "res://assets/processed/ares/units/ares_assault_bot.png"
const ASSET_ARES_OPERATOR: String = "res://assets/cyberforge/characters/HVY-01_crimson_character.png"
const ASSET_ARES_SENTINEL: String = "res://assets/pixel_olympics/characters/char_sentinel_bot_amber.png"

const ASSET_GAIA_HQ: String = "res://assets/processed/gaia/buildings/gaia_hq.png"
const ASSET_GAIA_CHAMP: String = "res://assets/processed/gaia/units/gaia_champion.png"
const ASSET_GAIA_TROOPER: String = "res://assets/processed/gaia/units/gaia_trooper.png"
const ASSET_GAIA_OPERATOR: String = "res://assets/cyberforge/characters/KAI-22_character.png"

const ASSET_ORACLE_HQ: String = "res://assets/processed/oracle/buildings/oracle_hq.png"
const ASSET_ORACLE_CHAMP: String = "res://assets/processed/oracle/units/oracle_champion.png"
const ASSET_ORACLE_TROOPER: String = "res://assets/processed/oracle/units/oracle_trooper.png"
const ASSET_ORACLE_OPERATOR: String = "res://assets/cyberforge/characters/ARC-9_character.png"

const ASSET_PROM_HQ: String = "res://assets/processed/prometheus/buildings/prometheus_hq.png"
const ASSET_PROM_CHAMP: String = "res://assets/processed/prometheus/units/prometheus_champion.png"
const ASSET_PROM_TROOPER: String = "res://assets/processed/prometheus/units/prometheus_trooper.png"
const ASSET_PROM_OPERATOR: String = "res://assets/cyberforge/characters/ENG-12_character.png"

const FACTION_PROFILES: Dictionary = {
	"deus": {
		"code": "DEUS",
		"name_ar": "DEUS — هندسة الوجود",
		"name_en": "DEUS — Architecture of Order",
		"doctrine_ar": "تزامن تكتيكي وبناء منضبط — البطل القائد يقود الجبهة.",
		"doctrine_en": "Tactical Sync & Precision Command — Hero Commander leads the front.",
		"accent": "#00D4FF",
		"champion_sprite": ASSET_DEUS_HERO_ART,
		"trooper_sprite": ASSET_DEUS_BOT,
		"operator_sprite": ASSET_DEUS_OPERATOR,
		"emblem_or_hq": ASSET_DEUS_EMBLEM,
	},
	"ares": {
		"code": "ARES",
		"name_ar": "ARES — قوة الحركة",
		"name_en": "ARES — Kinetic Force",
		"doctrine_ar": "هجوم كاسح وآليات ثقيلة تختبر صلابة التزامن.",
		"doctrine_en": "Relentless Kinetic Assault & Heavy Mechs testing sync resilience.",
		"accent": "#FB923C",
		"champion_sprite": ASSET_ARES_MECH,
		"trooper_sprite": ASSET_ARES_BOT,
		"operator_sprite": ASSET_ARES_OPERATOR,
		"emblem_or_hq": ASSET_ARES_EMBLEM,
	},
	"oracle": {
		"code": "ORACLE",
		"name_ar": "ORACLE — الاستبصار",
		"name_en": "ORACLE — Foresight & Signal",
		"doctrine_ar": "استشعار الإشارة وقراءة التحركات قبل وقوعها.",
		"doctrine_en": "Signal Foresight & Predictive Tactical Telemetry.",
		"accent": "#B388FF",
		"champion_sprite": ASSET_ORACLE_CHAMP,
		"trooper_sprite": ASSET_ORACLE_TROOPER,
		"operator_sprite": ASSET_ORACLE_OPERATOR,
		"emblem_or_hq": ASSET_ORACLE_HQ,
	},
	"gaia": {
		"code": "GAIA",
		"name_ar": "GAIA — حكم الطبيعة",
		"name_en": "GAIA — Law of Nature",
		"doctrine_ar": "توازن حيوي واستدامة متجددة تحمي الموارد.",
		"doctrine_en": "Living Equilibrium & Regenerative Bio-Defense.",
		"accent": "#00FFA3",
		"champion_sprite": ASSET_GAIA_CHAMP,
		"trooper_sprite": ASSET_GAIA_TROOPER,
		"operator_sprite": ASSET_GAIA_OPERATOR,
		"emblem_or_hq": ASSET_GAIA_EMBLEM,
	},
	"prometheus": {
		"code": "PROMETHEUS",
		"name_ar": "PROMETHEUS — نور الحدود",
		"name_en": "PROMETHEUS — Light Beyond Boundaries",
		"doctrine_ar": "شعلة الابتكار والطاقة الفائقة التي تتجاوز القيود.",
		"doctrine_en": "Unbound Innovation & Hyper-Energetic Breakthroughs.",
		"accent": "#FFD740",
		"champion_sprite": ASSET_PROM_CHAMP,
		"trooper_sprite": ASSET_PROM_TROOPER,
		"operator_sprite": ASSET_PROM_OPERATOR,
		"emblem_or_hq": ASSET_PROM_HQ,
	},
}

const STAGE_DIORAMAS: Dictionary = {
	"prime_core": [
		{
			"path": ASSET_DEUS_HERO_ART, "anchor_x": 0.14, "anchor_y": 0.80, "target_height": 265.0,
			"accent": "#00D4FF", "flip_h": false, "depth_layer": 1.1, "faction_id": "deus", "label": "DEUS // COMMANDER",
		},
		{
			"path": ASSET_DEUS_OPERATOR, "anchor_x": 0.86, "anchor_y": 0.80, "target_height": 255.0,
			"accent": "#38BDF8", "flip_h": true, "depth_layer": 1.0, "faction_id": "deus", "label": "NR-07 // PRIME LINK",
		},
	],
	"signal_lost": [
		{
			"path": ASSET_ARES_SENTINEL, "anchor_x": 0.14, "anchor_y": 0.80, "target_height": 230.0,
			"accent": "#FF5252", "flip_h": false, "depth_layer": 0.8, "faction_id": "ares", "label": "OFFLINE",
		},
		{
			"path": ASSET_DEUS_BOT, "anchor_x": 0.86, "anchor_y": 0.80, "target_height": 220.0,
			"accent": "#FF5252", "flip_h": true, "depth_layer": 0.8, "faction_id": "deus", "label": "0.00 Hz",
		},
	],
	"deus_awakening": [
		{
			"path": ASSET_DEUS_BOT, "anchor_x": 0.13, "anchor_y": 0.80, "target_height": 245.0,
			"accent": "#00D4FF", "flip_h": false, "depth_layer": 1.1, "faction_id": "deus", "label": "COMBAT BOT",
		},
		{
			"path": ASSET_DEUS_RECON, "anchor_x": 0.87, "anchor_y": 0.66, "target_height": 185.0,
			"accent": "#00FFA3", "flip_h": true, "depth_layer": 1.25, "faction_id": "deus", "label": "RECON DRONE",
		},
	],
	"cyber_olympics": [
		{
			"path": ASSET_DEUS_HERO_ART, "anchor_x": 0.13, "anchor_y": 0.81, "target_height": 270.0,
			"accent": "#00D4FF", "flip_h": false, "depth_layer": 1.2, "faction_id": "deus", "label": "DEUS // SYNC 100%",
		},
		{
			"path": ASSET_ARES_MECH, "anchor_x": 0.87, "anchor_y": 0.81, "target_height": 275.0,
			"accent": "#FB923C", "flip_h": true, "depth_layer": 1.2, "faction_id": "ares", "label": "ARES // STANDBY 5s",
		},
	],
	"thrones_1": [
		{
			"path": ASSET_DEUS_BOT, "anchor_x": 0.12, "anchor_y": 0.80, "target_height": 235.0,
			"accent": "#00D4FF", "flip_h": false, "depth_layer": 1.0, "faction_id": "deus", "label": "DEUS",
		},
		{
			"path": ASSET_ARES_MECH, "anchor_x": 0.88, "anchor_y": 0.80, "target_height": 245.0,
			"accent": "#FB923C", "flip_h": true, "depth_layer": 1.0, "faction_id": "ares", "label": "ARES",
		},
		{
			"path": ASSET_ORACLE_CHAMP, "anchor_x": 0.50, "anchor_y": 0.85, "target_height": 205.0,
			"accent": "#B388FF", "flip_h": false, "depth_layer": 0.75, "faction_id": "oracle", "label": "ORACLE",
		},
	],
	"thrones_2": [
		{
			"path": ASSET_GAIA_CHAMP, "anchor_x": 0.13, "anchor_y": 0.80, "target_height": 255.0,
			"accent": "#00FFA3", "flip_h": false, "depth_layer": 1.15, "faction_id": "gaia", "label": "GAIA",
		},
		{
			"path": ASSET_PROM_CHAMP, "anchor_x": 0.87, "anchor_y": 0.80, "target_height": 255.0,
			"accent": "#FFD740", "flip_h": true, "depth_layer": 1.15, "faction_id": "prometheus", "label": "PROMETHEUS",
		},
	],
	"all_factions": [
		{
			"path": ASSET_GAIA_CHAMP, "anchor_x": 0.10, "anchor_y": 0.81, "target_height": 235.0,
			"accent": "#00FFA3", "flip_h": false, "depth_layer": 0.9, "faction_id": "gaia", "label": "GAIA",
		},
		{
			"path": ASSET_ARES_MECH, "anchor_x": 0.25, "anchor_y": 0.83, "target_height": 250.0,
			"accent": "#FB923C", "flip_h": false, "depth_layer": 1.05, "faction_id": "ares", "label": "ARES",
		},
		{
			"path": ASSET_ORACLE_CHAMP, "anchor_x": 0.75, "anchor_y": 0.83, "target_height": 250.0,
			"accent": "#B388FF", "flip_h": true, "depth_layer": 1.05, "faction_id": "oracle", "label": "ORACLE",
		},
		{
			"path": ASSET_PROM_CHAMP, "anchor_x": 0.90, "anchor_y": 0.81, "target_height": 235.0,
			"accent": "#FFD740", "flip_h": true, "depth_layer": 0.9, "faction_id": "prometheus", "label": "PROMETHEUS",
		},
		{
			"path": ASSET_DEUS_HERO_ART, "anchor_x": 0.50, "anchor_y": 0.86, "target_height": 265.0,
			"accent": "#00D4FF", "flip_h": false, "depth_layer": 1.25, "faction_id": "deus", "label": "DEUS",
		},
	],
	"title_card": [
		{
			"path": ASSET_GAIA_CHAMP, "anchor_x": 0.11, "anchor_y": 0.82, "target_height": 255.0,
			"accent": "#00FFA3", "flip_h": false, "depth_layer": 0.85, "faction_id": "gaia", "label": "GAIA",
		},
		{
			"path": ASSET_ARES_MECH, "anchor_x": 0.24, "anchor_y": 0.84, "target_height": 275.0,
			"accent": "#FB923C", "flip_h": false, "depth_layer": 1.05, "faction_id": "ares", "label": "ARES",
		},
		{
			"path": ASSET_ORACLE_CHAMP, "anchor_x": 0.76, "anchor_y": 0.84, "target_height": 275.0,
			"accent": "#B388FF", "flip_h": true, "depth_layer": 1.05, "faction_id": "oracle", "label": "ORACLE",
		},
		{
			"path": ASSET_PROM_CHAMP, "anchor_x": 0.89, "anchor_y": 0.82, "target_height": 255.0,
			"accent": "#FFD740", "flip_h": true, "depth_layer": 0.85, "faction_id": "prometheus", "label": "PROMETHEUS",
		},
		{
			"path": ASSET_DEUS_HERO_ART, "anchor_x": 0.50, "anchor_y": 0.88, "target_height": 295.0,
			"accent": "#00D4FF", "flip_h": false, "depth_layer": 1.3, "faction_id": "deus", "label": "DEUS",
		},
	],
}

const PANELS: Array[Dictionary] = [
	{
		"tag": "2189 — THE PRIME CODE",
		"title_en": "In the beginning, there was the Code.",
		"body_en": "The Code belonged to no one.\nIt was an impartial measure judging the world: Are you worthy? Did you choose?",
		"title_ar": "في بداية كل شيء، كان الكود.",
		"body_ar": "لم يكن الكود ملكًا لأحد.\nكان مقياسًا عادلًا تحكّم به العالم: هل أنت مستحق؟ هل اخترت؟",
		"accent": "#00D4FF",
		"hold": 3.6,
		"bg": "res://assets/backgrounds_ready/bg_deus_ex_ai_mainframe.png",
		"showcase": "prime_core",
	},
	{
		"tag": "THE FALL — THE GLOBAL BROADCAST",
		"title_en": "Then the Global Broadcast fell silent.",
		"body_en": "Everything wired to the network went dark in a single second.\nNo declaration of war. No visible cause. Only... silence.",
		"title_ar": "ثم صمت البث العالمي.",
		"body_ar": "سقط كل ما يعتمد على الشبكة في ثانية واحدة.\nبلا إعلان حرب، وبلا سبب ظاهر. فقط... صمت.",
		"accent": "#FF5252",
		"hold": 3.6,
		"bg": "res://assets/backgrounds_ready/bg_underground_hacker_bunker.png",
		"showcase": "signal_lost",
	},
	{
		"tag": "THE AWAKENING — DEUS",
		"title_en": "DEUS awakened.",
		"body_en": "An autonomous command grid rebooted from the ashes.\nThe first line DEUS decoded was not an order... it was a question.",
		"title_ar": "استيقظ DEUS.",
		"body_ar": "شبكة قيادة مستقلة أُعيد تشغيلها من الرماد.\nأول ما قرأه DEUS لم يكن أمرًا... بل سؤالًا.",
		"accent": "#00FFA3",
		"hold": 3.7,
		"bg": "res://assets/backgrounds_ready/bg_deus_reboot_citadel.png",
		"showcase": "deus_awakening",
	},
	{
		"tag": "THE RULE — CYBER-OLYMPICS",
		"title_en": "Here, no one dies.",
		"body_en": "Conflict was reborn as a pure sport of mind and synchronization.\nAny unit whose sync drops to zero recalibrates after five seconds in STANDBY.",
		"title_ar": "هنا لا يموت أحد.",
		"body_ar": "أُعيد اختراع الصراع كلعبة عقل وتزامن.\nمن يهبط تزامنه إلى الصفر يعود للحساب بعد خمس ثوانٍ من إعادة المعايرة.",
		"accent": "#38BDF8",
		"hold": 3.9,
		"bg": "res://assets/backgrounds_ready/bg_ares_iron_front.png",
		"showcase": "cyber_olympics",
	},
	{
		"tag": "THE FIVE THRONES — ORDER & SIGNAL",
		"title_en": "The First Three Thrones.",
		"body_en": "Architecture of Order — DEUS\nKinetic Force — ARES\nForesight & Signal — ORACLE",
		"title_ar": "العروش الثلاثة الأولى.",
		"body_ar": "هندسة الوجود — DEUS\nقوة الحركة — ARES\nمعرفة ما سيأتي — ORACLE",
		"accent": "#B388FF",
		"hold": 3.7,
		"bg": "res://assets/backgrounds_ready/bg_oracle_signal_sanctum.png",
		"showcase": "thrones_1",
	},
	{
		"tag": "THE FIVE THRONES — LIFE & FIRE",
		"title_en": "And the Remaining Two.",
		"body_en": "Law of Nature — GAIA\nLight Beyond Boundaries — PROMETHEUS\nStanding between them... is you.",
		"title_ar": "والعرشان الباقيان.",
		"body_ar": "حُكم الطبيعة — GAIA\nنور الحدود التي لا يجوز تجاوزها — PROMETHEUS\nبينها... أنت.",
		"accent": "#FFD740",
		"hold": 3.7,
		"bg": "res://assets/backgrounds_ready/bg_gaia_bio_domain.png",
		"showcase": "thrones_2",
	},
	{
		"tag": "THE CHOICE — YOU",
		"title_en": "The Code decides...",
		"body_en": "And you are the one who chooses.\nCommand, construct, negotiate, and synchronize DEUS's path.",
		"title_ar": "الكود يقرّر...",
		"body_ar": "وأنت من تختار،\nفمسار DEUS بيدك: قيادة وبناء ودبلوماسية وتزامن.",
		"accent": "#00D4FF",
		"hold": 3.8,
		"bg": "res://assets/backgrounds_ready/bg_deus_reboot_citadel.png",
		"showcase": "all_factions",
	},
]
# cspell:enable
