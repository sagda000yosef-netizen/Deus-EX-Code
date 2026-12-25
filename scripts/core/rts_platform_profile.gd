class_name RTSPlatformProfile
extends RefCounted

## ملف المنصة الموحّد (الهواتف Android/iOS والكمبيوتر Desktop):
## - يكتشف المنصة واللمس بأمان دون كسر وضع الاختبارات (headless).
## - يحسب مقياس الواجهة التلقائي (content_scale_factor) ومناطق الأمان (Safe Area) للهواتف الصغيرة.
## - يرفع مقاسات الخطوط والأزرار الصغيرة داخل الـ HUD على الهواتف لضمان وضوح القراءة وسهولة اللمس.
## ملاحظة: يستخدم قيمًا أولية وEngine meta فقط (بلا مراجع Node/Resource ساكنة لمنع أي تسريب).

const TOUCH_MODE_META: String = "deus_touch_controls_mode"
const UI_SCALE_META: String = "deus_ui_scale_override"
const VALID_TOUCH_MODES: Array[String] = ["auto", "always", "hidden"]

const MIN_MOBILE_FONT_SIZE: int = 12
const MIN_MOBILE_BTN_HEIGHT: float = 34.0
const MIN_MOBILE_TOPBAR_HEIGHT: float = 46.0
const MOBILE_CAMERA_ZOOM_MULT: float = 1.25
const MOBILE_TOUCH_SELECTION_PADDING: float = 14.0


static func is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


static func is_android() -> bool:
	return OS.has_feature("android")


static func is_ios() -> bool:
	return OS.has_feature("ios")


static func is_mobile() -> bool:
	return (
		OS.has_feature("mobile")
		or OS.has_feature("android")
		or OS.has_feature("ios")
		or (not is_headless() and DisplayServer.is_touchscreen_available())
	)


static func is_desktop() -> bool:
	return not is_mobile()


static func get_touch_controls_mode() -> String:
	var raw: String = str(Engine.get_meta(TOUCH_MODE_META, "auto")).to_lower().strip_edges()
	if raw in VALID_TOUCH_MODES:
		return raw
	return "auto"


static func set_touch_controls_mode(mode: String) -> String:
	var clean: String = mode.to_lower().strip_edges()
	if not (clean in VALID_TOUCH_MODES):
		clean = "auto"
	Engine.set_meta(TOUCH_MODE_META, clean)
	return clean


static func is_touch_ui_enabled() -> bool:
	var mode: String = get_touch_controls_mode()
	if mode == "hidden":
		return false
	if mode == "always":
		return true
	return is_mobile()


static func compute_auto_ui_scale(
	screen_px: Vector2i = Vector2i.ZERO,
	dpi: int = 0,
	force_mobile_eval: bool = false
) -> float:
	if not force_mobile_eval and (is_headless() or not is_mobile()):
		return 1.0
	var px: Vector2i = screen_px
	var eff_dpi: int = dpi
	if px == Vector2i.ZERO and not is_headless():
		px = DisplayServer.screen_get_size()
	if eff_dpi <= 0 and not is_headless():
		eff_dpi = DisplayServer.screen_get_dpi()
	if px.x <= 0 or px.y <= 0 or eff_dpi <= 0:
		return 1.22
	var diag_in: float = Vector2(float(px.x), float(px.y)).length() / float(maxi(eff_dpi, 96))
	if diag_in <= 5.9:
		return 1.28
	if diag_in <= 6.8:
		return 1.22
	if diag_in <= 8.5:
		return 1.12
	return 1.0


static func get_effective_ui_scale() -> float:
	var ov: float = float(Engine.get_meta(UI_SCALE_META, 0.0))
	if ov > 0.01:
		return clampf(ov, 0.90, 1.40)
	return compute_auto_ui_scale()


static func apply_window_ui_scale(tree: SceneTree) -> float:
	var scale_f: float = get_effective_ui_scale()
	if tree != null and tree.root != null and not is_headless():
		tree.root.content_scale_factor = scale_f
	return scale_f


