class_name DeusUiKit
extends RefCounted

## أدوات واجهة موحّدة (Design Tokens + Arabic Text).
##
## المشكلة التي يحلّها:
## 1) Godot لا يحدد اتجاه النص تلقائيًا في `Label`؛ النص العربي يظهر بترتيب
##    حروف مقلوب/مفكك إذا كان الحرف اللاتيني "SYSTEM REBOOT" يسبقه.
##    الحل الصحيح في Godot 4 هو `Control.layout_direction` (LAYOUT_DIRECTION_RTL)
##    مع خط يدعم العربية.
## 2) الألوان كانت مكررة ~30 مرة بين ملفات HUD.
##
## استخدم: `DeusUiKit.style_label(lbl, 13, DeusUiKit.C_TEXT)`.

const FONT_PATH: String = "res://assets/fonts/NotoNaskhArabic-Variable.ttf"

## ألوان الهوية — مصدر واحد.
const C_ACCENT: Color = Color("#00D4FF")
const C_OK: Color = Color("#00FFA3")
const C_WARN: Color = Color("#F59E0B")
const C_DANGER: Color = Color("#EF4444")
const C_TEXT: Color = Color("#F8FAFC")
const C_TEXT_DIM: Color = Color("#94A3B8")
const C_PANEL_BG: Color = Color(0.04, 0.08, 0.16, 0.94)

## ألوان الهوية الموحّدة الدافئة (Warm Beige + Mint + Orange + Lavender + Sky Blue).
const L_BG: Color = Color("#F4EDE1")
const L_BG_GRID: Color = Color(0.58, 0.50, 0.40, 0.10)
const L_SURFACE: Color = Color("#FFFDF9")
const L_SURFACE_ALT: Color = Color("#FBF5EB")
const L_SURFACE_HOVER: Color = Color("#F3E9D8")
const L_BORDER: Color = Color("#E2D4BE")
const L_BORDER_STRONG: Color = Color("#C7B49A")
const L_TEXT: Color = Color("#2C241E")
const L_TEXT_MUTED: Color = Color("#615549")
const L_TEXT_SUBTLE: Color = Color("#8B7D6E")
const L_SKY: Color = Color("#5CC2F2")
const L_ACCENT: Color = Color("#39A7DF")
const L_MINT: Color = Color("#6EE0B8")
const L_OK: Color = Color("#2EB88B")
const L_ORANGE: Color = Color("#F48C36")
const L_WARN: Color = Color("#E67E22")
const L_DANGER: Color = Color("#DF5A42")
const L_LAVENDER: Color = Color("#A78BFA")
const L_PURPLE: Color = Color("#8566E8")
const L_SHADOW: Color = Color(0.30, 0.22, 0.13, 0.13)

static var _font: Font = null
static var _font_checked: bool = false


## خط واجهة عربيًا مُحمَّلًا مرة واحدة. null إن لم يوجد الملف.
static func arabic_font() -> Font:
	if _font_checked:
		return _font
	_font_checked = true
	if not ResourceLoader.exists(FONT_PATH):
		push_warning("DeusUiKit: Arabic font missing at %s — falling back to default." % FONT_PATH)
		return null
	_font = load(FONT_PATH) as Font
	return _font


## يطبّق الخط العربي + الحجم + اللون + اتجاه التخطيط على Label.
static func style_label(label: Label, font_size: int = 13, color: Color = C_TEXT, align_rtl: bool = true) -> void:
	if label == null:
		return
	var f: Font = arabic_font()
	if f != null:
		label.add_theme_font_override("font", f)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.layout_direction = Control.LAYOUT_DIRECTION_RTL if align_rtl else Control.LAYOUT_DIRECTION_LTR


## يطبّق الخط على زر (الأزرار تحتاج فقط الخط، الاتجاه يُدار داخليًا).
static func style_button(button: Button, font_size: int = 12) -> void:
	if button == null:
		return
	var f: Font = arabic_font()
	if f != null:
		button.add_theme_font_override("font", f)
	button.add_theme_font_size_override("font_size", font_size)


