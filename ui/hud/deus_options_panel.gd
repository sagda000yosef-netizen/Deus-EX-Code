class_name DeusOptionsPanel
extends PanelContainer

## لوحة الإعدادات الموحدة — تُفتح من القائمة الرئيسية (وقابلة لإعادة الاستخدام من أي شاشة).
## • مستويات صوت منفصلة عبر موجزات الصوت الموجودة: BGM / SFX / Voice / Master
## • شدة اهتزاز الشاشة (Screen Shake) — احترامًا لطابع اللعبة السلمي
## • تُحفظ في ملف الحفظ المحلي عبر LocalSaveManager (مصدر الحقيقة الوحيد)

const SAVE_MGR := preload("res://core/local_save_manager.gd")
const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const LANG := preload("res://scripts/core/rts_language.gd")

const OPTIONS_KEY: String = "options"

## الشكل المحفوظ: {"master": 1.0, "bgm": 0.8, "sfx": 0.9, "voice": 1.0, "shake": 1.0}
var _sliders: Dictionary = {} # option_id -> HSlider
var _value_labels: Dictionary = {} # option_id -> Label
var _slider_labels_by_id: Dictionary = {} # option_id -> Label
var _diff_btns: Array[Button] = []
var _title_lbl: Label = null
var _diff_lbl: Label = null
var _lang_lbl: Label = null
var _lang_btn: Button = null
var _hint_lbl: Label = null
var _close_btn: Button = null


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_panel()


func open_panel() -> void:
	_load_options()
	_apply_language_texts()
	visible = true


func close_panel() -> void:
	visible = false


func _build_panel() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.1, 0.97)
	style.border_color = DeusUiKit.C_ACCENT
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 22.0
	style.content_margin_bottom = 22.0
	add_theme_stylebox_override("panel", style)

	# حاوية متمركزة تحصر اللوحة في منتصف الشاشة
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var outer := VBoxContainer.new()
	outer.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(outer)

	var spacer_top := Control.new()
	spacer_top.custom_minimum_size = Vector2(0.0, 120.0)
	outer.add_child(spacer_top)

	var inner := PanelContainer.new()
	var inner_style := StyleBoxFlat.new()
	inner_style.bg_color = Color(0.03, 0.07, 0.14, 0.98)
	inner_style.border_color = DeusUiKit.C_ACCENT
	inner_style.set_border_width_all(1)
	inner_style.set_corner_radius_all(10)
	inner_style.content_margin_left = 26.0
	inner_style.content_margin_right = 26.0
	inner_style.content_margin_top = 20.0
	inner_style.content_margin_bottom = 20.0
	inner.add_theme_stylebox_override("panel", inner_style)
	outer.add_child(inner)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(460.0, 0.0)
	inner.add_child(v)

	_title_lbl = Label.new()
	_title_lbl.text = "⚙ الإعدادات"
	DeusUiKit.style_label(_title_lbl, 22, DeusUiKit.C_ACCENT)
	v.add_child(_title_lbl)
	v.add_child(_make_separator())

	_add_slider(v, "master", "الصوت العام (Master)", 1.0)
	_add_slider(v, "bgm", "الموسيقى (BGM)", 0.8)
	_add_slider(v, "sfx", "المؤثرات (SFX)", 0.9)
	_add_slider(v, "voice", "الأصوات (Voice)", 1.0)
	_add_slider(v, "shake", "شدّة اهتزاز الشاشة", 1.0)

	var diff_row := HBoxContainer.new()
	diff_row.name = "DifficultyRow"
	diff_row.add_theme_constant_override("separation", 8)
	_diff_lbl = Label.new()
	_diff_lbl.text = "مستوى الصعوبة"
	_diff_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	DeusUiKit.style_label(_diff_lbl, 13, DeusUiKit.C_TEXT)
	diff_row.add_child(_diff_lbl)
	_diff_btns.clear()
	for tidx: int in range(DIFFICULTY.TIERS.size()):
		var d_btn := Button.new()
		d_btn.name = "DifficultyBtn_%d" % tidx
		d_btn.text = DIFFICULTY.get_label(tidx)
		d_btn.focus_mode = Control.FOCUS_NONE
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeusUiKit.style_button(d_btn, 11)
		var captured_idx: int = tidx
		d_btn.pressed.connect(func() -> void:
			DIFFICULTY.set_tier(captured_idx, true)
			_refresh_difficulty_buttons()
		)
		diff_row.add_child(d_btn)
		_diff_btns.append(d_btn)
	v.add_child(diff_row)
	_refresh_difficulty_buttons()

	var lang_row := HBoxContainer.new()
	lang_row.name = "LanguageRow"
	lang_row.add_theme_constant_override("separation", 8)
	_lang_lbl = Label.new()
	_lang_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	DeusUiKit.style_label(_lang_lbl, 13, DeusUiKit.C_TEXT)
	lang_row.add_child(_lang_lbl)
	_lang_btn = Button.new()
	_lang_btn.name = "OptionsLanguageButton"
	_lang_btn.focus_mode = Control.FOCUS_NONE
	_lang_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_button(_lang_btn, 12)
	_lang_btn.pressed.connect(func() -> void:
		LANG.toggle_lang(true)
		_apply_language_texts()
	)
	lang_row.add_child(_lang_btn)
	v.add_child(lang_row)

	v.add_child(_make_separator())

	_hint_lbl = Label.new()
	_hint_lbl.text = "يُحفظ تلقائيًا مع ملف تقدمك المحلي."
	DeusUiKit.style_label(_hint_lbl, 11, DeusUiKit.C_TEXT_DIM)
	v.add_child(_hint_lbl)

	_close_btn = Button.new()
	_close_btn.text = "✔ إغلاق"
	_close_btn.custom_minimum_size = Vector2(0.0, 38.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(_close_btn, 14)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.05, 0.16, 0.28, 0.95)
	bs.border_color = DeusUiKit.C_OK
	bs.set_border_width_all(1)
	bs.set_corner_radius_all(8)
	_close_btn.add_theme_stylebox_override("normal", bs)
	_close_btn.pressed.connect(close_panel)
	v.add_child(_close_btn)
	_apply_language_texts()


