class_name SectorMapScreen
extends Node2D

## شاشة خريطة القطاعات — بوابة الحملة.
##
## تقرأ المراحل من `RTSCampaignFlow.STAGES` (مصدر الحقيقة الوحيد) وحالتها من
## `CampaignState` (autoload)، وتعرضها كخريطة بصرية: عقد متوهجة على مسار متعرج
## (مقفلة / مفتوحة / مكتملة) عبر `SectorMapNodes`، مع رأس تقدم وتذييل أزرار.
##
## لا تعتمد على أي أصول خارجية، وتُبنى بالكود مثل بقية واجهات المشروع.

signal stage_selected(stage_id: String)

const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const MAP_NODES_SCRIPT := preload("res://scenes/campaign/sector_map_nodes.gd")
const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")

const ACCENT := Color("#00D4FF")
const ACCENT_OK := Color("#00FFA3")
const ACCENT_WARN := Color("#F59E0B")
const TEXT := Color("#F8FAFC")
const TEXT_DIM := Color("#94A3B8")
const PANEL_BG := Color(0.04, 0.08, 0.16, 0.94)

var _cards: Dictionary = {} # stage_id -> Button (مرجع legacy للبطاقات المخفية)
var _status_labels: Dictionary = {} # stage_id -> Label
var _map_nodes: Control = null
var _header_label: Label = null
var _progress_label: Label = null
var _factions_label: Label = null
var _continue_btn: Button = null
var _background_phase: float = 0.0
var _grid_overlay: Control = null


class StaticGridOverlay:
	extends Control

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var s: Vector2 = size
		var step: float = 64.0
		var col := Color(0.0, 0.83, 1.0, 1.0)
		var y: float = 0.0
		while y < s.y:
			draw_line(Vector2(0.0, y), Vector2(s.x, y), col, 1.0)
			y += step
		var x: float = 0.0
		while x < s.x:
			draw_line(Vector2(x, 0.0), Vector2(x, s.y), col, 1.0)
			x += step


func _ready() -> void:
	# عرض المقدمة عند أول فتح جديد للعبة إذا لم تُتخطَّ عبر متابعة الحملة
	if not FLOW.was_intro_shown_this_session():
		call_deferred("_maybe_auto_intro")
		return
	_build_background()
	_build_ui()
	_refresh()
	_connect_state()


func _maybe_auto_intro() -> void:
	if FLOW.was_intro_shown_this_session():
		return
	FLOW.show_intro(get_tree())


func _connect_state() -> void:
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null and cs.has_signal("progress_changed"):
		cs.connect("progress_changed", _refresh)


func _process(delta: float) -> void:
	_background_phase = fmod(_background_phase + delta * 0.35, TAU)
	if _grid_overlay != null:
		_grid_overlay.modulate.a = (sin(_background_phase) * 0.5 + 0.5) * 0.05 + 0.02


# === الخلفية ===

func _build_background() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SectorMapBackground"
	layer.layer = -20
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color("#050B18")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)

	_grid_overlay = StaticGridOverlay.new()
	_grid_overlay.name = "GridOverlay"
	_grid_overlay.modulate.a = 0.04
	layer.add_child(_grid_overlay)


