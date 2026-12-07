class_name RTSClassicHUDFrame
extends Control

## إطار 1998 الكلاسيكي المعدني-البرونزي لحواف الشاشة والقوائم المنسدلة والخريطة المصغّرة.
## يحافظ بالكامل على مبدأ الطي الافتراضي (visible = false) لكل اللوحات والأيقونات المنسدلة.

@export var accent_color: Color = Color("#C8A45D")
@export var frame_thickness: float = 6.0

const C_BRASS := Color("#C8A45D")
const C_BRASS_HI := Color("#EAD096")
const C_STEEL_DARK := Color("#161B22")
const C_STEEL_MID := Color("#222A35")
const C_STEEL_HI := Color("#303B4A")
const C_IRON_EDGE := Color("#090C10")
const C_TEXT_WARM := Color("#F5EBD6")


func _ready() -> void:
	name = "ClassicRTSOuterFrame"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	if size.x < 32.0 or size.y < 32.0:
		return

	var w: float = size.x
	var h: float = size.y
	var t: float = frame_thickness
	var top_t: float = 4.0
	var brass_trim: Color = C_BRASS.lerp(accent_color, 0.25)
	var brass_shadow: Color = C_BRASS.darkened(0.45)

	# أشرطة الفولاذ الداكن على الحواف الأربع
	draw_rect(Rect2(0.0, 0.0, w, top_t), C_STEEL_DARK, true)
	draw_rect(Rect2(0.0, h - t, w, t), C_STEEL_DARK, true)
	draw_rect(Rect2(0.0, top_t, t, h - top_t - t), C_STEEL_DARK, true)
	draw_rect(Rect2(w - t, top_t, t, h - top_t - t), C_STEEL_DARK, true)

	# حدود الحديد الخارجية (2px)
	draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), C_IRON_EDGE, false, 2.0)

	# خطوط الحواف البرونزية البارزة من الداخل
	draw_line(Vector2(t, top_t), Vector2(w - t, top_t), brass_trim, 1.5)
	draw_line(Vector2(t, top_t), Vector2(t, h - t), brass_trim, 1.5)
	draw_line(Vector2(t, h - t), Vector2(w - t, h - t), brass_shadow, 1.5)
	draw_line(Vector2(w - t, top_t), Vector2(w - t, h - t), brass_shadow, 1.5)

	# حوامل الزوايا المدرّعة على شكل حرف L مع مسامير برونزية ونبضة فصيل
	var arm_len: float = 22.0
	var arm_w: float = 8.0
	_draw_corner_bracket(Vector2(0.0, 0.0), Vector2(1.0, 1.0), arm_len, arm_w, brass_trim, brass_shadow)
	_draw_corner_bracket(Vector2(w, 0.0), Vector2(-1.0, 1.0), arm_len, arm_w, brass_trim, brass_shadow)
	_draw_corner_bracket(Vector2(0.0, h), Vector2(1.0, -1.0), arm_len, arm_w, brass_trim, brass_shadow)
	_draw_corner_bracket(Vector2(w, h), Vector2(-1.0, -1.0), arm_len, arm_w, brass_trim, brass_shadow)


func _draw_corner_bracket(corner: Vector2, dir: Vector2, arm_len: float, arm_w: float, trim_col: Color, shadow_col: Color) -> void:
	var h_rect := Rect2(
		corner.x if dir.x > 0.0 else corner.x - arm_len,
		corner.y if dir.y > 0.0 else corner.y - arm_w,
		arm_len,
		arm_w
	)
	var v_rect := Rect2(
		corner.x if dir.x > 0.0 else corner.x - arm_w,
		corner.y if dir.y > 0.0 else corner.y - arm_len,
		arm_w,
		arm_len
	)
	draw_rect(h_rect, C_STEEL_MID, true)
	draw_rect(v_rect, C_STEEL_MID, true)
	draw_rect(h_rect, trim_col, false, 1.2)
	draw_rect(v_rect, shadow_col, false, 1.2)

	# مسمار برونزي في الزاوية + نقطة فصيل
	var rivet_pos := Vector2(corner.x + dir.x * (arm_w * 0.55), corner.y + dir.y * (arm_w * 0.55))
	draw_circle(rivet_pos, 2.6, C_IRON_EDGE)
	draw_circle(rivet_pos, 2.0, C_BRASS_HI)

	var pip_pos := Vector2(corner.x + dir.x * (arm_len - 4.0), corner.y + dir.y * (arm_w * 0.5))
	draw_circle(pip_pos, 1.8, accent_color)


