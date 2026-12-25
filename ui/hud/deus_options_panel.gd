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
const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")

const OPTIONS_KEY: String = "options"

## الشكل المحفوظ: {"master": 1.0, "bgm": 0.8, "sfx": 0.9, "voice": 1.0, "shake": 1.0,
## "graphics_quality": 1, "display_mode": 0, "camera_pan_mult": 1.0, "camera_zoom_mult": 1.0,
## "touch_controls_mode": "auto", "ui_scale": 0.0}
var _sliders: Dictionary = {} # option_id -> HSlider
var _value_labels: Dictionary = {} # option_id -> Label
var _slider_labels_by_id: Dictionary = {} # option_id -> Label
var _diff_btns: Array[Button] = []
var _gfx_btns: Array[Button] = []
var _display_btns: Array[Button] = []
var _touch_btns: Array[Button] = []
var _disp_row: HBoxContainer = null
var _ui_scale_slider: HSlider = null
var _ui_scale_val_lbl: Label = null
var _ui_scale_lbl: Label = null
var _ui_scale_auto_btn: Button = null
var _touch_lbl: Label = null
var _inner_vbox: VBoxContainer = null
var _scroll_box: ScrollContainer = null
var _graphics_quality: int = 1
var _display_mode: int = 0
var _touch_controls_mode: String = "auto"
var _ui_scale_override: float = 0.0
var _title_lbl: Label = null
var _diff_lbl: Label = null
var _gfx_lbl: Label = null
var _display_lbl: Label = null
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
	_apply_responsive_size()
	_apply_language_texts()
	visible = true


func _apply_responsive_size() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vs: Vector2 = vp.get_visible_rect().size
	var w: float = minf(560.0, maxf(300.0, vs.x - 56.0))
	var h: float = minf(410.0, maxf(210.0, vs.y - 190.0))
	if _inner_vbox != null:
		_inner_vbox.custom_minimum_size = Vector2(w, 0.0)
	if _scroll_box != null:
		_scroll_box.custom_minimum_size = Vector2(w, h)


func close_panel() -> void:
	visible = false