# === الواجهة ===

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SectorMapUI"
	layer.layer = 10
	add_child(layer)

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = ACCENT
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0

	# رأس الشاشة
	var header := PanelContainer.new()
	header.name = "Header"
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 24.0
	header.offset_top = 18.0
	header.offset_right = -24.0
	header.offset_bottom = 110.0
	header.add_theme_stylebox_override("panel", style)
	root.add_child(header)

	var header_v := VBoxContainer.new()
	header_v.add_theme_constant_override("separation", 4)
	header.add_child(header_v)

	_header_label = Label.new()
	_header_label.name = "TitleLabel"
	_header_label.text = "DEUS EX CODE — CODE OF GODS"
	DeusUiKit.style_label(_header_label, 24, DeusUiKit.C_ACCENT, false)
	header_v.add_child(_header_label)

	_progress_label = Label.new()
	_progress_label.name = "ProgressLabel"
	_progress_label.text = "التقدم: 0 / %d" % FLOW.get_stage_count()
	DeusUiKit.style_label(_progress_label, 13, DeusUiKit.C_TEXT_DIM)
	header_v.add_child(_progress_label)

	_factions_label = Label.new()
	_factions_label.name = "FactionsLabel"
	_factions_label.text = "الفصائل المفتوحة: DEUS"
	DeusUiKit.style_label(_factions_label, 13, DeusUiKit.C_TEXT_DIM)
	header_v.add_child(_factions_label)

	# الخريطة البصرية — عقد متوهجة على مسار متعرج بدل بطاقات نصية
	var map_wrap := PanelContainer.new()
	map_wrap.name = "VisualMapWrap"
	map_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_wrap.offset_left = 24.0
	map_wrap.offset_top = 130.0
	map_wrap.offset_right = -24.0
	map_wrap.offset_bottom = -108.0
	var map_style := StyleBoxFlat.new()
	map_style.bg_color = Color(0.02, 0.05, 0.1, 0.6)
	map_style.border_color = Color(0.0, 0.83, 1.0, 0.25)
	map_style.set_border_width_all(1)
	map_style.set_corner_radius_all(12)
	map_wrap.add_theme_stylebox_override("panel", map_style)
	root.add_child(map_wrap)

	_map_nodes = MAP_NODES_SCRIPT.new()
	_map_nodes.name = "SectorMapNodes"
	map_wrap.add_child(_map_nodes)
	if _map_nodes.has_signal("stage_clicked"):
		_map_nodes.connect("stage_clicked", _on_card_pressed)

	# شريط سفلي: استئناف + إعادة ضبط (للاختبار)
	var footer := PanelContainer.new()
	footer.name = "Footer"
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 24.0
	footer.offset_top = -96.0
	footer.offset_right = -24.0
	footer.offset_bottom = -24.0
	footer.add_theme_stylebox_override("panel", style)
	root.add_child(footer)

	var footer_h := HBoxContainer.new()
	footer_h.add_theme_constant_override("separation", 12)
	footer.add_child(footer_h)

	_continue_btn = Button.new()
	_continue_btn.name = "ContinueButton"
	_continue_btn.text = "▶ بدء الحملة"
	_continue_btn.custom_minimum_size = Vector2(260.0, 36.0)
	_continue_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(_continue_btn, 14)
	_continue_btn.pressed.connect(_on_continue_pressed)
	footer_h.add_child(_continue_btn)

	var hint := Label.new()
	hint.text = "اختر مرحلة مفتوحة للبدء. تُحفظ أي مرحلة تكملها تلقائيًا."
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(hint, 12, DeusUiKit.C_TEXT_DIM)
	footer_h.add_child(hint)

	var conflict_btn := Button.new()
	conflict_btn.name = "ConflictScenariosButton"
	conflict_btn.text = "⚔️ ساحات الصراع (5 فصائل)"
	conflict_btn.focus_mode = Control.FOCUS_NONE
	conflict_btn.custom_minimum_size = Vector2(205.0, 36.0)
	DeusUiKit.style_button(conflict_btn, 12)
	conflict_btn.pressed.connect(func() -> void: FLOW.open_conflict_hub(get_tree()))
	footer_h.add_child(conflict_btn)

	var gaia_btn := Button.new()
	gaia_btn.name = "GaiaMissionButton"
	gaia_btn.text = "🌿 مهمة GAIA"
	gaia_btn.focus_mode = Control.FOCUS_NONE
	gaia_btn.custom_minimum_size = Vector2(150.0, 36.0)
	DeusUiKit.style_button(gaia_btn, 12)
	gaia_btn.pressed.connect(func() -> void: FLOW.open_gaia_mission(get_tree()))
	footer_h.add_child(gaia_btn)

	var intro_btn := Button.new()
	intro_btn.name = "ReplayIntroButton"
	intro_btn.text = "🎬 المقدمة"
	intro_btn.focus_mode = Control.FOCUS_NONE
	intro_btn.custom_minimum_size = Vector2(120.0, 36.0)
	DeusUiKit.style_button(intro_btn, 12)
	intro_btn.pressed.connect(_on_replay_intro_pressed)
	footer_h.add_child(intro_btn)

	var reset_btn := Button.new()
	reset_btn.name = "ResetProgressButton"
	reset_btn.text = "♻ إعادة ضبط التقدم"
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.custom_minimum_size = Vector2(170.0, 36.0)
	DeusUiKit.style_button(reset_btn, 12)
	reset_btn.pressed.connect(_on_reset_pressed)
	footer_h.add_child(reset_btn)
	UI_AUDIO.attach_to_control_tree(root)