static func mount_outer_frame(hud_root: Control, accent: Color = Color("#C8A45D")) -> Control:
	if hud_root == null:
		return null
	var existing: Control = hud_root.get_node_or_null("ClassicRTSOuterFrame") as Control
	if existing != null:
		return existing
	var frame_script: GDScript = load("res://ui/hud/rts_classic_hud_frame.gd") as GDScript
	if frame_script == null:
		return null
	var frame := frame_script.new() as Control
	frame.set("accent_color", accent)
	hud_root.add_child(frame)
	hud_root.move_child(frame, 0)
	return frame


static func make_classic_panel_style(accent: Color = Color("#C8A45D"), bg_alpha: float = 0.92, is_minimap: bool = false) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	var a: float = clampf(bg_alpha, 0.80, 0.98)
	var base_bg := Color(0.08, 0.10, 0.13, a)
	var tint_bg := Color(accent.r, accent.g, accent.b, a)
	st.bg_color = base_bg.lerp(tint_bg, 0.08)
	st.border_color = C_BRASS.lerp(accent, 0.28)
	st.set_corner_radius_all(2)
	if is_minimap:
		st.border_width_left = 3
		st.border_width_top = 3
		st.border_width_right = 3
		st.border_width_bottom = 3
		st.shadow_size = 5
		st.shadow_offset = Vector2(2.0, 2.0)
		st.content_margin_left = 6.0
		st.content_margin_right = 6.0
		st.content_margin_top = 4.0
		st.content_margin_bottom = 6.0
	else:
		st.border_width_left = 2
		st.border_width_top = 2
		st.border_width_right = 3
		st.border_width_bottom = 3
		st.shadow_size = 3
		st.shadow_offset = Vector2(2.0, 2.0)
		st.content_margin_left = 8.0
		st.content_margin_right = 8.0
		st.content_margin_top = 4.0
		st.content_margin_bottom = 4.0
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	return st


static func style_dropdown_button(btn: Button, accent: Color = Color("#C8A45D")) -> void:
	if btn == null:
		return

	var sb_normal := StyleBoxFlat.new()
	sb_normal.bg_color = C_STEEL_MID
	sb_normal.border_color = C_BRASS.lerp(accent, 0.22)
	sb_normal.border_width_left = 2
	sb_normal.border_width_top = 2
	sb_normal.border_width_right = 2
	sb_normal.border_width_bottom = 3
	sb_normal.set_corner_radius_all(2)
	sb_normal.content_margin_left = 7.0
	sb_normal.content_margin_right = 7.0
	sb_normal.content_margin_top = 3.0
	sb_normal.content_margin_bottom = 3.0

	var sb_hover := StyleBoxFlat.new()
	sb_hover.bg_color = C_STEEL_HI
	sb_hover.border_color = C_BRASS_HI.lerp(accent, 0.30)
	sb_hover.border_width_left = 2
	sb_hover.border_width_top = 2
	sb_hover.border_width_right = 2
	sb_hover.border_width_bottom = 3
	sb_hover.set_corner_radius_all(2)
	sb_hover.content_margin_left = 7.0
	sb_hover.content_margin_right = 7.0
	sb_hover.content_margin_top = 3.0
	sb_hover.content_margin_bottom = 3.0

	var sb_pressed := StyleBoxFlat.new()
	sb_pressed.bg_color = C_STEEL_DARK
	sb_pressed.border_color = accent
	sb_pressed.border_width_left = 3
	sb_pressed.border_width_top = 3
	sb_pressed.border_width_right = 1
	sb_pressed.border_width_bottom = 1
	sb_pressed.set_corner_radius_all(2)
	sb_pressed.content_margin_left = 7.0
	sb_pressed.content_margin_right = 7.0
	sb_pressed.content_margin_top = 4.0
	sb_pressed.content_margin_bottom = 2.0

	var sb_disabled := StyleBoxFlat.new()
	sb_disabled.bg_color = Color(0.09, 0.11, 0.14, 0.75)
	sb_disabled.border_color = Color(0.32, 0.34, 0.38, 0.70)
	sb_disabled.set_border_width_all(1)
	sb_disabled.set_corner_radius_all(2)
	sb_disabled.content_margin_left = 7.0
	sb_disabled.content_margin_right = 7.0
	sb_disabled.content_margin_top = 3.0
	sb_disabled.content_margin_bottom = 3.0

	btn.add_theme_stylebox_override("normal", sb_normal)
	btn.add_theme_stylebox_override("hover", sb_hover)
	btn.add_theme_stylebox_override("pressed", sb_pressed)
	btn.add_theme_stylebox_override("disabled", sb_disabled)
	btn.add_theme_stylebox_override("focus", sb_hover)
	btn.add_theme_color_override("font_color", C_TEXT_WARM)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", C_BRASS_HI)
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.62, 0.80))


static func style_hud_buttons(node: Node, accent: Color = Color("#C8A45D")) -> void:
	if node == null:
		return
	if node is Button:
		style_dropdown_button(node as Button, accent)
	for child: Node in node.get_children():
		style_hud_buttons(child, accent)
