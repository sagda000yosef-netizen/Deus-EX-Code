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
