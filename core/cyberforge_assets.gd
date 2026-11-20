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
