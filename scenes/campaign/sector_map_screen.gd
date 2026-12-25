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
const LANG := preload("res://scripts/core/rts_language.gd")
const COMMANDER_RPG_PANEL_SCRIPT := preload("res://ui/hud/rts_commander_rpg_panel.gd")
const SAVE_SLOTS_SCRIPT := preload("res://ui/hud/deus_save_slots_panel.gd")
const AUTOSAVE_IND_SCRIPT := preload("res://ui/hud/deus_autosave_indicator.gd")

const ACCENT := Color("#39A7DF")
const ACCENT_OK := Color("#2EB88B")
const ACCENT_WARN := Color("#E67E22")
const TEXT := Color("#2C241E")
const TEXT_DIM := Color("#615549")
const PANEL_BG := Color("#FFFDF9")

var _cards: Dictionary = {} # stage_id -> Button (مرجع legacy للبطاقات المخفية)
var _status_labels: Dictionary = {} # stage_id -> Label
var _map_nodes: Control = null
var _header_label: Label = null
var _progress_label: Label = null
var _factions_label: Label = null
var _continue_btn: Button = null
var _root_ctrl: Control = null
var _hint_lbl: Label = null
var _conflict_btn: Button = null
var _commander_btn: Button = null
var _commander_panel: PanelContainer = null
var _saves_btn: Button = null
var _save_slots_panel: PanelContainer = null
var _autosave_ind: CanvasLayer = null
var _intro_btn: Button = null
var _reset_btn: Button = null
var _lang_btn: Button = null
var _background_phase: float = 0.0
var _grid_overlay: Control = null
var _bgm_player: AudioStreamPlayer = null

const HUB_BGM_PATH: String = "res://assets/sounds/bgm/bgm_command_briefing_tension.ogg"
const HUB_BGM_FALLBACK: String = "res://assets/sounds/bgm/cyber_olympics_synthwave.wav"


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
		var col := Color(0.58, 0.50, 0.40, 1.0)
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
	_start_bgm()


func _exit_tree() -> void:
	if _bgm_player != null and is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null
		if _bgm_player.get_parent() == self:
			remove_child(_bgm_player)
		_bgm_player.free()
	_bgm_player = null


func _start_bgm() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var p: String = HUB_BGM_PATH if ResourceLoader.exists(HUB_BGM_PATH) else HUB_BGM_FALLBACK
	if not ResourceLoader.exists(p):
		return
	var bgm_idx: int = AudioServer.get_bus_index("BGM")
	if bgm_idx >= 0 and AudioServer.get_bus_volume_db(bgm_idx) > -70.0:
		AudioServer.set_bus_mute(bgm_idx, false)
	var st: AudioStream = load(p) as AudioStream
	if st == null:
		return
	RTSAudioDeck.enable_stream_loop(st)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "SectorMapBGM"
	_bgm_player.bus = &"BGM" if bgm_idx >= 0 else &"Master"
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.volume_db = -7.0
	_bgm_player.stream = st
	_bgm_player.finished.connect(func() -> void:
		if _bgm_player != null and is_instance_valid(_bgm_player) and _bgm_player.is_inside_tree():
			_bgm_player.play()
	)
	add_child(_bgm_player)
	_bgm_player.play()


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
		_grid_overlay.modulate.a = (sin(_background_phase) * 0.5 + 0.5) * 0.05 + 0.06


# === الخلفية ===

func _build_background() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SectorMapBackground"
	layer.layer = -20
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = DeusUiKit.L_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)

	_grid_overlay = StaticGridOverlay.new()
	_grid_overlay.name = "GridOverlay"
	_grid_overlay.modulate.a = 0.08
	layer.add_child(_grid_overlay)


