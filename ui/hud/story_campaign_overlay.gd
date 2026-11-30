class_name StoryCampaignOverlay
extends CanvasLayer

## شاشة القصة التفاعلية لعام 2189 واختيار ساحات القوى الخمس (DEUS / ARES / GAIA / ORACLE / PROMETHEUS).
## تفتح/تغلق بزر F2 أو من قائمة المراحل والنظام، وتتيح دخول ساحة كل فصيل بخلفيته وعقيدته الخاصة.

signal faction_mission_requested(faction_id: String)

const LORE_SCRIPT := preload("res://core/lore_campaign_catalog.gd")
const BG_SCRIPT := preload("res://core/background_catalog.gd")

var _backdrop: ColorRect = null
var _is_open: bool = false


func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_F2:
			toggle_codex()
			get_viewport().set_input_as_handled()
		elif _is_open and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			close_codex()
			get_viewport().set_input_as_handled()


func toggle_codex() -> void:
	if _is_open:
		close_codex()
	else:
		open_codex()


func open_codex() -> void:
	_is_open = true
	if _backdrop != null:
		_backdrop.visible = true


func close_codex() -> void:
	_is_open = false
	if _backdrop != null:
		_backdrop.visible = false


func is_codex_open() -> bool:
	return _is_open


func _build_ui() -> void:
	var root_ctrl := Control.new()
	root_ctrl.name = "StoryCampaignRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	_backdrop = ColorRect.new()
	_backdrop.name = "StoryBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.04, 0.09, 0.88)
	_backdrop.visible = false
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child(_backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	_backdrop.add_child(margin)

	var panel := PanelContainer.new()
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.05, 0.08, 0.16, 0.96)
	panel_sb.border_color = Color("#00F0FF")
	panel_sb.set_border_width_all(2)
	panel_sb.set_corner_radius_all(16)
	panel_sb.content_margin_left = 18.0
	panel_sb.content_margin_right = 18.0
	panel_sb.content_margin_top = 14.0
	panel_sb.content_margin_bottom = 14.0
	panel.add_theme_stylebox_override("panel", panel_sb)
	margin.add_child(panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 10)
	panel.add_child(main_vbox)

	# Header Row
	var hdr_row := HBoxContainer.new()
	main_vbox.add_child(hdr_row)

	var title_lbl := Label.new()
	title_lbl.text = "🌐 عالم 2189 — القوى الخمس والسيناريو التكتيكي"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color("#00F0FF"))
	hdr_row.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.text = "✕ إغلاق [ESC]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(close_codex)
	hdr_row.add_child(close_btn)

	# Premise + Central Question Box
	var lore_box := PanelContainer.new()
	var lore_sb := StyleBoxFlat.new()
	lore_sb.bg_color = Color(0.07, 0.12, 0.22, 0.9)
	lore_sb.border_color = Color("#38BDF8")
	lore_sb.set_border_width_all(1)
	lore_sb.set_corner_radius_all(10)
	lore_sb.content_margin_left = 12.0
	lore_sb.content_margin_right = 12.0
	lore_sb.content_margin_top = 8.0
	lore_sb.content_margin_bottom = 8.0
	lore_box.add_theme_stylebox_override("panel", lore_sb)
	main_vbox.add_child(lore_box)

	var lore_vbox := VBoxContainer.new()
	lore_vbox.add_theme_constant_override("separation", 4)
	lore_box.add_child(lore_vbox)

	var premise_lbl := Label.new()
	premise_lbl.text = LORE_SCRIPT.get_premise_ar()
	premise_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	premise_lbl.add_theme_font_size_override("font_size", 12)
	premise_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	lore_vbox.add_child(premise_lbl)

	var question_lbl := Label.new()
	question_lbl.text = "❓ السؤال المحوري: " + LORE_SCRIPT.get_central_question_ar()
	question_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question_lbl.add_theme_font_size_override("font_size", 13)
	question_lbl.add_theme_color_override("font_color", Color("#FFD740"))
	lore_vbox.add_child(question_lbl)

	# Scrollable 5 Factions Cards
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)

	var cards_vbox := VBoxContainer.new()
	cards_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(cards_vbox)

	for faction: Dictionary in LORE_SCRIPT.get_all_factions():
		cards_vbox.add_child(_create_faction_card(faction))


func _create_faction_card(faction: Dictionary) -> Control:
	var faction_id: String = str(faction.get("id", ""))
	var accent := Color(str(faction.get("accent_color", "#00F0FF")))

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.17, 0.94)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	card.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	# Background Thumbnail Preview
	var bg_id: String = str(faction.get("primary_bg_id", ""))
	var tex: Texture2D = BG_SCRIPT.load_texture_by_id(bg_id)
	var thumb := TextureRect.new()
	thumb.custom_minimum_size = Vector2(144.0, 82.0)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.texture = tex
	hbox.add_child(thumb)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(info_vbox)

	var title_lbl := Label.new()
	title_lbl.text = "%d. %s  •  [%s]" % [int(faction.get("mission_order", 1)), str(faction.get("name_ar", "")), str(faction.get("subtitle_ar", ""))]
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", accent)
	info_vbox.add_child(title_lbl)

	var philo_lbl := Label.new()
	philo_lbl.text = str(faction.get("philosophy_ar", ""))
	philo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	philo_lbl.add_theme_font_size_override("font_size", 11)
	philo_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	info_vbox.add_child(philo_lbl)

	var tac_lbl := Label.new()
	tac_lbl.text = "التكتيك: " + str(faction.get("tactic_ar", ""))
	tac_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tac_lbl.add_theme_font_size_override("font_size", 10)
	tac_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	info_vbox.add_child(tac_lbl)

	var enter_btn := Button.new()
	enter_btn.text = "⚔️ دخول\nالساحة"
	enter_btn.custom_minimum_size = Vector2(96.0, 68.0)
	enter_btn.focus_mode = Control.FOCUS_NONE
	var btn_sb := StyleBoxFlat.new()
	btn_sb.bg_color = accent.darkened(0.75)
	btn_sb.border_color = accent
	btn_sb.set_border_width_all(1)
	btn_sb.set_corner_radius_all(8)
	enter_btn.add_theme_stylebox_override("normal", btn_sb)
	enter_btn.add_theme_color_override("font_color", Color.WHITE)
	enter_btn.pressed.connect(func() -> void:
		close_codex()
		faction_mission_requested.emit(faction_id)
	)
	hbox.add_child(enter_btn)

	return card