static func get_safe_area_margins(vp: Viewport = null) -> Dictionary:
	var zero: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if is_headless():
		return zero
	var win_size: Vector2i = DisplayServer.window_get_size()
	if win_size.x <= 0 or win_size.y <= 0:
		return zero
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return zero
	var logical_size := Vector2(float(win_size.x), float(win_size.y))
	if vp != null:
		var vr: Rect2 = vp.get_visible_rect()
		if vr.size.x > 1.0 and vr.size.y > 1.0:
			logical_size = vr.size
	var sx: float = logical_size.x / float(win_size.x)
	var sy: float = logical_size.y / float(win_size.y)
	var left: float = maxf(0.0, float(safe.position.x) * sx)
	var top: float = maxf(0.0, float(safe.position.y) * sy)
	var right: float = maxf(0.0, float(win_size.x - safe.end.x) * sx)
	var bottom: float = maxf(0.0, float(win_size.y - safe.end.y) * sy)
	return {"left": left, "top": top, "right": right, "bottom": bottom}


static func get_recommended_camera_zoom_mult(force_mobile_eval: bool = false) -> float:
	if force_mobile_eval or is_mobile():
		return MOBILE_CAMERA_ZOOM_MULT
	return 1.0


static func get_touch_selection_padding(force_touch_eval: bool = false) -> float:
	if force_touch_eval or is_mobile() or is_touch_ui_enabled():
		return MOBILE_TOUCH_SELECTION_PADDING
	return 0.0


static func apply_hud_mobile_readability(
	hud_root: Control,
	top_bar: Control = null,
	force_apply: bool = false
) -> void:
	if hud_root == null or not is_instance_valid(hud_root):
		return
	if not (force_apply or is_mobile() or is_touch_ui_enabled()):
		return

	var margins: Dictionary = get_safe_area_margins(hud_root.get_viewport())
	var m_left: float = float(margins.get("left", 0.0))
	var m_right: float = float(margins.get("right", 0.0))
	var m_top: float = float(margins.get("top", 0.0))

	if top_bar != null and is_instance_valid(top_bar):
		top_bar.offset_left = maxf(top_bar.offset_left, 10.0 + m_left)
		top_bar.offset_right = minf(top_bar.offset_right, -10.0 - m_right)
		top_bar.offset_top = maxf(top_bar.offset_top, 6.0 + m_top)
		top_bar.offset_bottom = maxf(top_bar.offset_bottom, top_bar.offset_top + MIN_MOBILE_TOPBAR_HEIGHT)
		_wrap_topbar_hbox_in_scroll(top_bar)

	var stack: Array[Node] = [hud_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Label:
			var lbl := cur as Label
			if lbl.has_theme_font_size_override("font_size"):
				var fs_l: int = lbl.get_theme_font_size("font_size")
				if fs_l > 0 and fs_l < MIN_MOBILE_FONT_SIZE:
					lbl.add_theme_font_size_override("font_size", MIN_MOBILE_FONT_SIZE)
		elif cur is Button:
			var btn := cur as Button
			var min_w: float = btn.custom_minimum_size.x
			var is_tiny_pip: bool = min_w > 0.0 and min_w < 16.0
			if not is_tiny_pip:
				if btn.has_theme_font_size_override("font_size"):
					var fs_b: int = btn.get_theme_font_size("font_size")
					if fs_b > 0 and fs_b < MIN_MOBILE_FONT_SIZE:
						btn.add_theme_font_size_override("font_size", MIN_MOBILE_FONT_SIZE)
				if btn.custom_minimum_size.y < MIN_MOBILE_BTN_HEIGHT:
					btn.custom_minimum_size = Vector2(btn.custom_minimum_size.x, MIN_MOBILE_BTN_HEIGHT)
		for child: Node in cur.get_children():
			stack.append(child)


static func _wrap_topbar_hbox_in_scroll(top_bar: Control) -> void:
	var target_hbox: HBoxContainer = null
	for ch: Node in top_bar.get_children():
		if ch is ScrollContainer:
			return
		if ch is HBoxContainer:
			target_hbox = ch as HBoxContainer
			break
	if target_hbox == null:
		return
	var idx: int = target_hbox.get_index()
	var scroll := ScrollContainer.new()
	scroll.name = "TopBarHorizontalScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	top_bar.remove_child(target_hbox)
	top_bar.add_child(scroll)
	top_bar.move_child(scroll, idx)
	scroll.add_child(target_hbox)
	target_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
