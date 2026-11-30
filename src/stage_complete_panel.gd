class_name StageCompletePanel
extends Control

## شاشة إتمام المرحلة ("Stage Complete") التي تظهر بعد إنهاء الغرفة الأخيرة
## وتنتقل تلقائياً أو بضغطة زر إلى المرحلة التالية (scenes/level_02.tscn).

@export var default_next_scene: String = "res://scenes/level_02.tscn"
@export var auto_advance_seconds: float = 4.0

var _target_scene: String = "res://scenes/level_02.tscn"
var _remaining_sec: int = 4
var _transitioned: bool = false

var _title_label: Label = null
var _subtitle_label: Label = null
var _countdown_label: Label = null
var _next_button: Button = null
var _replay_button: Button = null
var _map_button: Button = null
var _countdown_timer: Timer = null


func _ready() -> void:
	add_to_group("stage_complete_panel")
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ensure_ui()

	_countdown_timer = Timer.new()
	_countdown_timer.wait_time = 1.0
	_countdown_timer.one_shot = false
	_countdown_timer.timeout.connect(_on_countdown_tick)
	add_child(_countdown_timer)


func _ensure_ui() -> void:
	_title_label = find_child("TitleLabel", true, false) as Label
	_subtitle_label = find_child("SubtitleLabel", true, false) as Label
	_countdown_label = find_child("CountdownLabel", true, false) as Label
	_next_button = find_child("NextButton", true, false) as Button
	_replay_button = find_child("ReplayButton", true, false) as Button

	if _title_label == null or _next_button == null:
		_build_fallback_ui()

	if _next_button != null and not _next_button.pressed.is_connected(_advance_to_next_scene):
		_next_button.pressed.connect(_advance_to_next_scene)
	if _replay_button != null and not _replay_button.pressed.is_connected(_replay_current_scene):
		_replay_button.pressed.connect(_replay_current_scene)


func _build_fallback_ui() -> void:
	var dimmer := ColorRect.new()
	dimmer.name = "Dimmer"
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.04, 0.09, 0.78)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.name = "Card"
	card.custom_minimum_size = Vector2(480.0, 260.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0B1120")
	style.border_color = Color("#00F0FF")
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 24.0
	style.content_margin_bottom = 24.0
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	_title_label = Label.new()
	_title_label.name = "TitleLabel"
	_title_label.text = "STAGE COMPLETE"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 30)
	_title_label.add_theme_color_override("font_color", Color("#00FFA3"))
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.name = "SubtitleLabel"
	_subtitle_label.text = "تم اجتياز جميع الغرف بنجاح!"
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 16)
	_subtitle_label.add_theme_color_override("font_color", Color("#E2E8F0"))
	vbox.add_child(_subtitle_label)

	_countdown_label = Label.new()
	_countdown_label.name = "CountdownLabel"
	_countdown_label.text = "الانتقال للمرحلة التالية خلال 4 ث..."
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.add_theme_font_size_override("font_size", 14)
	_countdown_label.add_theme_color_override("font_color", Color("#38BDF8"))
	vbox.add_child(_countdown_label)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 16)
	vbox.add_child(hbox)

	_replay_button = Button.new()
	_replay_button.name = "ReplayButton"
	_replay_button.text = "إعادة المرحلة"
	_replay_button.custom_minimum_size = Vector2(140.0, 42.0)
	hbox.add_child(_replay_button)

	_map_button = Button.new()
	_map_button.name = "MapButton"
	_map_button.text = "🗺️ خريطة القطاعات"
	_map_button.custom_minimum_size = Vector2(160.0, 42.0)
	_map_button.pressed.connect(_return_to_sector_map)
	hbox.add_child(_map_button)

	_next_button = Button.new()
	_next_button.name = "NextButton"
	_next_button.text = "المرحلة التالية ->"
	_next_button.custom_minimum_size = Vector2(160.0, 42.0)
	hbox.add_child(_next_button)


func show_stage_complete(stage_title: String = "Stage Complete", target_scene: String = "") -> void:
	_target_scene = target_scene if not target_scene.is_empty() else default_next_scene
	_transitioned = false
	_remaining_sec = maxi(int(roundf(auto_advance_seconds)), 1)

	if _title_label != null:
		_title_label.text = "STAGE COMPLETE"
	if _subtitle_label != null:
		_subtitle_label.text = "%s — تم فتح البوابة النهائية بنجاح" % stage_title
	_update_countdown_text()

	visible = true
	modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.30)

	if _countdown_timer != null:
		_countdown_timer.start()


func _on_countdown_tick() -> void:
	_remaining_sec -= 1
	if _remaining_sec <= 0:
		if _countdown_timer != null:
			_countdown_timer.stop()
		_advance_to_next_scene()
		return
	_update_countdown_text()


func _update_countdown_text() -> void:
	if _countdown_label != null:
		_countdown_label.text = "الانتقال التلقائي خلال %d ث..." % _remaining_sec


func _advance_to_next_scene() -> void:
	if _transitioned:
		return
	_transitioned = true
	if _countdown_timer != null:
		_countdown_timer.stop()

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	if not _target_scene.is_empty() and ResourceLoader.exists(_target_scene):
		tree.change_scene_to_file(_target_scene)


func _replay_current_scene() -> void:
	if _transitioned:
		return
	_transitioned = true
	if _countdown_timer != null:
		_countdown_timer.stop()
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.reload_current_scene()


func _return_to_sector_map() -> void:
	if _transitioned:
		return
	_transitioned = true
	if _countdown_timer != null:
		_countdown_timer.stop()
	var tree: SceneTree = get_tree()
	if tree != null:
		RTSCampaignFlow.return_to_sector_map(tree)