## يطبّق التوجيه على شجرة كاملة من عناصر التحكم (BFS غير متكرر).
static func apply_rtl_to_tree(node: Node) -> int:
	if node == null:
		return 0
	var count: int = 0
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Control:
			(cur as Control).layout_direction = Control.LAYOUT_DIRECTION_RTL
			count += 1
		for child: Node in cur.get_children():
			stack.append(child)
	return count


## هل النص يحتوي حروفًا عربية؟ (يفيد عند مزج نص لاتيني داخل جملة عربية)
static func contains_arabic(text: String) -> bool:
	for i: int in range(text.length()):
		var c: int = text.unicode_at(i)
		if (c >= 0x0600 and c <= 0x06FF) \
			or (c >= 0x0750 and c <= 0x077F) \
			or (c >= 0xFB50 and c <= 0xFDFF) \
			or (c >= 0xFE70 and c <= 0xFEFF):
			return true
	return false


# === أدوات الهوية الموحّدة الدافئة (Warm Beige + Mint + Orange + Lavender + Sky) ===

## يوائم أي لون نيون أو فصيل مع لوحة الهوية الموحّدة ذات الألوان الأربعة المتناسقة.
static func light_safe_accent(raw_color: Color) -> Color:
	if raw_color.s < 0.15:
		return L_ACCENT
	var h: float = raw_color.h
	if h >= 0.34 and h < 0.50:
		return L_OK
	if h >= 0.50 and h < 0.66:
		return L_ACCENT
	if h >= 0.66 and h < 0.86:
		return L_PURPLE
	if h >= 0.04 and h < 0.34:
		return L_WARN
	return L_DANGER


## طبقة تعتيم دافئة للخلفيات خلف النوافذ المنبثقة.
static func make_warm_scrim_style() -> StyleBoxFlat:
	var scrim := StyleBoxFlat.new()
	scrim.bg_color = Color(0.20, 0.16, 0.12, 0.44)
	scrim.set_border_width_all(0)
	scrim.set_corner_radius_all(0)
	scrim.content_margin_left = 24.0
	scrim.content_margin_right = 24.0
	scrim.content_margin_top = 20.0
	scrim.content_margin_bottom = 20.0
	return scrim


## خط فاصل دافئ متناسق مع البيج الرملي.
static func make_warm_separator() -> HSeparator:
	var sep := HSeparator.new()
	var line_st := StyleBoxLine.new()
	line_st.color = L_BORDER
	line_st.thickness = 1
	sep.add_theme_stylebox_override("separator", line_st)
	return sep


## بطاقة عاجية دافئة مرتفعة بظل ناعم وشريط لون علوي اختياري.
static func make_frost_card_style(
	accent: Color = L_BORDER,
	radius: int = 16,
	top_accent: bool = false,
	pad_h: float = 18.0,
	pad_v: float = 16.0
) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = L_SURFACE
	st.border_color = accent.lerp(L_BORDER, 0.25) if top_accent else L_BORDER
	st.border_width_left = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_width_top = 4 if top_accent else 1
	st.set_corner_radius_all(radius)
	st.shadow_color = L_SHADOW
	st.shadow_size = 14
	st.shadow_offset = Vector2(0.0, 5.0)
	st.content_margin_left = pad_h
	st.content_margin_right = pad_h
	st.content_margin_top = pad_v
	st.content_margin_bottom = pad_v
	return st


## بطاقة فرعية كريمية دافئة داخل الكرت الرئيسي.
static func make_frost_subcard_style(
	accent: Color = L_BORDER,
	radius: int = 12,
	pad_h: float = 12.0,
	pad_v: float = 10.0
) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = L_SURFACE_ALT
	st.border_color = accent.lerp(L_BORDER, 0.50)
	st.set_border_width_all(1)
	st.set_corner_radius_all(radius)
	st.shadow_color = Color(0.30, 0.22, 0.13, 0.08)
	st.shadow_size = 6
	st.shadow_offset = Vector2(0.0, 2.0)
	st.content_margin_left = pad_h
	st.content_margin_right = pad_h
	st.content_margin_top = pad_v
	st.content_margin_bottom = pad_v
	return st