func _make_separator() -> HSeparator:
	var sep := HSeparator.new()
	sep.modulate = Color(0.0, 0.83, 1.0, 0.35)
	return sep


func _add_slider(parent: VBoxContainer, option_id: String, label_text: String, default_val: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(210.0, 0.0)
	DeusUiKit.style_label(lbl, 13, DeusUiKit.C_TEXT)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = default_val
	slider.custom_minimum_size = Vector2(200.0, 20.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_NONE
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.text = "%d%%" % int(default_val * 100.0)
	val_lbl.custom_minimum_size = Vector2(52.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DeusUiKit.style_label(val_lbl, 12, DeusUiKit.C_ACCENT, false)
	val_lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_child(val_lbl)

	slider.value_changed.connect(func(new_val: float) -> void:
		val_lbl.text = "%d%%" % int(new_val * 100.0)
		_apply_and_save(option_id, new_val)
	)

	_slider_labels_by_id[option_id] = lbl
	parent.add_child(row)
	_sliders[option_id] = slider
	_value_labels[option_id] = val_lbl


func _apply_and_save(option_id: String, value: float) -> void:
	_apply_option(option_id, value)
	_save_options()


## يطبّق قيمة خيار واحد فورًا على محرك الصوت أو متغير الاهتزاز.
func _apply_option(option_id: String, value: float) -> void:
	var bus_idx: int = -1
	match option_id:
		"master":
			bus_idx = AudioServer.get_bus_index("Master")
		"bgm":
			bus_idx = AudioServer.get_bus_index("BGM")
		"sfx":
			bus_idx = AudioServer.get_bus_index("SFX")
		"voice":
			bus_idx = AudioServer.get_bus_index("Voice")
		"shake":
			# متغير عام تقرأه أنظمة اهتزاز الكاميرا
			Engine.set_meta("deus_screen_shake_scale", value)
		_:
			return
	if bus_idx >= 0:
		# خطي → ديسيبل (0 = صامت)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(value, 0.0001)))
		AudioServer.set_bus_mute(bus_idx, value <= 0.001)


## قراءة قيمة اهتزاز الشاشة من أي نظام (دالة ثابتة للراحة).
static func get_screen_shake_scale() -> float:
	if Engine.has_meta("deus_screen_shake_scale"):
		return float(Engine.get_meta("deus_screen_shake_scale"))
	return 1.0


# === الحفظ والتحميل ===

func _collect_current() -> Dictionary:
	var out: Dictionary = {}
	for id: String in _sliders.keys():
		out[id] = float((_sliders[id] as HSlider).value)
	return out


func _save_options() -> void:
	var data: Dictionary = SAVE_MGR.load_game_data()
	data[OPTIONS_KEY] = _collect_current()
	SAVE_MGR.save_game_data(data)


func _apply_language_texts() -> void:
	LANG.apply_direction(self)
	if _title_lbl != null:
		_title_lbl.text = LANG.pick("⚙ Settings", "⚙ الإعدادات")
	var slider_texts: Dictionary = {
		"master": LANG.pick("Master Volume", "الصوت العام (Master)"),
		"bgm": LANG.pick("Music (BGM)", "الموسيقى (BGM)"),
		"sfx": LANG.pick("Sound Effects (SFX)", "المؤثرات (SFX)"),
		"voice": LANG.pick("Voice Lines", "الأصوات (Voice)"),
		"shake": LANG.pick("Screen Shake Intensity", "شدّة اهتزاز الشاشة"),
	}
	for sid: Variant in _slider_labels_by_id.keys():
		var lbl: Label = _slider_labels_by_id[sid] as Label
		if lbl != null:
			lbl.text = str(slider_texts.get(str(sid), ""))
	if _diff_lbl != null:
		_diff_lbl.text = LANG.pick("Difficulty Tier", "مستوى الصعوبة")
	for tidx: int in range(_diff_btns.size()):
		_diff_btns[tidx].text = DIFFICULTY.get_label(tidx)
	if _lang_lbl != null:
		_lang_lbl.text = LANG.pick("Language", "اللغة")
	if _lang_btn != null:
		_lang_btn.text = LANG.get_toggle_button_text()
	if _hint_lbl != null:
		_hint_lbl.text = LANG.pick("Saved automatically to your local profile.", "يُحفظ تلقائيًا مع ملف تقدمك المحلي.")
	if _close_btn != null:
		_close_btn.text = LANG.pick("✔ Close", "✔ إغلاق")


func _refresh_difficulty_buttons() -> void:
	var cur: int = DIFFICULTY.get_tier()
	for i: int in range(_diff_btns.size()):
		var b: Button = _diff_btns[i]
		b.modulate = Color("#00FFA3") if i == cur else Color(0.82, 0.88, 0.96, 0.72)


func _load_options() -> void:
	DIFFICULTY.apply_saved_at_boot()
	_refresh_difficulty_buttons()
	var data: Dictionary = SAVE_MGR.load_game_data()
	var raw: Variant = data.get(OPTIONS_KEY, {})
	if not (raw is Dictionary):
		return
	var saved: Dictionary = raw as Dictionary
	for id: String in _sliders.keys():
		if saved.has(id):
			var v: float = clampf(float(saved[id]), 0.0, 1.0)
			(_sliders[id] as HSlider).set_value_no_signal(v)
			(_value_labels[id] as Label).text = "%d%%" % int(v * 100.0)
			_apply_option(id, v)


## يطبّق الإعدادات المحفوظة عند بدء اللعبة (يُستدعى من القائمة الرئيسية عند الإقلاع).
static func apply_saved_at_boot() -> void:
	DIFFICULTY.apply_saved_at_boot()
	LANG.apply_saved_at_boot()
	var data: Dictionary = SAVE_MGR.load_game_data()
	var raw: Variant = data.get(OPTIONS_KEY, {})
	if not (raw is Dictionary):
		return
	var saved: Dictionary = raw as Dictionary
	var defaults: Dictionary = {"master": 1.0, "bgm": 0.8, "sfx": 0.9, "voice": 1.0, "shake": 1.0}
	for id: String in defaults.keys():
		var v: float = clampf(float(saved.get(id, defaults[id])), 0.0, 1.0)
		apply_option_static(id, v)


## نسخة ثابتة من _apply_option لتفادي المرجع الذاتي (تحذير GDScript للفئة الذاتية).
static func apply_option_static(option_id: String, value: float) -> void:
	var bus_idx: int = -1
	match option_id:
		"master":
			bus_idx = AudioServer.get_bus_index("Master")
		"bgm":
			bus_idx = AudioServer.get_bus_index("BGM")
		"sfx":
			bus_idx = AudioServer.get_bus_index("SFX")
		"voice":
			bus_idx = AudioServer.get_bus_index("Voice")
		"shake":
			Engine.set_meta("deus_screen_shake_scale", value)
		_:
			return
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(value, 0.0001)))
		AudioServer.set_bus_mute(bus_idx, value <= 0.001)