# === الواجهة ===

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SectorMapUI"
	layer.layer = 10
	add_child(layer)

	_root_ctrl = Control.new()
	_root_ctrl.name = "Root"
	_root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_root_ctrl)
	var root := _root_ctrl

	var header_style: StyleBoxFlat = DeusUiKit.make_frost_card_style(DeusUiKit.L_ACCENT, 16, true, 18.0, 12.0)
	var footer_style: StyleBoxFlat = DeusUiKit.make_frost_card_style(DeusUiKit.L_BORDER, 16, false, 16.0, 12.0)

	# رأس الشاشة
	var header := PanelContainer.new()
	header.name = "Header"
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 24.0
	header.offset_top = 18.0
	header.offset_right = -24.0
	header.offset_bottom = 112.0
	header.add_theme_stylebox_override("panel", header_style)
	root.add_child(header)

	var header_v := VBoxContainer.new()
	header_v.add_theme_constant_override("separation", 4)
	header.add_child(header_v)

	_header_label = Label.new()
	_header_label.name = "TitleLabel"
	_header_label.text = "DEUS EX CODE — CODE OF GODS"
	DeusUiKit.style_label(_header_label, 24, DeusUiKit.L_TEXT, false)
	header_v.add_child(_header_label)

	_progress_label = Label.new()
	_progress_label.name = "ProgressLabel"
	_progress_label.text = "التقدم: 0 / %d" % FLOW.get_stage_count()
	DeusUiKit.style_label(_progress_label, 13, DeusUiKit.L_ACCENT)
	header_v.add_child(_progress_label)

	_factions_label = Label.new()
	_factions_label.name = "FactionsLabel"
	_factions_label.text = "الفصائل المفتوحة: DEUS"
	DeusUiKit.style_label(_factions_label, 13, DeusUiKit.L_TEXT_MUTED)
	header_v.add_child(_factions_label)

	# الخريطة البصرية — عقد حديثة على مسار متعرج داخل بطاقة بيضاء مرتفعة
	var map_wrap := PanelContainer.new()
	map_wrap.name = "VisualMapWrap"
	map_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_wrap.offset_left = 24.0
	map_wrap.offset_top = 130.0
	map_wrap.offset_right = -24.0
	map_wrap.offset_bottom = -108.0
	var map_style: StyleBoxFlat = DeusUiKit.make_frost_card_style(DeusUiKit.L_BORDER, 18, false, 8.0, 8.0)
	map_wrap.add_theme_stylebox_override("panel", map_style)
	root.add_child(map_wrap)

	_map_nodes = MAP_NODES_SCRIPT.new()
	_map_nodes.name = "SectorMapNodes"
	map_wrap.add_child(_map_nodes)
	if _map_nodes.has_signal("stage_clicked"):
		_map_nodes.connect("stage_clicked", _on_card_pressed)

	# شريط سفلي: استئناف + أدوات + إعادة ضبط (بدون قص عند الحافة اليمنى)
	var footer := PanelContainer.new()
	footer.name = "Footer"
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 24.0
	footer.offset_top = -92.0
	footer.offset_right = -24.0
	footer.offset_bottom = -22.0
	footer.add_theme_stylebox_override("panel", footer_style)
	root.add_child(footer)

	var footer_h := HBoxContainer.new()
	footer_h.add_theme_constant_override("separation", 8)
	footer.add_child(footer_h)

	_continue_btn = Button.new()
	_continue_btn.name = "ContinueButton"
	_continue_btn.text = "▶ بدء الحملة"
	_continue_btn.custom_minimum_size = Vector2(220.0, 38.0)
	_continue_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_frost_button(_continue_btn, 13, true, DeusUiKit.L_ACCENT, 10)
	_continue_btn.pressed.connect(_on_continue_pressed)
	footer_h.add_child(_continue_btn)

	_hint_lbl = Label.new()
	_hint_lbl.text = LANG.pick("Select an unlocked stage.", "اختر مرحلة مفتوحة.")
	_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_lbl.clip_text = true
	_hint_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(_hint_lbl, 12, DeusUiKit.L_TEXT_MUTED, not LANG.is_english())
	footer_h.add_child(_hint_lbl)

	_conflict_btn = Button.new()
	_conflict_btn.name = "ConflictScenariosButton"
	_conflict_btn.text = LANG.pick("⚔️ Conflict Arenas (5 Factions)", "⚔️ ساحات الصراع (5 فصائل)")
	_conflict_btn.focus_mode = Control.FOCUS_NONE
	_conflict_btn.custom_minimum_size = Vector2(162.0, 36.0)
	DeusUiKit.style_frost_button(_conflict_btn, 12, false, DeusUiKit.L_OK, 10)
	_conflict_btn.pressed.connect(func() -> void: FLOW.open_conflict_hub(get_tree()))
	footer_h.add_child(_conflict_btn)

	_commander_btn = Button.new()
	_commander_btn.name = "CommanderRPGButton"
	_commander_btn.text = LANG.pick("🧬 Commander & Diplomacy", "🧬 القائد والدبلوماسية")
	_commander_btn.focus_mode = Control.FOCUS_NONE
	_commander_btn.custom_minimum_size = Vector2(155.0, 36.0)
	DeusUiKit.style_frost_button(_commander_btn, 12, false, DeusUiKit.L_PURPLE, 10)
	_commander_btn.pressed.connect(_on_commander_rpg_pressed)
	footer_h.add_child(_commander_btn)

	_commander_panel = COMMANDER_RPG_PANEL_SCRIPT.new() as PanelContainer
	_commander_panel.name = "CommanderRPGPanel"
	root.add_child(_commander_panel)

	_saves_btn = Button.new()
	_saves_btn.name = "SectorSaveSlotsButton"
	_saves_btn.text = LANG.pick("💾 Saves", "💾 الحفظ")
	_saves_btn.focus_mode = Control.FOCUS_NONE
	_saves_btn.custom_minimum_size = Vector2(96.0, 36.0)
	DeusUiKit.style_frost_button(_saves_btn, 12, false, DeusUiKit.L_OK, 10)
	_saves_btn.pressed.connect(_on_save_slots_pressed)
	footer_h.add_child(_saves_btn)

	_save_slots_panel = SAVE_SLOTS_SCRIPT.new() as PanelContainer
	_save_slots_panel.name = "SaveSlotsPanel"
	_save_slots_panel.connect("slot_saved", func(_idx: int) -> void:
		if _autosave_ind != null:
			_autosave_ind.call("show_state", "saved")
	)
	_save_slots_panel.connect("slot_loaded", func(_idx: int) -> void: _refresh())
	root.add_child(_save_slots_panel)

	_autosave_ind = AUTOSAVE_IND_SCRIPT.create(self)

	_intro_btn = Button.new()
	_intro_btn.name = "ReplayIntroButton"
	_intro_btn.text = LANG.pick("🎬 Intro", "🎬 المقدمة")
	_intro_btn.focus_mode = Control.FOCUS_NONE
	_intro_btn.custom_minimum_size = Vector2(96.0, 36.0)
	DeusUiKit.style_frost_button(_intro_btn, 12, false, DeusUiKit.L_WARN, 10)
	_intro_btn.pressed.connect(_on_replay_intro_pressed)
	footer_h.add_child(_intro_btn)

	_lang_btn = Button.new()
	_lang_btn.name = "LanguageToggleButton"
	_lang_btn.text = LANG.get_toggle_button_text()
	_lang_btn.focus_mode = Control.FOCUS_NONE
	_lang_btn.custom_minimum_size = Vector2(112.0, 36.0)
	DeusUiKit.style_frost_button(_lang_btn, 12, false, DeusUiKit.L_ACCENT, 10)
	_lang_btn.pressed.connect(_on_language_toggled)
	footer_h.add_child(_lang_btn)

	_reset_btn = Button.new()
	_reset_btn.name = "ResetProgressButton"
	_reset_btn.text = LANG.pick("♻ Reset Progress", "♻ إعادة ضبط التقدم")
	_reset_btn.focus_mode = Control.FOCUS_NONE
	_reset_btn.custom_minimum_size = Vector2(140.0, 36.0)
	DeusUiKit.style_frost_button(_reset_btn, 12, false, DeusUiKit.L_DANGER, 10)
	_reset_btn.pressed.connect(_on_reset_pressed)
	footer_h.add_child(_reset_btn)
	UI_AUDIO.attach_to_control_tree(root)