## شارة دائرية (Pill Badge) ملونة بوضوح على الخلفية البيج الدافئة.
static func make_frost_badge(
	text: String,
	accent: Color,
	font_size: int = 11,
	align_rtl: bool = true
) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var bst := StyleBoxFlat.new()
	bst.bg_color = Color(accent.r, accent.g, accent.b, 0.14)
	bst.border_color = Color(accent.r, accent.g, accent.b, 0.38)
	bst.set_border_width_all(1)
	bst.set_corner_radius_all(999)
	bst.content_margin_left = 10.0
	bst.content_margin_right = 10.0
	bst.content_margin_top = 3.0
	bst.content_margin_bottom = 3.0
	badge.add_theme_stylebox_override("panel", bst)
	var lbl := Label.new()
	lbl.text = text
	style_label(lbl, font_size, accent, align_rtl)
	badge.add_child(lbl)
	return badge


## ينسّق زرًا بنمط الهوية الدافئة الموحّدة (أساسي ملوّن أو ثانوي عاجي أنيق).
static func style_frost_button(
	btn: Button,
	font_size: int = 12,
	primary: bool = false,
	accent: Color = L_ACCENT,
	radius: int = 10
) -> void:
	if btn == null:
		return
	style_button(btn, font_size)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var normal := StyleBoxFlat.new()
	var hover := StyleBoxFlat.new()
	var pressed := StyleBoxFlat.new()
	var disabled := StyleBoxFlat.new()

	normal.set_corner_radius_all(radius)
	hover.set_corner_radius_all(radius)
	pressed.set_corner_radius_all(radius)
	disabled.set_corner_radius_all(radius)

	for sb: StyleBoxFlat in [normal, hover, pressed, disabled]:
		sb.content_margin_left = 14.0
		sb.content_margin_right = 14.0
		sb.content_margin_top = 7.0
		sb.content_margin_bottom = 7.0

	if primary:
		normal.bg_color = accent
		normal.border_color = accent.darkened(0.08)
		normal.set_border_width_all(1)
		normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.28)
		normal.shadow_size = 8
		normal.shadow_offset = Vector2(0.0, 3.0)

		hover.bg_color = accent.darkened(0.10)
		hover.border_color = accent.darkened(0.18)
		hover.set_border_width_all(1)
		hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.34)
		hover.shadow_size = 10
		hover.shadow_offset = Vector2(0.0, 4.0)

		pressed.bg_color = accent.darkened(0.20)
		pressed.border_color = accent.darkened(0.26)
		pressed.set_border_width_all(1)

		disabled.bg_color = Color("#DDD2C0")
		disabled.border_color = Color("#DDD2C0")
		disabled.set_border_width_all(1)

		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", Color.WHITE)
		btn.add_theme_color_override("font_focus_color", Color.WHITE)
		btn.add_theme_color_override("font_disabled_color", Color("#8B7D6E"))
	else:
		normal.bg_color = L_SURFACE
		normal.border_color = L_BORDER
		normal.set_border_width_all(1)
		normal.shadow_color = Color(0.30, 0.22, 0.13, 0.07)
		normal.shadow_size = 4
		normal.shadow_offset = Vector2(0.0, 2.0)

		hover.bg_color = L_SURFACE_HOVER
		hover.border_color = accent
		hover.set_border_width_all(1)
		hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.16)
		hover.shadow_size = 6
		hover.shadow_offset = Vector2(0.0, 2.0)

		pressed.bg_color = Color(accent.r, accent.g, accent.b, 0.16)
		pressed.border_color = accent.darkened(0.08)
		pressed.set_border_width_all(1)

		disabled.bg_color = Color("#F5EFE4")
		disabled.border_color = Color("#E5DAC8")
		disabled.set_border_width_all(1)

		btn.add_theme_color_override("font_color", L_TEXT)
		btn.add_theme_color_override("font_hover_color", accent)
		btn.add_theme_color_override("font_pressed_color", accent.darkened(0.12))
		btn.add_theme_color_override("font_focus_color", L_TEXT)
		btn.add_theme_color_override("font_disabled_color", Color("#A89B8B"))

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", hover)


