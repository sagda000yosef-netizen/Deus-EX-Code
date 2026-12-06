class_name DeusIntroData
extends RefCounted

# cspell:disable
## بيانات لوحات المقدمة السينمائية السبعة ومسارات الأصول المستخدمة في استعراضها.

const ASSET_DEUS_EMBLEM: String = "res://assets/processed/deus/icons/deus_emblem.svg"
const ASSET_ARES_EMBLEM: String = "res://assets/processed/ares/icons/ares_emblem.svg"
const ASSET_GAIA_EMBLEM: String = "res://assets/processed/gaia/icons/gaia_emblem.svg"
const ASSET_DEUS_CC: String = "res://assets/processed/deus/buildings/deus_command_center.png"
const ASSET_DEUS_BOT: String = "res://assets/processed/deus/units/deus_combat_bot.png"
const ASSET_ARES_MECH: String = "res://assets/processed/ares/units/ares_heavy_mech.png"
const ASSET_GAIA_CHAMP: String = "res://assets/processed/gaia/units/gaia_champion.png"
const ASSET_ORACLE_HQ: String = "res://assets/processed/oracle/buildings/oracle_hq.png"
const ASSET_ORACLE_CHAMP: String = "res://assets/processed/oracle/units/oracle_champion.png"
const ASSET_PROM_HQ: String = "res://assets/processed/prometheus/buildings/prometheus_hq.png"
const ASSET_PROM_CHAMP: String = "res://assets/processed/prometheus/units/prometheus_champion.png"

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
