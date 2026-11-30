class_name BackgroundCatalog
extends RefCounted

## فهرس الخلفيات الجاهزة (من التنزيلات ولقطات الشاشة) استعداداً لسيناريو اللعبة الكامل.
## يقرأ البيانات من data/backgrounds_catalog.json ويبني RoomData أو يحمّل Texture2D مباشرة.

const CATALOG_JSON_PATH: String = "res://data/backgrounds_catalog.json"

static var _cached_catalog: Dictionary = {}


static func load_catalog(force_reload: bool = false) -> Dictionary:
	if not _cached_catalog.is_empty() and not force_reload:
		return _cached_catalog
	if not FileAccess.file_exists(CATALOG_JSON_PATH):
		return {}
	var raw: String = FileAccess.get_file_as_string(CATALOG_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_cached_catalog = parsed as Dictionary
	return _cached_catalog


static func get_chapters() -> Array[Dictionary]:
	var cat: Dictionary = load_catalog()
	var out: Array[Dictionary] = []
	for item: Variant in (cat.get("chapters", []) as Array):
		if item is Dictionary:
			out.append(item as Dictionary)
	return out


static func get_all_backgrounds() -> Array[Dictionary]:
	var cat: Dictionary = load_catalog()
	var out: Array[Dictionary] = []
	for item: Variant in (cat.get("backgrounds", []) as Array):
		if item is Dictionary:
			out.append(item as Dictionary)
	return out


static func get_background_by_id(bg_id: String) -> Dictionary:
	for entry: Dictionary in get_all_backgrounds():
		if str(entry.get("id", "")) == bg_id:
			return entry
	return {}


static func get_backgrounds_by_chapter(chapter_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in get_all_backgrounds():
		if str(entry.get("chapter", "")) == chapter_id:
			out.append(entry)
	return out


static func load_texture_by_id(bg_id: String) -> Texture2D:
	var entry: Dictionary = get_background_by_id(bg_id)
	var path: String = str(entry.get("path", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func create_room_data(room_index: int, bg_id: String, room_width: float = 1024.0, room_height: float = 768.0) -> RoomData:
	var entry: Dictionary = get_background_by_id(bg_id)
	var rd := RoomData.new()
	rd.room_id = room_index
	rd.room_name = str(entry.get("title_en", "Sector %02d" % (room_index + 1)))
	rd.bounds = Rect2(float(room_index) * room_width, 0.0, room_width, room_height)
	var accent_hex: String = str(entry.get("accent_color", "#00F0FF"))
	rd.accent_color = Color(accent_hex)
	rd.background_path = str(entry.get("path", ""))
	return rd
