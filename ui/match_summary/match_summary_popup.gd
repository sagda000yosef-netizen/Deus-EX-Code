class_name MatchSummaryPopup
extends Control

## شاشة ملخص نتائج المباراة الأولمبية التفاعلية (Touch-Friendly Match Summary Popup).
## تظهر تلقائياً عند استقبال إشارة TelemetryBus.match_ended، وتحدّث الإحصائيات المهنية وتطلق هتاف الجمهور.

const LOCAL_SAVE_MANAGER := preload("res://core/local_save_manager.gd")

var background_overlay: ColorRect
var main_panel: PanelContainer
var title_label: Label
var stats_text_label: Label
var btn_rematch: Button
var btn_next_stage: Button


func _ready() -> void:
	# إخفاء الشاشة افتراضياً حتى تنتهي المباراة
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS # تعمل حتى عند إيقاف اللعبة مؤقتاً

	_build_summary_ui()

	# الاستماع لإشارة انتهاء المباراة عبر TelemetryBus
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null and bus.has_signal("match_ended"):
		if not bus.is_connected("match_ended", _show_match_summary):
			bus.connect("match_ended", _show_match_summary)


## بناء واجهة الملخص بصرياً بشكل أنيق ومتوافق مع شاشات iOS اللمسية
func _build_summary_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	# خلفية معتمة ذات شفافية داكنة (Cinematic Blur Overlay)
	background_overlay = ColorRect.new()
	background_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background_overlay.color = Color(0.02, 0.04, 0.08, 0.85)
	background_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background_overlay)

	var center_box: CenterContainer = CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center_box)

	# الحاوية الرئيسية للملخص في منتصف الشاشة
	main_panel = PanelContainer.new()
	main_panel.custom_minimum_size = Vector2(540.0, 360.0)
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color("#0B101E")
	panel_style.border_color = Color("#00F0FF")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(16)
	main_panel.add_theme_stylebox_override("panel", panel_style)
	center_box.add_child(main_panel)

	var margin_box: MarginContainer = MarginContainer.new()
	margin_box.add_theme_constant_override("margin_left", 28)
	margin_box.add_theme_constant_override("margin_right", 28)
	margin_box.add_theme_constant_override("margin_top", 24)
	margin_box.add_theme_constant_override("margin_bottom", 24)
	main_panel.add_child(margin_box)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 20)
	margin_box.add_child(vbox)

	# عنوان الشاشة
	title_label = Label.new()
	title_label.text = "🏆 MATCH SUMMARY REPORT"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Color("#00F0FF"))
	vbox.add_child(title_label)

	# نص الإحصائيات والتفاصيل
	stats_text_label = Label.new()
	stats_text_label.text = "Calculating performance metrics..."
	stats_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_text_label.add_theme_font_size_override("font_size", 16)
	stats_text_label.add_theme_color_override("font_color", Color("#E6F1FF"))
	vbox.add_child(stats_text_label)

	# أزرار التفاعل اللمسية السفلية
	var hbox_buttons: HBoxContainer = HBoxContainer.new()
	hbox_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox_buttons.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox_buttons)

	# زر إعادة الجولة (Rematch)
	btn_rematch = _create_action_button("إعادة التحدي 🔄", Color("#102A22"), Color("#00FFA3"))
	btn_rematch.pressed.connect(_on_rematch_pressed)
	hbox_buttons.add_child(btn_rematch)

	# زر الانتقال للمرحلة التالية أو المختبر
	btn_next_stage = _create_action_button("المختبر والسحابة 🚀", Color("#152038"), Color("#00F0FF"))
	btn_next_stage.pressed.connect(_on_next_stage_pressed)
	hbox_buttons.add_child(btn_next_stage)


func _create_action_button(label_text: String, bg_col: Color, border_col: Color) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(190.0, 52.0)

	var normal_style: StyleBoxFlat = StyleBoxFlat.new()
	normal_style.bg_color = bg_col
	normal_style.border_color = border_col
	normal_style.set_border_width_all(2)
	normal_style.set_corner_radius_all(10)
	btn.add_theme_stylebox_override("normal", normal_style)

	var hover_style: StyleBoxFlat = normal_style.duplicate() as StyleBoxFlat
	hover_style.bg_color = bg_col.lerp(border_col, 0.25)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("pressed", hover_style)

	btn.add_theme_color_override("font_color", Color("#FFFFFF"))
	btn.add_theme_font_size_override("font_size", 15)
	return btn


## عرض الشاشة وتعبئة الإحصائيات عند انتهاء المباراة
func _show_match_summary(winning_team: int, scores: Dictionary) -> void:
	visible = true
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = true # إيقاف الحلبة مؤقتاً بروح تكتيكية

	var winning_text: String = "الفريق الفائز: الفريق الأول (المهندس)" if winning_team == 0 else "الفريق الفائز: الفريق المنافس"
	if winning_team == -1:
		winning_text = "النتيجة: تعادل أولمبي عادل"

	var score_team_0: int = int(scores.get(0, 0))
	var score_team_1: int = int(scores.get(1, 0))

	stats_text_label.text = (
		"%s\n\nنقاط فريق المهندس: %d نقطة\nنقاط الخصم الآلي: %d نقطة\n\nتم تحديث السجل المهني بنجاح."
		% [winning_text, score_team_0, score_team_1]
	)

	# تحديث وحفظ الإحصائيات محلياً عبر LocalSaveManager
	var save_data: Dictionary = LOCAL_SAVE_MANAGER.load_game_data()
	var stats: Dictionary = save_data.get("career_stats", {}) as Dictionary
	stats["matches_played"] = int(stats.get("matches_played", 0)) + 1
	if winning_team == 0:
		stats["wins"] = int(stats.get("wins", 0)) + 1
	stats["total_score"] = int(stats.get("total_score", 0)) + score_team_0
	save_data["career_stats"] = stats
	LOCAL_SAVE_MANAGER.save_game_data(save_data)

	# تفعيل صوت هتاف الجمهور عبر SynthAudioManager الموجود في المشهد
	if tree != null and tree.current_scene != null:
		var synth: Node = tree.current_scene.find_child("SynthAudioManager", true, false)
		if synth != null and synth.has_method("play_crowd_cheer"):
			synth.call("play_crowd_cheer")


func _on_rematch_pressed() -> void:
	visible = false
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false
		tree.reload_current_scene()


func _on_next_stage_pressed() -> void:
	visible = false
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var gm: Node = tree.get_first_node_in_group("game_manager")
	if gm != null:
		var dock_layer: CanvasLayer = gm.get("upgrade_dock") as CanvasLayer
		if dock_layer != null:
			dock_layer.layer = 26
		if gm.has_method("_on_open_upgrade_dock_requested"):
			gm.call("_on_open_upgrade_dock_requested")
			return

	tree.paused = false
	if ResourceLoader.exists("res://ui/tactical_dock/tactical_tuning_dock.tscn"):
		tree.change_scene_to_file("res://ui/tactical_dock/tactical_tuning_dock.tscn")
