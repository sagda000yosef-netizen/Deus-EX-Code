extends RefCounted
class_name Stage3HUDBuilder

## باني HUD المرحلة الثالثة (طبقة إظهار فوق المشهد) — مسؤول واحد: بناء العقد
## وإرجاع مراجعها. لا يتصل بالإشارات ولا يُحدّث النصوص؛ ذلك عمل الأب.

var hud_layer: CanvasLayer
var sync_label: Label
var weapon_label: Label
var chip_status_label: Label
var scenario_banner: PanelContainer
var scenario_label: Label


func build(parent: Node, layer_index: int = 14) -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "Stage3TacticalOverlay"
	hud_layer.layer = layer_index
	parent.add_child(hud_layer)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(root_ctrl)

	# بطاقة حالة نورا فينس (NR-07) مدمجة وشبه شفافة في أقصى أعلى اليمين
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.offset_left = -210.0
	card.offset_top = 8.0
	card.offset_right = -10.0
	card.offset_bottom = 78.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.05, 0.08, 0.15, 0.58)
	card_style.border_color = Color(0.08, 0.72, 0.65, 0.65)
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(8)
	card_style.content_margin_left = 8.0
	card_style.content_margin_right = 8.0
	card_style.content_margin_top = 4.0
	card_style.content_margin_bottom = 4.0
	card.add_theme_stylebox_override("panel", card_style)
	root_ctrl.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	card.add_child(vbox)

	sync_label = Label.new()
	sync_label.text = "NR-07 | التزامن: 100/100"
	sync_label.add_theme_font_size_override("font_size", 11)
	sync_label.add_theme_color_override("font_color", Color("#14B8A6"))
	vbox.add_child(sync_label)

	weapon_label = Label.new()
	weapon_label.text = "السلاح: [1-4]"
	weapon_label.add_theme_font_size_override("font_size", 10)
	weapon_label.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(weapon_label)

	chip_status_label = Label.new()
	chip_status_label.text = "المهمة: التقط شريحة الفيروس"
	chip_status_label.add_theme_font_size_override("font_size", 10)
	chip_status_label.add_theme_color_override("font_color", Color("#FFD740"))
	vbox.add_child(chip_status_label)

	# لافتة مفاجآت سيناريو الخصم في منتصف الأعلى
	scenario_banner = PanelContainer.new()
	scenario_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	scenario_banner.offset_left = 290.0
	scenario_banner.offset_top = 64.0
	scenario_banner.offset_right = -290.0
	scenario_banner.offset_bottom = 102.0
	scenario_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var banner_style := StyleBoxFlat.new()
	banner_style.bg_color = Color(0.14, 0.06, 0.08, 0.90)
	banner_style.border_color = Color("#F59E0B")
	banner_style.set_border_width_all(2)
	banner_style.set_corner_radius_all(10)
	scenario_banner.add_theme_stylebox_override("panel", banner_style)
	root_ctrl.add_child(scenario_banner)

	scenario_label = Label.new()
	scenario_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scenario_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scenario_label.add_theme_font_size_override("font_size", 13)
	scenario_label.add_theme_color_override("font_color", Color("#FFD740"))
	scenario_banner.add_child(scenario_label)