func _make_stage_card(stage: Dictionary) -> Button:
	var raw_accent := Color.from_string(str(stage.get("accent", "#0284C7")), ACCENT)
	var accent: Color = DeusUiKit.light_safe_accent(raw_accent)
	var card := Button.new()
	card.name = "Card_" + str(stage.get("id", "stage"))
	card.toggle_mode = false
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0.0, 150.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var btn_style: StyleBoxFlat = DeusUiKit.make_frost_card_style(accent, 14, true, 14.0, 12.0)
	card.add_theme_stylebox_override("normal", btn_style)

	var hover := btn_style.duplicate() as StyleBoxFlat
	hover.bg_color = DeusUiKit.L_SURFACE_HOVER
	hover.border_color = accent
	card.add_theme_stylebox_override("hover", hover)

	var press := btn_style.duplicate() as StyleBoxFlat
	press.bg_color = Color(accent.r, accent.g, accent.b, 0.14)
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
	DeusUiKit.style_label(title, 17, DeusUiKit.L_TEXT)
	v.add_child(title)

	var brief := Label.new()
	brief.text = str(stage.get("brief_ar", ""))
	brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief.size_flags_vertical = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(brief, 12, DeusUiKit.L_TEXT_MUTED)
	v.add_child(brief)

	var status := Label.new()
	status.text = "—"
	DeusUiKit.style_label(status, 13, DeusUiKit.L_TEXT)
	v.add_child(status)
	_status_labels[str(stage.get("id", ""))] = status

	var stage_id: String = str(stage.get("id", ""))
	card.pressed.connect(func() -> void: _on_card_pressed(stage_id))
	return card