## ينسّق قائمة OptionButton المنسدلة (بما فيها PopupMenu) بنمط الهوية الدافئة.
static func style_frost_option_button(
	opt: OptionButton,
	font_size: int = 12,
	accent: Color = L_ACCENT
) -> void:
	if opt == null:
		return
	var f: Font = arabic_font()
	if f != null:
		opt.add_theme_font_override("font", f)
	opt.add_theme_font_size_override("font_size", font_size)
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#FBF6EE")
	normal.border_color = L_BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = L_SURFACE_HOVER
	hover.border_color = accent

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(accent.r, accent.g, accent.b, 0.14)
	pressed.border_color = accent

	opt.add_theme_stylebox_override("normal", normal)
	opt.add_theme_stylebox_override("hover", hover)
	opt.add_theme_stylebox_override("pressed", pressed)
	opt.add_theme_stylebox_override("focus", hover)
	opt.add_theme_color_override("font_color", L_TEXT)
	opt.add_theme_color_override("font_hover_color", accent)
	opt.add_theme_color_override("font_pressed_color", accent.darkened(0.1))
	opt.add_theme_color_override("font_focus_color", L_TEXT)

	var popup: PopupMenu = opt.get_popup()
	if popup != null:
		var pop_panel := StyleBoxFlat.new()
		pop_panel.bg_color = L_SURFACE
		pop_panel.border_color = L_BORDER
		pop_panel.set_border_width_all(1)
		pop_panel.set_corner_radius_all(10)
		pop_panel.shadow_color = L_SHADOW
		pop_panel.shadow_size = 10
		pop_panel.shadow_offset = Vector2(0.0, 4.0)
		pop_panel.content_margin_left = 6.0
		pop_panel.content_margin_right = 6.0
		pop_panel.content_margin_top = 6.0
		pop_panel.content_margin_bottom = 6.0
		var pop_hover := StyleBoxFlat.new()
		pop_hover.bg_color = Color(accent.r, accent.g, accent.b, 0.15)
		pop_hover.set_corner_radius_all(7)
		popup.add_theme_stylebox_override("panel", pop_panel)
		popup.add_theme_stylebox_override("hover", pop_hover)
		popup.add_theme_color_override("font_color", L_TEXT)
		popup.add_theme_color_override("font_hover_color", accent)
		if f != null:
			popup.add_theme_font_override("font", f)
		popup.add_theme_font_size_override("font_size", font_size)


## ينسّق شريط التقدم بنمط الهوية الدافئة.
static func style_frost_progress_bar(bar: ProgressBar, accent: Color = L_ACCENT) -> void:
	if bar == null:
		return
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#EAE0D0")
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = accent
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


## ينسّق منزلق الصوت/القيم بنمط الهوية الدافئة.
static func style_frost_slider(slider: HSlider, accent: Color = L_ACCENT) -> void:
	if slider == null:
		return
	var rail := StyleBoxFlat.new()
	rail.bg_color = Color("#EAE0D0")
	rail.set_corner_radius_all(4)
	rail.content_margin_top = 4.0
	rail.content_margin_bottom = 4.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = accent
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 4.0
	fill.content_margin_bottom = 4.0
	var fill_hi := fill.duplicate() as StyleBoxFlat
	fill_hi.bg_color = accent.lightened(0.08)
	slider.add_theme_stylebox_override("slider", rail)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
