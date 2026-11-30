class_name CyberForgeAssets
extends RefCounted

## مدير تحميل وتجهيز أصول وشخصيات CyberForge المستوردة من Google AI Studio.
## يوفر تحميل النسيج (Texture2D) وتوليد أيقونات واجهة مخزّنة مؤقتاً (ImageTexture).

const CHAR_PLAYER_AVATAR: String = "res://assets/cyberforge/characters/NR-07_avatar.png"
const CHAR_PLAYER_FULL: String = "res://assets/cyberforge/characters/active_NR-07_character.png"
const CHAR_RIVAL_FULL: String = "res://assets/cyberforge/characters/ARC-9_character.png"
const ASSET_DRONE: String = "res://assets/cyberforge/assets/DRN-Q02_recon_quad.png"
const ASSET_NEURAL_CHIP: String = "res://assets/cyberforge/assets/CYB-N99_neural_chip.png"
const ASSET_TERMINAL: String = "res://assets/cyberforge/assets/PRP-T01_cyber_terminal.png"
const ASSET_PLASMA_KATANA: String = "res://assets/cyberforge/assets/active_WPN-K01_plasma_katana.png"
const ASSET_EMP_GRENADE: String = "res://assets/cyberforge/assets/WPN-E04_emp_grenade.svg"
const CONCEPT_ARENA: String = "res://assets/cyberforge/concepts/concept-arena.jpg"
const CONCEPT_ARMORY: String = "res://assets/cyberforge/concepts/concept-armory.jpg"
const BG_SKYBRIDGE_RAIN: String = "res://assets/cyberforge/backgrounds/skybridge_rain.jpg"
const BG_SKYBRIDGE_SUNSET: String = "res://assets/cyberforge/backgrounds/skybridge_sunset.jpg"
const BG_TEMPLE_HALL_SUNLIT: String = "res://assets/cyberforge/backgrounds/temple_hall_sunlit.jpg"
const BG_TEMPLE_STAIRWAY_DAYLIGHT: String = "res://assets/cyberforge/backgrounds/temple_stairway_daylight.jpg"
const BG_TEMPLE_STAIRWAY_NIGHT: String = "res://assets/cyberforge/backgrounds/temple_stairway_night.jpg"
const BG_HINDU_BUDDHIST_TEMPLE_NIGHT: String = "res://assets/cyberforge/backgrounds/hindu_buddhist_temple_night.jpg"
const BG_HINDU_BUDDHIST_TEMPLE_RAIN: String = "res://assets/cyberforge/backgrounds/hindu_buddhist_temple_rain.jpg"
const BG_DESERT_MOON_MONOLITH: String = "res://assets/backgrounds_ready/bg_desert_moon_monolith.png"
const BG_TWIN_AI_AVENUE: String = "res://assets/backgrounds_ready/bg_twin_ai_avenue.png"
const BG_CYBER_ORACLE_SANCTUM: String = "res://assets/backgrounds_ready/bg_cyber_oracle_sanctum.png"
const BG_ANDROID_CIVIC_PLAZA: String = "res://assets/backgrounds_ready/bg_android_civic_plaza.png"
const BG_COASTAL_TACTICAL_BASE: String = "res://assets/backgrounds_ready/bg_coastal_tactical_base.png"
const BG_UNDERGROUND_HACKER_BUNKER: String = "res://assets/backgrounds_ready/bg_underground_hacker_bunker.png"
const BG_DEUS_EX_AI_MAINFRAME: String = "res://assets/backgrounds_ready/bg_deus_ex_ai_mainframe.png"
const CHAR_ENG12: String = "res://assets/cyberforge/characters/ENG-12_character.png"
const CHAR_HVY01_CRIMSON: String = "res://assets/cyberforge/characters/HVY-01_crimson_character.png"
const CHAR_HVY01_CYAN: String = "res://assets/cyberforge/characters/HVY-01_cyan_character.png"
const CHAR_HVY01_VISOR: String = "res://assets/cyberforge/characters/HVY-01_visor_character.png"
const CHAR_KAI22: String = "res://assets/cyberforge/characters/KAI-22_character.png"
const CHAR_KAI22_TACTICAL: String = "res://assets/cyberforge/characters/KAI-22_tactical_character.png"
const ASSET_SHIELD_DRONE: String = "res://assets/cyberforge/assets/DRN-D11_shield_drone.png"
const ASSET_SPIDER_BOT: String = "res://assets/cyberforge/assets/DRN-S05_spider_bot.png"
const ASSET_PULSE_SMG: String = "res://assets/cyberforge/assets/WPN-P09_pulse_smg.png"
const ASSET_RAIL_RIFLE: String = "res://assets/cyberforge/assets/WPN-R15_rail_rifle.png"
const PIXEL_BG_CORRIDOR: String = "res://assets/pixel_olympics/backgrounds/bg_calibration_corridor.png"
const PIXEL_BG_NEURAL_GRID: String = "res://assets/pixel_olympics/backgrounds/bg_neural_grid_core.png"
const PIXEL_CHAR_ATHLETE: String = "res://assets/pixel_olympics/characters/char_cyber_athlete_cyan.png"
const PIXEL_CHAR_SENTINEL: String = "res://assets/pixel_olympics/characters/char_sentinel_bot_amber.png"
const PIXEL_ICON_CHIP: String = "res://assets/pixel_olympics/icons/icon_neural_chip.png"
const PIXEL_PROP_TERMINAL: String = "res://assets/pixel_olympics/icons/prop_cyber_terminal.png"
const PIXEL_SHEET_HERO_IDLE: String = "res://assets/pixel_olympics/sheets/hero_idle_sheet.png"
const PIXEL_SHEET_HERO_WALK: String = "res://assets/pixel_olympics/sheets/hero_walk_sheet.png"
const PIXEL_SHEET_HERO_JUMP: String = "res://assets/pixel_olympics/sheets/hero_jump_sheet.png"
const PIXEL_SHEET_HERO_STRIKE: String = "res://assets/pixel_olympics/sheets/hero_strike_sheet.png"
const PIXEL_SHEET_SENTINEL_IDLE: String = "res://assets/pixel_olympics/sheets/sentinel_idle_sheet.png"
const PIXEL_SHEET_SENTINEL_WALK: String = "res://assets/pixel_olympics/sheets/sentinel_walk_sheet.png"
const PIXEL_SHEET_SENTINEL_STRIKE: String = "res://assets/pixel_olympics/sheets/sentinel_strike_sheet.png"
const FRAMES_HERO: String = "res://data/animations/hero_sprite_frames.tres"
const FRAMES_SENTINEL: String = "res://data/animations/sentinel_sprite_frames.tres"

static var _icon_cache: Dictionary = {}


static func load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func load_ui_icon(path: String, size_px: int = 22) -> Texture2D:
	var cache_key: String = "%s@%d" % [path, size_px]
	if _icon_cache.has(cache_key):
		return _icon_cache[cache_key] as Texture2D

	var tex: Texture2D = load_texture(path)
	if tex == null:
		return null

	var src_img: Image = tex.get_image()
	if src_img == null:
		return tex

	var img: Image = src_img.duplicate() as Image
	if img == null:
		return tex
	if img.is_compressed():
		if img.decompress() != OK:
			return tex
	img.resize(size_px, size_px, Image.INTERPOLATE_LANCZOS)
	var icon_tex: ImageTexture = ImageTexture.create_from_image(img)
	_icon_cache[cache_key] = icon_tex
	return icon_tex