func _build_panel() -> void:
	add_theme_stylebox_override("panel", DeusUiKit.make_warm_scrim_style())

	# حاوية متمركزة تحصر اللوحة في منتصف الشاشة
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var outer := VBoxContainer.new()
	outer.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(outer)

	var inner := PanelContainer.new()
	inner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var inner_style: StyleBoxFlat = DeusUiKit.make_frost_card_style(DeusUiKit.L_ACCENT, 18, true, 28.0, 22.0)
	inner_style.shadow_size = 24
	inner_style.shadow_color = Color(0.28, 0.20, 0.12, 0.24)
	inner.add_theme_stylebox_override("panel", inner_style)
	outer.add_child(inner)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(560.0, 0.0)
	_inner_vbox = v
	inner.add_child(v)

	_title_lbl = Label.new()
	_title_lbl.text = "⚙ الإعدادات"
	DeusUiKit.style_label(_title_lbl, 22, DeusUiKit.L_TEXT)
	v.add_child(_title_lbl)
	v.add_child(_make_separator())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560.0, 410.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_box = scroll
	v.add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	scroll.add_child(body)

	_add_slider(body, "master", "الصوت العام (Master)", 1.0)
	_add_slider(body, "bgm", "الموسيقى (BGM)", 0.8)
	_add_slider(body, "sfx", "المؤثرات (SFX)", 0.9)
	_add_slider(body, "voice", "الأصوات (Voice)", 1.0)
	_add_slider(body, "shake", "شدّة اهتزاز الشاشة", 1.0)

	body.add_child(_make_separator())

	_add_slider(body, "camera_pan_mult", "سرعة الكاميرا", 1.0, 0.5, 2.0, 0.1)
	_add_slider(body, "camera_zoom_mult", "سرعة التقريب (Zoom)", 1.0, 0.5, 2.0, 0.1)

	var gfx_row := HBoxContainer.new()
	gfx_row.name = "GraphicsQualityRow"
	gfx_row.add_theme_constant_override("separation", 8)
	_gfx_lbl = Label.new()
	_gfx_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	DeusUiKit.style_label(_gfx_lbl, 13, DeusUiKit.L_TEXT)
	gfx_row.add_child(_gfx_lbl)
	_gfx_btns.clear()
	for gi: int in range(3):
		var g_btn := Button.new()
		g_btn.name = "GraphicsBtn_%d" % gi
		g_btn.focus_mode = Control.FOCUS_NONE
		g_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_g: int = gi
		g_btn.pressed.connect(func() -> void:
			_graphics_quality = cap_g
			_apply_graphics_quality(cap_g)
			_refresh_graphics_buttons()
			_save_options()
		)
		gfx_row.add_child(g_btn)
		_gfx_btns.append(g_btn)
	body.add_child(gfx_row)
	_refresh_graphics_buttons()

	var disp_row := HBoxContainer.new()
	disp_row.name = "DisplayModeRow"
	disp_row.visible = not PLATFORM.is_mobile()
	disp_row.add_theme_constant_override("separation", 8)
	_disp_row = disp_row
	_display_lbl = Label.new()
	_display_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	DeusUiKit.style_label(_display_lbl, 13, DeusUiKit.L_TEXT)
	disp_row.add_child(_display_lbl)
	_display_btns.clear()
	for di: int in range(2):
		var dm_btn := Button.new()
		dm_btn.name = "DisplayBtn_%d" % di
		dm_btn.focus_mode = Control.FOCUS_NONE
		dm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_d: int = di
		dm_btn.pressed.connect(func() -> void:
			_display_mode = cap_d
			_apply_display_mode(cap_d)
			_refresh_display_buttons()
			_save_options()
		)
		disp_row.add_child(dm_btn)
		_display_btns.append(dm_btn)
	body.add_child(disp_row)
	_refresh_display_buttons()

	var touch_row := HBoxContainer.new()
	touch_row.name = "TouchControlsModeRow"
	touch_row.add_theme_constant_override("separation", 8)
	_touch_lbl = Label.new()
	_touch_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	DeusUiKit.style_label(_touch_lbl, 13, DeusUiKit.L_TEXT)
	touch_row.add_child(_touch_lbl)
	_touch_btns.clear()
	var touch_modes: Array[String] = ["auto", "always", "hidden"]
	for ti: int in range(touch_modes.size()):
		var t_btn := Button.new()
		t_btn.name = "TouchModeBtn_%s" % touch_modes[ti]
		t_btn.focus_mode = Control.FOCUS_NONE
		t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_mode: String = touch_modes[ti]
		t_btn.pressed.connect(func() -> void:
			_touch_controls_mode = cap_mode
			_apply_touch_controls_mode(cap_mode)
			_refresh_touch_buttons()
			_save_options()
		)
		touch_row.add_child(t_btn)
		_touch_btns.append(t_btn)
	body.add_child(touch_row)
	_refresh_touch_buttons()

	var scale_row := HBoxContainer.new()
	scale_row.name = "UiScaleRow"
	scale_row.add_theme_constant_override("separation", 8)
	_ui_scale_lbl = Label.new()
	_ui_scale_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	DeusUiKit.style_label(_ui_scale_lbl, 13, DeusUiKit.L_TEXT)
	scale_row.add_child(_ui_scale_lbl)
	_ui_scale_slider = HSlider.new()
	_ui_scale_slider.name = "Slider_ui_scale"
	_ui_scale_slider.min_value = 0.90
	_ui_scale_slider.max_value = 1.40
	_ui_scale_slider.step = 0.05
	_ui_scale_slider.value = 1.0
	_ui_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ui_scale_slider.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_frost_slider(_ui_scale_slider, DeusUiKit.L_OK)
	scale_row.add_child(_ui_scale_slider)
	_ui_scale_val_lbl = Label.new()
	_ui_scale_val_lbl.custom_minimum_size = Vector2(54.0, 0.0)
	_ui_scale_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DeusUiKit.style_label(_ui_scale_val_lbl, 12, DeusUiKit.L_OK, false)
	scale_row.add_child(_ui_scale_val_lbl)
	_ui_scale_auto_btn = Button.new()
	_ui_scale_auto_btn.name = "UiScaleAutoButton"
	_ui_scale_auto_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_frost_button(_ui_scale_auto_btn, 11, false, DeusUiKit.L_OK, 8)
	_ui_scale_auto_btn.pressed.connect(func() -> void:
		_ui_scale_override = 0.0
		_apply_ui_scale_override(0.0)
		_refresh_ui_scale_label()
		_save_options()
	)
	scale_row.add_child(_ui_scale_auto_btn)
	_ui_scale_slider.value_changed.connect(func(new_v: float) -> void:
		_ui_scale_override = clampf(new_v, 0.90, 1.40)
		_apply_ui_scale_override(_ui_scale_override)
		_refresh_ui_scale_label()
		_save_options()
	)
	body.add_child(scale_row)
	_refresh_ui_scale_label()

	body.add_child(_make_separator())

	var diff_row := HBoxContainer.new()
	diff_row.name = "DifficultyRow"
	diff_row.add_theme_constant_override("separation", 8)
	_diff_lbl = Label.new()
	_diff_lbl.text = "مستوى الصعوبة"
	_diff_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	DeusUiKit.style_label(_diff_lbl, 13, DeusUiKit.L_TEXT)
	diff_row.add_child(_diff_lbl)
	_diff_btns.clear()
	for tidx: int in range(DIFFICULTY.TIERS.size()):
		var d_btn := Button.new()
		d_btn.name = "DifficultyBtn_%d" % tidx
		d_btn.text = DIFFICULTY.get_label(tidx)
		d_btn.focus_mode = Control.FOCUS_NONE
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeusUiKit.style_frost_button(d_btn, 11, false, DeusUiKit.L_ACCENT, 8)
		var captured_idx: int = tidx
		d_btn.pressed.connect(func() -> void:
			DIFFICULTY.set_tier(captured_idx, true)
			_refresh_difficulty_buttons()
		)
		diff_row.add_child(d_btn)
		_diff_btns.append(d_btn)
	body.add_child(diff_row)
	_refresh_difficulty_buttons()

	var lang_row := HBoxContainer.new()
	lang_row.name = "LanguageRow"
	lang_row.add_theme_constant_override("separation", 8)
	_lang_lbl = Label.new()
	_lang_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	DeusUiKit.style_label(_lang_lbl, 13, DeusUiKit.L_TEXT)
	lang_row.add_child(_lang_lbl)
	_lang_btn = Button.new()
	_lang_btn.name = "OptionsLanguageButton"
	_lang_btn.focus_mode = Control.FOCUS_NONE
	_lang_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_frost_button(_lang_btn, 12, false, DeusUiKit.L_WARN, 10)
	_lang_btn.pressed.connect(func() -> void:
		LANG.toggle_lang(true)
		_apply_language_texts()
	)
	lang_row.add_child(_lang_btn)
	body.add_child(lang_row)

	v.add_child(_make_separator())

	_hint_lbl = Label.new()
	_hint_lbl.text = "يُحفظ تلقائيًا مع ملف تقدمك المحلي."
	DeusUiKit.style_label(_hint_lbl, 11, DeusUiKit.L_TEXT_SUBTLE)
	v.add_child(_hint_lbl)

	_close_btn = Button.new()
	_close_btn.text = "✔ إغلاق"
	_close_btn.custom_minimum_size = Vector2(0.0, 40.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_frost_button(_close_btn, 14, true, DeusUiKit.L_OK, 10)
	_close_btn.pressed.connect(close_panel)
	v.add_child(_close_btn)
	_apply_language_texts()


func _make_separator() -> HSeparator:
	var sep := HSeparator.new()
	var line_st := StyleBoxLine.new()
	line_st.color = DeusUiKit.L_BORDER
	line_st.thickness = 1
	sep.add_theme_stylebox_override("separator", line_st)
	return sep


func _add_slider(
	parent: VBoxContainer,
	option_id: String,
	label_text: String,
	default_val: float,
	min_val: float = 0.0,
	max_val: float = 1.0,
	step_val: float = 0.05
) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(210.0, 0.0)
	DeusUiKit.style_label(lbl, 13, DeusUiKit.L_TEXT)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.name = "Slider_" + option_id
	slider.min_value = min_val
	slider.max_value = max_val
	slider.step = step_val
	slider.value = default_val
	slider.custom_minimum_size = Vector2(200.0, 20.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_frost_slider(slider, DeusUiKit.L_ACCENT)
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.text = "%d%%" % int(round(default_val * 100.0))
	val_lbl.custom_minimum_size = Vector2(54.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DeusUiKit.style_label(val_lbl, 12, DeusUiKit.L_ACCENT, false)
	val_lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_child(val_lbl)

	slider.value_changed.connect(func(new_val: float) -> void:
		val_lbl.text = "%d%%" % int(round(new_val * 100.0))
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
		"camera_pan_mult":
			Engine.set_meta("deus_camera_pan_mult", clampf(value, 0.5, 2.0))
		"camera_zoom_mult":
			Engine.set_meta("deus_camera_zoom_mult", clampf(value, 0.5, 2.0))
		_:
			return
	if bus_idx >= 0:
		# خطي → ديسيبل (0 = صامت)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(value, 0.0001)))
		AudioServer.set_bus_mute(bus_idx, value <= 0.001)


func _apply_graphics_quality(tier: int) -> void:
	var t: int = clampi(tier, 0, 2)
	Engine.set_meta("deus_graphics_quality", t)
	var fx_mults: Array[float] = [0.65, 1.0, 1.35]
	Engine.set_meta("deus_fx_quality_mult", fx_mults[t])
	if (
		not DisplayServer.get_name().to_lower().contains("headless")
		and RenderingServer.get_current_rendering_method() != "gl_compatibility"
		and is_inside_tree()
	):
		var vp: Viewport = get_viewport()
		if vp != null:
			match t:
				0:
					vp.msaa_2d = Viewport.MSAA_DISABLED
				1:
					vp.msaa_2d = Viewport.MSAA_2X
				_:
					vp.msaa_2d = Viewport.MSAA_4X


func _apply_display_mode(mode: int) -> void:
	var m: int = clampi(mode, 0, 1)
	Engine.set_meta("deus_display_mode", m)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if m == 1 else DisplayServer.WINDOW_MODE_WINDOWED
		)


## قراءة قيمة اهتزاز الشاشة من أي نظام (دالة ثابتة للراحة).
static func get_screen_shake_scale() -> float:
	if Engine.has_meta("deus_screen_shake_scale"):
		return float(Engine.get_meta("deus_screen_shake_scale"))
	return 1.0


static func get_graphics_quality() -> int:
	return clampi(int(Engine.get_meta("deus_graphics_quality", 1)), 0, 2)


static func get_camera_pan_mult() -> float:
	return clampf(float(Engine.get_meta("deus_camera_pan_mult", 1.0)), 0.5, 2.0)


static func get_camera_zoom_mult() -> float:
	return clampf(float(Engine.get_meta("deus_camera_zoom_mult", 1.0)), 0.5, 2.0)


# === الحفظ والتحميل ===

func _collect_current() -> Dictionary:
	var out: Dictionary = {}
	for id: String in _sliders.keys():
		out[id] = float((_sliders[id] as HSlider).value)
	out["graphics_quality"] = _graphics_quality
	out["display_mode"] = _display_mode
	out["touch_controls_mode"] = _touch_controls_mode
	out["ui_scale"] = _ui_scale_override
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
		"camera_pan_mult": LANG.pick("Camera Pan Speed", "سرعة الكاميرا"),
		"camera_zoom_mult": LANG.pick("Camera Zoom Speed", "سرعة التقريب (Zoom)"),
	}
	for sid: Variant in _slider_labels_by_id.keys():
		var lbl: Label = _slider_labels_by_id[sid] as Label
		if lbl != null:
			lbl.text = str(slider_texts.get(str(sid), ""))
	if _gfx_lbl != null:
		_gfx_lbl.text = LANG.pick("Graphics Quality", "جودة الرسومات")
	_refresh_graphics_buttons()
	if _display_lbl != null:
		_display_lbl.text = LANG.pick("Display Mode", "وضع الشاشة")
	_refresh_display_buttons()
	if _touch_lbl != null:
		_touch_lbl.text = LANG.pick("Touch Controls", "أزرار اللمس")
	_refresh_touch_buttons()
	if _ui_scale_lbl != null:
		_ui_scale_lbl.text = LANG.pick("UI Scale", "حجم الواجهة")
	if _ui_scale_auto_btn != null:
		_ui_scale_auto_btn.text = LANG.pick("Auto", "تلقائي")
	_refresh_ui_scale_label()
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


func _refresh_graphics_buttons() -> void:
	var labels: Array[String] = [
		LANG.pick("Low", "منخفضة"),
		LANG.pick("Medium", "متوسطة"),
		LANG.pick("High", "عالية"),
	]
	for i: int in range(_gfx_btns.size()):
		var b: Button = _gfx_btns[i]
		b.text = labels[i]
		DeusUiKit.style_frost_button(b, 11, i == _graphics_quality, DeusUiKit.L_WARN, 8)


func _refresh_display_buttons() -> void:
	var labels: Array[String] = [
		LANG.pick("Windowed", "نافذة"),
		LANG.pick("Fullscreen", "ملء الشاشة"),
	]
	for i: int in range(_display_btns.size()):
		var b: Button = _display_btns[i]
		b.text = labels[i]
		DeusUiKit.style_frost_button(b, 11, i == _display_mode, DeusUiKit.L_ACCENT, 8)


func _refresh_touch_buttons() -> void:
	var mode_keys: Array[String] = ["auto", "always", "hidden"]
	var labels: Array[String] = [
		LANG.pick("Auto", "تلقائي"),
		LANG.pick("On", "مفعّل"),
		LANG.pick("Off", "مخفي"),
	]
	for i: int in range(_touch_btns.size()):
		var b: Button = _touch_btns[i]
		b.text = labels[i]
		DeusUiKit.style_frost_button(b, 11, mode_keys[i] == _touch_controls_mode, DeusUiKit.L_ACCENT, 8)


func _refresh_ui_scale_label() -> void:
	if _ui_scale_val_lbl != null:
		if _ui_scale_override <= 0.01:
			_ui_scale_val_lbl.text = LANG.pick("Auto", "تلقائي")
		else:
			_ui_scale_val_lbl.text = "%d%%" % int(round(_ui_scale_override * 100.0))
	if _ui_scale_slider != null:
		var shown: float = _ui_scale_override if _ui_scale_override > 0.01 else PLATFORM.get_effective_ui_scale()
		_ui_scale_slider.set_value_no_signal(clampf(shown, 0.90, 1.40))


func _apply_touch_controls_mode(mode: String) -> void:
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub != null and hub.has_method("set_touch_controls_mode"):
		hub.call("set_touch_controls_mode", mode)
	else:
		PLATFORM.set_touch_controls_mode(mode)


func _apply_ui_scale_override(scale_val: float) -> void:
	Engine.set_meta(PLATFORM.UI_SCALE_META, 0.0 if scale_val <= 0.01 else clampf(scale_val, 0.90, 1.40))
	PLATFORM.apply_window_ui_scale(get_tree())


func _refresh_difficulty_buttons() -> void:
	var cur: int = DIFFICULTY.get_tier()
	for i: int in range(_diff_btns.size()):
		var b: Button = _diff_btns[i]
		b.modulate = Color.WHITE
		DeusUiKit.style_frost_button(b, 11, i == cur, DeusUiKit.L_PURPLE, 8)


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
			var sl: HSlider = _sliders[id] as HSlider
			var v: float = clampf(float(saved[id]), sl.min_value, sl.max_value)
			sl.set_value_no_signal(v)
			(_value_labels[id] as Label).text = "%d%%" % int(round(v * 100.0))
			_apply_option(id, v)
	var default_gfx: int = 0 if PLATFORM.is_mobile() else 1
	_graphics_quality = clampi(int(saved.get("graphics_quality", default_gfx)), 0, 2)
	_display_mode = clampi(int(saved.get("display_mode", 0)), 0, 1)
	_touch_controls_mode = PLATFORM.set_touch_controls_mode(str(saved.get("touch_controls_mode", "auto")))
	var saved_scale: float = float(saved.get("ui_scale", 0.0))
	_ui_scale_override = 0.0 if saved_scale <= 0.01 else clampf(saved_scale, 0.90, 1.40)
	_apply_graphics_quality(_graphics_quality)
	_apply_touch_controls_mode(_touch_controls_mode)
	_apply_ui_scale_override(_ui_scale_override)
	_refresh_graphics_buttons()
	_refresh_display_buttons()
	_refresh_touch_buttons()
	_refresh_ui_scale_label()


## يطبّق الإعدادات المحفوظة عند بدء اللعبة (يُستدعى من القائمة الرئيسية عند الإقلاع).
static func apply_saved_at_boot() -> void:
	DIFFICULTY.apply_saved_at_boot()
	LANG.apply_saved_at_boot()
	var data: Dictionary = SAVE_MGR.load_game_data()
	var raw: Variant = data.get(OPTIONS_KEY, {})
	if not (raw is Dictionary):
		return
	var saved: Dictionary = raw as Dictionary
	var defaults: Dictionary = {
		"master": 1.0,
		"bgm": 0.8,
		"sfx": 0.9,
		"voice": 1.0,
		"shake": 1.0,
		"camera_pan_mult": 1.0,
		"camera_zoom_mult": 1.0,
	}
	for id: String in defaults.keys():
		var v: float = float(saved.get(id, defaults[id]))
		if id == "camera_pan_mult" or id == "camera_zoom_mult":
			v = clampf(v, 0.5, 2.0)
		else:
			v = clampf(v, 0.0, 1.0)
		apply_option_static(id, v)
	var default_gfx_boot: int = 0 if PLATFORM.is_mobile() else 1
	Engine.set_meta("deus_graphics_quality", clampi(int(saved.get("graphics_quality", default_gfx_boot)), 0, 2))
	Engine.set_meta("deus_display_mode", clampi(int(saved.get("display_mode", 0)), 0, 1))
	PLATFORM.set_touch_controls_mode(str(saved.get("touch_controls_mode", "auto")))
	var boot_scale: float = float(saved.get("ui_scale", 0.0))
	Engine.set_meta(PLATFORM.UI_SCALE_META, 0.0 if boot_scale <= 0.01 else clampf(boot_scale, 0.90, 1.40))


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
		"camera_pan_mult":
			Engine.set_meta("deus_camera_pan_mult", clampf(value, 0.5, 2.0))
		"camera_zoom_mult":
			Engine.set_meta("deus_camera_zoom_mult", clampf(value, 0.5, 2.0))
		_:
			return
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(value, 0.0001)))
		AudioServer.set_bus_mute(bus_idx, value <= 0.001)
