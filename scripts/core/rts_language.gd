class_name RTSLanguage
extends RefCounted

## مدير اللغة الموحد (الإنجليزية أولاً ثم العربية) مع الحفظ المحلي.

const SAVE_MGR := preload("res://core/local_save_manager.gd")

const SAVE_KEY: String = "language"
const META_KEY: String = "deus_language"
const DEFAULT_LANG: String = "en"

static var _listeners: Array[Callable] = []


static func subscribe(cb: Callable) -> void:
	if cb.is_valid() and not _listeners.has(cb):
		_listeners.append(cb)


static func unsubscribe(cb: Callable) -> void:
	_listeners.erase(cb)


static func _notify_listeners() -> void:
	var kept: Array[Callable] = []
	for cb: Callable in _listeners:
		if cb.is_valid():
			kept.append(cb)
	_listeners = kept
	for cb: Callable in _listeners:
		if cb.is_valid():
			cb.call()


static func get_layout_direction() -> Control.LayoutDirection:
	return Control.LAYOUT_DIRECTION_RTL if is_arabic() else Control.LAYOUT_DIRECTION_LTR


static func apply_direction(ctrl: Control) -> void:
	if ctrl != null:
		ctrl.layout_direction = get_layout_direction()


static func _normalize(code: String) -> String:
	return "ar" if code.strip_edges().to_lower() == "ar" else "en"


static func get_lang() -> String:
	if Engine.has_meta(META_KEY):
		return _normalize(str(Engine.get_meta(META_KEY)))
	return DEFAULT_LANG


static func is_english() -> bool:
	return get_lang() == "en"


static func is_arabic() -> bool:
	return get_lang() == "ar"


static func set_lang(code: String, persist: bool = true) -> String:
	var norm: String = _normalize(code)
	Engine.set_meta(META_KEY, norm)
	if persist:
		var data: Dictionary = SAVE_MGR.load_game_data()
		data[SAVE_KEY] = norm
		SAVE_MGR.save_game_data(data)
	_notify_listeners()
	return norm


static func toggle_lang(persist: bool = true) -> String:
	return set_lang("ar" if is_english() else "en", persist)


static func apply_saved_at_boot() -> void:
	var data: Dictionary = SAVE_MGR.load_game_data()
	var saved: String = str(data.get(SAVE_KEY, DEFAULT_LANG))
	Engine.set_meta(META_KEY, _normalize(saved))


static func pick(en_text: String, ar_text: String) -> String:
	return en_text if is_english() else ar_text


static func get_toggle_button_text() -> String:
	return "🌐 EN ▸ العربية" if is_english() else "🌐 العربية ▸ EN"
