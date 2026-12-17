class_name BossShowdownTexts
extends RefCounted
## Bilingual (EN/AR) text dictionary for the Rogue Mecha-Rex Showdown stage in Deus Ex Code.

const LANG := preload("res://scripts/core/rts_language.gd")

const EN: Dictionary = {
	"boss_rex_name": "ROGUE MECHA-REX ALPHA",
	"boss_exit_btn": "↩️ Return",
	"boss_dash_ready": "⚡ Dash [Shift] | Jump [Space]",
	"boss_intro_banner": "⚔️ ALERT! Rogue Mecha-Rex breaches the canyon!",
	"boss_controls_hint": "Move 2D: WASD/Arrows | Jump: Space | Dash: Shift | Fire: Click | Weapons: 1-8",
	"boss_victory_title": "🏆 ROGUE REX DEFEATED!",
	"boss_victory_desc": "Threat neutralized and sector secured!\nReward: +150 Commander XP ⭐",
	"boss_defeat_title": "💥 HERO RECALIBRATING!",
	"boss_defeat_desc": "Retry and time Holo-Shield [8] & Sonic Wave [7] to counter attacks!",
	"boss_rematch_btn": "🔁 Rematch",
	"boss_return_btn": "↩️ Back to Menu",
	"boss_paused": "PAUSED ⏸",
	"boss_touch_btn": "🎮 Pad",
	"wpn_pulse_pistol": "Pulse",
	"wpn_rail_rifle": "Railgun",
	"wpn_plasma_shotgun": "Shotgun",
	"wpn_shock_baton": "EMP Baton",
	"wpn_heavy_launcher": "Launcher",
	"wpn_cryo_blaster": "Cryo",
	"wpn_sonic_emitter": "Sonic",
	"wpn_holo_shield": "Shield",
}

const AR: Dictionary = {
	"boss_rex_name": "التيريكس الآلي المتمرد (ROGUE MECHA-REX)",
	"boss_exit_btn": "↩️ العودة",
	"boss_dash_ready": "⚡ اندفاع [Shift] | قفز [Space]",
	"boss_intro_banner": "⚔️ حذارِ! الميكا-تيريكس المتمرد يقتحم الوادي!",
	"boss_controls_hint": "تحرّك 2D: WASD/الأسهم | قفز: Space | اندفاع: Shift | إطلاق: نقر | أسلحة: 1-8",
	"boss_victory_title": "🏆 انتصار ساحق!",
	"boss_victory_desc": "تم إيقاف الميكا-تيريكس المتمرد وتأمين القطاع!\nالمكافأة: +150 خبرة قائد ⭐",
	"boss_defeat_title": "💥 سقط البطل على الجرف",
	"boss_defeat_desc": "أعد المحاولة واستخدم درع الهولو [8] والموجة الصوتية [7] لصد الهجمات!",
	"boss_rematch_btn": "🔁 إعادة المواجهة",
	"boss_return_btn": "↩️ العودة للقائمة",
	"boss_paused": "إيقاف مؤقت ⏸",
	"boss_touch_btn": "🎮 لمس",
	"wpn_pulse_pistol": "مسدس نبض",
	"wpn_rail_rifle": "بندقية ليزر",
	"wpn_plasma_shotgun": "شوزن بلازما",
	"wpn_shock_baton": "صاعق EMP",
	"wpn_heavy_launcher": "قاذف ثقيل",
	"wpn_cryo_blaster": "مدفع تجميد",
	"wpn_sonic_emitter": "موجة صوتية",
	"wpn_holo_shield": "درع هولو",
}


static func tr_key(key: String) -> String:
	var table: Dictionary = EN if LANG.is_english() else AR
	return str(table.get(key, key))
