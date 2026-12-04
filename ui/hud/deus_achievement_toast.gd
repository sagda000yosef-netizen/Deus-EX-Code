class_name DeusAchievementToast
extends CanvasLayer

## Toast يظهر عند فتح إنجاز (يُنشأ تلقائيًا في أي مشهد عبر AchievementToastLayer.create()).
## ينزلق من أعلى اليمين، يبقى 3 ثوانٍ، ثم يختفي.

const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const DISPLAY_TIME: float = 3.0
const SLIDE_TIME: float = 0.4


static func create(parent: Node) -> CanvasLayer:
	if DisplayServer.get_name() == "headless":
		return null
	var toast: CanvasLayer = load("res://ui/hud/deus_achievement_toast.gd").new()
	toast.name = "AchievementToast"
	toast.layer = 120
	parent.add_child(toast)
	return toast


func _ready() -> void:
	var ach: Node = get_node_or_null("/root/Achievements")
	if ach != null and ach.has_signal("achievement_unlocked"):
		ach.connect("achievement_unlocked", _on_unlocked)


func _on_unlocked(ach_id: String, title_ar: String) -> void:
	_show_banner(ach_id, title_ar)


func _show_banner(ach_id: String, title_ar: String) -> void:
	var root := Control.new()
	root.name = "Toast_" + ach_id
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.08, 0.15, 0.97)
	st.border_color = DeusUiKit.C_OK
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 18.0
	st.content_margin_right = 18.0
	st.content_margin_top = 10.0
	st.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", st)
	root.add_child(panel)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)

	var ach: Node = get_node_or_null("/root/Achievements")
	var icon_txt: String = "⭐"
	if ach != null:
		var def: Dictionary = ach.call("get_definition", ach_id)
		icon_txt = str(def.get("icon", "⭐"))

	var icon := Label.new()
	icon.text = icon_txt
	DeusUiKit.style_label(icon, 22, DeusUiKit.C_TEXT, false)
	icon.layout_direction = Control.LAYOUT_DIRECTION_LTR
	h.add_child(icon)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)

	var tag := Label.new()
	tag.text = "🏆 إنجاز جديد!"
	DeusUiKit.style_label(tag, 11, DeusUiKit.C_OK)
	v.add_child(tag)

	var title := Label.new()
	title.text = title_ar
	DeusUiKit.style_label(title, 15, DeusUiKit.C_TEXT)
	v.add_child(title)

	# دخول من أعلى
	panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	root.position = Vector2(-260.0, 20.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, SLIDE_TIME)
	tw.tween_property(root, "position", Vector2(-20.0, 20.0), SLIDE_TIME).set_ease(Tween.EASE_OUT)

	# خروج بعد DISPLAY_TIME
	var out_tw := create_tween()
	out_tw.tween_interval(DISPLAY_TIME)
	out_tw.tween_callback(func() -> void:
		var t2 := create_tween()
		t2.set_parallel(true)
		t2.tween_property(panel, "modulate:a", 0.0, SLIDE_TIME)
		t2.tween_property(root, "position", Vector2(-260.0, 20.0), SLIDE_TIME).set_ease(Tween.EASE_IN)
		t2.chain().tween_callback(root.queue_free)
	)