func _make_stage_card(stage: Dictionary) -> Button:
	var accent := Color.from_string(str(stage.get("accent", "#00D4FF")), ACCENT)
	var card := Button.new()
	card.name = "Card_" + str(stage.get("id", "stage"))
	card.toggle_mode = false
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0.0, 150.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.04, 0.07, 0.14, 0.96)
	btn_style.border_color = accent
	btn_style.set_border_width_all(2)
	btn_style.set_corner_radius_all(10)
	card.add_theme_stylebox_override("normal", btn_style)

	var hover := btn_style.duplicate() as StyleBoxFlat
	hover.bg_color = Color(accent.r * 0.18, accent.g * 0.18, accent.b * 0.18, 0.98)
	card.add_theme_stylebox_override("hover", hover)

	var press := btn_style.duplicate() as StyleBoxFlat
	press.bg_color = Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.28, 1.0)
	card.add_theme_stylebox_override("pressed", press)

	# المحتوى يُبنى كأبناء للبطاقة
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16.0
	v.offset_top = 14.0
	v.offset_right = -16.0
	v.offset_bottom = -14.0
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var chip := Label.new()
	chip.text = str(stage.get("chapter_ar", ""))
	DeusUiKit.style_label(chip, 11, accent)
	v.add_child(chip)

	var title := Label.new()
	title.text = str(stage.get("title_ar", ""))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(title, 17, DeusUiKit.C_TEXT)
	v.add_child(title)

	var brief := Label.new()
	brief.text = str(stage.get("brief_ar", ""))
	brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief.size_flags_vertical = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(brief, 12, DeusUiKit.C_TEXT_DIM)
	v.add_child(brief)

	var status := Label.new()
	status.text = "—"
	DeusUiKit.style_label(status, 13, DeusUiKit.C_TEXT)
	v.add_child(status)
	_status_labels[str(stage.get("id", ""))] = status

	var stage_id: String = str(stage.get("id", ""))
	card.pressed.connect(func() -> void: _on_card_pressed(stage_id))
	return card


# === التحديث ===

func _refresh() -> void:
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs == null:
		return
	var completed: int = int(cs.call("get_completed_count"))
	var total: int = int(cs.call("get_stage_count"))
	if _progress_label != null:
		_progress_label.text = "التقدم: %d / %d مراحل مكتملة" % [completed, total]

	if _factions_label != null:
		var ids: Array = cs.call("get_unlocked_faction_ids") as Array
		var names: Array[String] = []
		for f: Variant in ids:
			names.append(str(f).to_upper())
		_factions_label.text = "الفصائل المفتوحة: " + (" — ".join(names) if not names.is_empty() else "لا شيء")

	# تحديث حالة الخريطة البصرية
	if _map_nodes != null and _map_nodes.has_method("refresh_status"):
		_map_nodes.call("refresh_status")

	for stage_id: Variant in _cards.keys():
		var sid: String = str(stage_id)
		var status_str: String = str(cs.call("get_stage_status", sid))
		var card: Button = _cards[sid] as Button
		var lbl: Label = _status_labels.get(sid) as Label
		var unlocked: bool = status_str != "locked"
		card.disabled = not unlocked
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if unlocked else Control.CURSOR_FORBIDDEN
		if lbl != null:
			match status_str:
				"completed":
					lbl.text = "✔ مكتملة — اضغط لإعادة اللعب"
					lbl.add_theme_color_override("font_color", ACCENT_OK)
				"unlocked":
					lbl.text = "▶ متاحة للبدء"
					lbl.add_theme_color_override("font_color", ACCENT)
				_:
					lbl.text = "🔒 مقفلة — أكمل المرحلة السابقة"
					lbl.add_theme_color_override("font_color", ACCENT_WARN)
		card.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.55, 0.6, 0.7, 1)

	if _continue_btn != null:
		var next_stage: Dictionary = cs.call("get_first_unlocked_incomplete_stage")
		if next_stage.is_empty():
			_continue_btn.text = "✅ أُكملت الحملة — إعادة الأولى"
		else:
			_continue_btn.text = "▶ متابعة: %s" % str(next_stage.get("title_ar", ""))


# === الأحداث ===

func _on_card_pressed(stage_id: String) -> void:
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs == null:
		return
	if str(cs.call("get_stage_status", stage_id)) == "locked":
		return
	stage_selected.emit(stage_id)
	_launch_stage(stage_id)


func _on_continue_pressed() -> void:
	# أول دخول للحملة: المقدمة السينمائية أولًا (تُنهي نفسها إلى هذه الشاشة)
	if FLOW.begin_campaign(get_tree()):
		return
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs == null:
		return
	var next_stage: Dictionary = cs.call("get_first_unlocked_incomplete_stage")
	var target_id: String = str(next_stage.get("id", ""))
	if target_id.is_empty():
		target_id = str(FLOW.STAGES[0].get("id", ""))
	_launch_stage(target_id)


func _launch_stage(stage_id: String) -> void:
	var stage: Dictionary = FLOW.get_stage(stage_id)
	var path: String = str(stage.get("scene_path", ""))
	if path.is_empty():
		return
	UI_AUDIO.play_ui(self, "ui_confirm", -4.0)
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null:
		cs.call("mark_stage_played", stage_id)
	FLOW.go_to_scene(get_tree(), path)


func _on_replay_intro_pressed() -> void:
	FLOW.show_intro(get_tree())


func _on_reset_pressed() -> void:
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null:
		cs.call("reset_progress")
	# حملة جديدة = المقدمة تعرض مرة أخرى عند الضغط على «بدء الحملة»
	FLOW.reset_intro_seen()
	_refresh()