# === التحديث ===

func _refresh() -> void:
	LANG.apply_direction(_root_ctrl)
	if _hint_lbl != null:
		_hint_lbl.text = LANG.pick("Select an unlocked stage.", "اختر مرحلة مفتوحة.")
		_hint_lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR if LANG.is_english() else Control.LAYOUT_DIRECTION_RTL
	if _conflict_btn != null:
		_conflict_btn.text = LANG.pick("⚔️ Conflict Arenas (5 Factions)", "⚔️ ساحات الصراع (5 فصائل)")
	if _commander_btn != null:
		_commander_btn.text = LANG.pick("🧬 Commander & Diplomacy", "🧬 القائد والدبلوماسية")
	if _saves_btn != null:
		_saves_btn.text = LANG.pick("💾 Saves", "💾 الحفظ")
	if _intro_btn != null:
		_intro_btn.text = LANG.pick("🎬 Intro", "🎬 المقدمة")
	if _lang_btn != null:
		_lang_btn.text = LANG.get_toggle_button_text()
	if _reset_btn != null:
		_reset_btn.text = LANG.pick("♻ Reset Progress", "♻ إعادة ضبط التقدم")

	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs == null:
		return
	var completed: int = int(cs.call("get_completed_count"))
	var total: int = int(cs.call("get_stage_count"))
	if _progress_label != null:
		_progress_label.text = LANG.pick("Progress: %d / %d stages completed", "التقدم: %d / %d مراحل مكتملة") % [completed, total]

	if _factions_label != null:
		var ids: Array = cs.call("get_unlocked_faction_ids") as Array
		var names: Array[String] = []
		for f: Variant in ids:
			names.append(str(f).to_upper())
		var none_txt: String = LANG.pick("None", "لا شيء")
		_factions_label.text = LANG.pick("Unlocked Factions: ", "الفصائل المفتوحة: ") + (" — ".join(names) if not names.is_empty() else none_txt)

	# تحديث حالة الخريطة البصرية
	if _map_nodes != null and _map_nodes.has_method("refresh_status"):
		_map_nodes.call("refresh_status")
		_map_nodes.queue_redraw()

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
					lbl.text = LANG.pick("✔ Completed — Click to Replay", "✔ مكتملة — اضغط لإعادة اللعب")
					lbl.add_theme_color_override("font_color", ACCENT_OK)
				"unlocked":
					lbl.text = LANG.pick("▶ Available", "▶ متاحة للبدء")
					lbl.add_theme_color_override("font_color", ACCENT)
				_:
					lbl.text = LANG.pick("🔒 Locked — Complete previous stage", "🔒 مقفلة — أكمل المرحلة السابقة")
					lbl.add_theme_color_override("font_color", ACCENT_WARN)
		card.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.55, 0.6, 0.7, 1)

	if _continue_btn != null:
		var next_stage: Dictionary = cs.call("get_first_unlocked_incomplete_stage")
		if next_stage.is_empty():
			_continue_btn.text = LANG.pick("✅ Campaign Complete — Replay Stage 1", "✅ أُكملت الحملة — إعادة الأولى")
		else:
			_continue_btn.text = LANG.pick("▶ Continue: %s", "▶ متابعة: %s") % FLOW.get_stage_title(next_stage)


func _on_language_toggled() -> void:
	LANG.toggle_lang(true)
	_refresh()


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


func _on_commander_rpg_pressed() -> void:
	UI_AUDIO.play_ui(self, "ui_confirm", -4.0)
	if _commander_panel != null and _commander_panel.has_method("open_panel"):
		_commander_panel.call("open_panel")


func _on_save_slots_pressed() -> void:
	UI_AUDIO.play_ui(self, "ui_confirm", -4.0)
	if _save_slots_panel != null and _save_slots_panel.has_method("open_panel"):
		_save_slots_panel.call("open_panel")


func _on_reset_pressed() -> void:
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null:
		cs.call("reset_progress")
	# حملة جديدة = المقدمة تعرض مرة أخرى عند الضغط على «بدء الحملة»
	FLOW.reset_intro_seen()
	_refresh()
