class_name ConflictScenariosHub
extends Node2D

## مركز إطلاق السيناريوهات الثلاثة للصراعات بين الفصائل الخمسة (2 في كل سيناريو).
## يتيح اختيار أي فصيلين من الفصائل الخمسة أو عكسهما أو تدويرهما والدخول مباشرة لأي من الساحتين الجديدتين في كل سيناريو.

const REGISTRY := preload("res://scripts/core/rts_conflict_registry.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const LANG := preload("res://scripts/core/rts_language.gd")

var _player_opt: OptionButton = null
var _rival_opt: OptionButton = null
var _player_preview: TextureRect = null
var _rival_preview: TextureRect = null
var _diff_opt: OptionButton = null
var _res_opt: OptionButton = null
var _ai_opt: OptionButton = null
var _pair_summary_lbl: Label = null
var _phase: float = 0.0


func _ready() -> void:
	_build_background()
	_build_ui()
	_refresh_pair_ui()


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * 0.45, TAU)
	queue_redraw()


func _build_background() -> void:
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -20
	add_child(bg_layer)

	var bg := ColorRect.new()
	bg.color = Color("#050B18")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_layer.add_child(bg)


func _draw() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var alpha: float = 0.04 + (sin(_phase) * 0.5 + 0.5) * 0.04
	var col := Color(0.0, 0.9, 1.0, alpha)
	var x: float = 0.0
	while x < vp.x:
		draw_line(Vector2(x, 0.0), Vector2(x, vp.y), col, 1.0)
		x += 64.0
	var y: float = 0.0
	while y < vp.y:
		draw_line(Vector2(0.0, y), Vector2(vp.x, y), col, 1.0)
		y += 64.0


func _build_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	var root := Control.new()
	root.name = "HubRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(root)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = DeusUiKit.C_PANEL_BG
	panel_style.border_color = DeusUiKit.C_ACCENT
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 18.0
	panel_style.content_margin_right = 18.0
	panel_style.content_margin_top = 12.0
	panel_style.content_margin_bottom = 12.0

	# الشريط العلوي: العنوان + أداة تبديل الفصيلين من بين الـ 5 + خيارات Skirmish
	var header := PanelContainer.new()
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 20.0
	header.offset_top = 14.0
	header.offset_right = -20.0
	header.offset_bottom = 172.0
	header.add_theme_stylebox_override("panel", panel_style)
	root.add_child(header)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 8)
	header.add_child(hv)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	hv.add_child(top_row)

	var title := Label.new()
	title.text = "⚔️ المسرح الخماسي الذكي (76×76) — جميع الفصائل الخمسة × 8 منشآت × 4 مسارات نصر"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(title, 18, DeusUiKit.C_ACCENT)
	top_row.add_child(title)

	var back_btn := Button.new()
	back_btn.name = "BackToMapButton"
	back_btn.text = "🗺️ العودة لخريطة القطاعات"
	back_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(back_btn, 12)
	back_btn.pressed.connect(func() -> void: FLOW.return_to_sector_map(get_tree()))
	top_row.add_child(back_btn)

	# صف تبديل الفصيلين
	var selector_row := HBoxContainer.new()
	selector_row.add_theme_constant_override("separation", 10)
	hv.add_child(selector_row)

	var lbl_p := Label.new()
	lbl_p.text = "فصيلك (القطاع ألفا):"
	DeusUiKit.style_label(lbl_p, 13, DeusUiKit.C_OK)
	selector_row.add_child(lbl_p)

	_player_preview = TextureRect.new()
	_player_preview.name = "HubPlayerHQPreview"
	_player_preview.custom_minimum_size = Vector2(36.0, 36.0)
	_player_preview.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_player_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	selector_row.add_child(_player_preview)

	_player_opt = OptionButton.new()
	_player_opt.name = "HubPlayerOption"
	_player_opt.focus_mode = Control.FOCUS_NONE
	_player_opt.custom_minimum_size = Vector2(210.0, 32.0)
	selector_row.add_child(_player_opt)

	var swap_btn := Button.new()
	swap_btn.name = "HubSwapButton"
	swap_btn.text = "⇄ عكس الفصيلين"
	swap_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(swap_btn, 12)
	swap_btn.pressed.connect(_on_swap_pressed)
	selector_row.add_child(swap_btn)

	var lbl_r := Label.new()
	lbl_r.text = "الغريم الرئيسي (بقية الـ 5 نشطون):"
	DeusUiKit.style_label(lbl_r, 13, DeusUiKit.C_DANGER)
	selector_row.add_child(lbl_r)

	_rival_preview = TextureRect.new()
	_rival_preview.name = "HubRivalHQPreview"
	_rival_preview.custom_minimum_size = Vector2(36.0, 36.0)
	_rival_preview.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_rival_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	selector_row.add_child(_rival_preview)

	_rival_opt = OptionButton.new()
	_rival_opt.name = "HubRivalOption"
	_rival_opt.focus_mode = Control.FOCUS_NONE
	_rival_opt.custom_minimum_size = Vector2(210.0, 32.0)
	selector_row.add_child(_rival_opt)

	var rotate_btn := Button.new()
	rotate_btn.name = "HubRotateButton"
	rotate_btn.text = "🎲 تدوير زوج من الـ 5"
	rotate_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(rotate_btn, 12)
	rotate_btn.pressed.connect(_on_rotate_pressed)
	selector_row.add_child(rotate_btn)

	_pair_summary_lbl = Label.new()
	_pair_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(_pair_summary_lbl, 12, DeusUiKit.C_TEXT_DIM)
	selector_row.add_child(_pair_summary_lbl)

	var factions: Array[Dictionary] = REGISTRY.get_all_factions()
	for i: int in range(factions.size()):
		var name_ar: String = str(factions[i].get("name_ar", ""))
		_player_opt.add_item(name_ar, i)
		_rival_opt.add_item(name_ar, i)
	_player_opt.item_selected.connect(_on_player_selected)
	_rival_opt.item_selected.connect(_on_rival_selected)

	# صف خيارات Skirmish (الصعوبة + الموارد + نمط AI)
	var skirm_row := HBoxContainer.new()
	skirm_row.name = "SkirmishOptionsRow"
	skirm_row.add_theme_constant_override("separation", 10)
	hv.add_child(skirm_row)

	var d_lbl := Label.new()
	d_lbl.text = LANG.pick("Difficulty:", "الصعوبة:")
	DeusUiKit.style_label(d_lbl, 12, DeusUiKit.C_ACCENT)
	skirm_row.add_child(d_lbl)

	_diff_opt = OptionButton.new()
	_diff_opt.name = "SkirmishDifficultyOption"
	_diff_opt.focus_mode = Control.FOCUS_NONE
	_diff_opt.custom_minimum_size = Vector2(150.0, 28.0)
	for ti: int in range(DIFFICULTY.TIERS.size()):
		_diff_opt.add_item(DIFFICULTY.get_label(ti), ti)
	_diff_opt.selected = REGISTRY.selected_difficulty
	_diff_opt.item_selected.connect(_on_skirmish_option_changed)
	skirm_row.add_child(_diff_opt)

	var r_lbl := Label.new()
	r_lbl.text = LANG.pick("Resources:", "الموارد:")
	DeusUiKit.style_label(r_lbl, 12, DeusUiKit.C_ACCENT)
	skirm_row.add_child(r_lbl)

	_res_opt = OptionButton.new()
	_res_opt.name = "SkirmishResourcesOption"
	_res_opt.focus_mode = Control.FOCUS_NONE
	_res_opt.custom_minimum_size = Vector2(150.0, 28.0)
	for ri: int in range(REGISTRY.RESOURCE_PRESET_ORDER.size()):
		var rk: String = REGISTRY.RESOURCE_PRESET_ORDER[ri]
		var rp: Dictionary = REGISTRY.RESOURCE_PRESETS[rk] as Dictionary
		_res_opt.add_item(LANG.pick(str(rp["label_en"]), str(rp["label_ar"])), ri)
	_res_opt.selected = maxi(0, REGISTRY.RESOURCE_PRESET_ORDER.find(REGISTRY.selected_resource_preset))
	_res_opt.item_selected.connect(_on_skirmish_option_changed)
	skirm_row.add_child(_res_opt)

	var a_lbl := Label.new()
	a_lbl.text = LANG.pick("AI Profile:", "نمط الخصم:")
	DeusUiKit.style_label(a_lbl, 12, DeusUiKit.C_ACCENT)
	skirm_row.add_child(a_lbl)

	_ai_opt = OptionButton.new()
	_ai_opt.name = "SkirmishAIProfileOption"
	_ai_opt.focus_mode = Control.FOCUS_NONE
	_ai_opt.custom_minimum_size = Vector2(150.0, 28.0)
	for ai_i: int in range(REGISTRY.AI_PROFILE_ORDER.size()):
		var ak: String = REGISTRY.AI_PROFILE_ORDER[ai_i]
		var ap: Dictionary = REGISTRY.AI_PROFILES[ak] as Dictionary
		_ai_opt.add_item(LANG.pick(str(ap["label_en"]), str(ap["label_ar"])), ai_i)
	_ai_opt.selected = maxi(0, REGISTRY.AI_PROFILE_ORDER.find(REGISTRY.selected_ai_profile))
	_ai_opt.item_selected.connect(_on_skirmish_option_changed)
	skirm_row.add_child(_ai_opt)

	# بطاقات السيناريوهات الثلاثة
	var cards_row := HBoxContainer.new()
	cards_row.name = "ScenariosRow"
	cards_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	cards_row.offset_left = 20.0
	cards_row.offset_top = 184.0
	cards_row.offset_right = -20.0
	cards_row.offset_bottom = -20.0
	cards_row.add_theme_constant_override("separation", 16)
	root.add_child(cards_row)

	for sc: Dictionary in REGISTRY.get_all_scenarios():
		cards_row.add_child(_make_scenario_card(sc))


func _make_scenario_card(sc: Dictionary) -> PanelContainer:
	var accent := Color.from_string(str(sc.get("accent_color", "#00D4FF")), DeusUiKit.C_ACCENT)
	var card := PanelContainer.new()
	card.name = "ScenarioCard_" + str(sc.get("id", ""))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.08, 0.16, 0.96)
	st.border_color = accent
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 18.0
	st.content_margin_right = 18.0
	st.content_margin_top = 16.0
	st.content_margin_bottom = 16.0
	card.add_theme_stylebox_override("panel", st)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var sub := Label.new()
	sub.text = str(sc.get("subtitle_ar", ""))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(sub, 12, accent)
	v.add_child(sub)

	var ttl := Label.new()
	ttl.text = str(sc.get("title_ar", ""))
	ttl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(ttl, 20, DeusUiKit.C_TEXT)
	v.add_child(ttl)

	var prem := Label.new()
	prem.text = str(sc.get("premise_ar", ""))
	prem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(prem, 12, DeusUiKit.C_TEXT_DIM)
	v.add_child(prem)

	var arenas: Array = sc.get("arenas", []) as Array
	for idx: int in range(arenas.size()):
		var ar: Dictionary = arenas[idx] as Dictionary
		var box := PanelContainer.new()
		var b_st := StyleBoxFlat.new()
		b_st.bg_color = Color(0.06, 0.11, 0.21, 0.88)
		b_st.border_color = Color.from_string(str(ar.get("accent_color", "#38BDF8")), accent)
		b_st.set_border_width_all(1)
		b_st.set_corner_radius_all(8)
		b_st.content_margin_left = 12.0
		b_st.content_margin_right = 12.0
		b_st.content_margin_top = 10.0
		b_st.content_margin_bottom = 10.0
		box.add_theme_stylebox_override("panel", b_st)
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(box)

		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 4)
		box.add_child(bv)

		var ar_ttl := Label.new()
		ar_ttl.text = "ساحة %d: %s" % [idx + 1, str(ar.get("title_ar", ""))]
		DeusUiKit.style_label(ar_ttl, 14, DeusUiKit.C_TEXT)
		bv.add_child(ar_ttl)

		var ar_desc := Label.new()
		ar_desc.text = str(ar.get("mechanic_summary_ar", ""))
		ar_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ar_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		DeusUiKit.style_label(ar_desc, 12, DeusUiKit.C_TEXT_DIM)
		bv.add_child(ar_desc)

		var launch_btn := Button.new()
		launch_btn.name = "Launch_%s_%d" % [str(sc.get("id", "")), idx]
		launch_btn.text = "▶ خوض المعركة في الساحة %d (بالفصيلين المختارين)" % (idx + 1)
		launch_btn.focus_mode = Control.FOCUS_NONE
		DeusUiKit.style_button(launch_btn, 12)
		var sc_id: String = str(sc.get("id", ""))
		var sc_path: String = str(sc.get("scene_path", ""))
		launch_btn.pressed.connect(func() -> void: _launch_scenario(sc_id, idx, sc_path, false))
		bv.add_child(launch_btn)

	var def_p: String = str(sc.get("default_player", "gaia")).to_upper()
	var def_r: String = str(sc.get("default_rival", "oracle")).to_upper()
	var def_btn := Button.new()
	def_btn.name = "LaunchDefault_%s" % str(sc.get("id", ""))
	def_btn.text = "⚡ إطلاق المواجهة الافتراضية (%s ضد %s)" % [def_p, def_r]
	def_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(def_btn, 12)
	var sc_id_d: String = str(sc.get("id", ""))
	var sc_path_d: String = str(sc.get("scene_path", ""))
	def_btn.pressed.connect(func() -> void: _launch_scenario(sc_id_d, 0, sc_path_d, true))
	v.add_child(def_btn)

	return card


func _refresh_pair_ui() -> void:
	var ids: Array[String] = REGISTRY.get_faction_ids()
	var p_idx: int = maxi(0, ids.find(REGISTRY.selected_player_faction))
	var r_idx: int = maxi(0, ids.find(REGISTRY.selected_rival_faction))
	if _player_opt != null:
		_player_opt.selected = p_idx
	if _rival_opt != null:
		_rival_opt.selected = r_idx
	if _player_preview != null:
		var pf: Dictionary = REGISTRY.get_faction(REGISTRY.selected_player_faction)
		var ps: String = str(pf.get("hq_sprite", ""))
		_player_preview.texture = load(ps) as Texture2D if ResourceLoader.exists(ps) else null
	if _rival_preview != null:
		var rf: Dictionary = REGISTRY.get_faction(REGISTRY.selected_rival_faction)
		var rs: String = str(rf.get("hq_sprite", ""))
		_rival_preview.texture = load(rs) as Texture2D if ResourceLoader.exists(rs) else null
	if _pair_summary_lbl != null:
		_pair_summary_lbl.text = "المواجهة النشطة: %s ⚔️ %s" % [
			REGISTRY.selected_player_faction.to_upper(),
			REGISTRY.selected_rival_faction.to_upper(),
		]


func _on_player_selected(idx: int) -> void:
	var ids: Array[String] = REGISTRY.get_faction_ids()
	if idx >= 0 and idx < ids.size():
		REGISTRY.configure_match(REGISTRY.selected_scenario_id, REGISTRY.selected_arena_index, ids[idx], REGISTRY.selected_rival_faction)
		REGISTRY.has_pending_launch = false
		_refresh_pair_ui()


func _on_rival_selected(idx: int) -> void:
	var ids: Array[String] = REGISTRY.get_faction_ids()
	if idx >= 0 and idx < ids.size():
		REGISTRY.configure_match(REGISTRY.selected_scenario_id, REGISTRY.selected_arena_index, REGISTRY.selected_player_faction, ids[idx])
		REGISTRY.has_pending_launch = false
		_refresh_pair_ui()


func _on_swap_pressed() -> void:
	REGISTRY.swap_active_factions()
	_refresh_pair_ui()


func _on_rotate_pressed() -> void:
	REGISTRY.rotate_next_pair(REGISTRY.selected_player_faction, REGISTRY.selected_rival_faction)
	_refresh_pair_ui()


func _on_skirmish_option_changed(_idx: int) -> void:
	var d_idx: int = _diff_opt.selected if _diff_opt != null else 1
	var r_idx: int = _res_opt.selected if _res_opt != null else 0
	var a_idx: int = _ai_opt.selected if _ai_opt != null else 0
	var r_id: String = REGISTRY.RESOURCE_PRESET_ORDER[clampi(r_idx, 0, REGISTRY.RESOURCE_PRESET_ORDER.size() - 1)]
	var a_id: String = REGISTRY.AI_PROFILE_ORDER[clampi(a_idx, 0, REGISTRY.AI_PROFILE_ORDER.size() - 1)]
	REGISTRY.configure_skirmish_options(d_idx, r_id, a_id)


func _launch_scenario(scenario_id: String, arena_idx: int, scene_path: String, use_defaults: bool) -> void:
	var sc: Dictionary = REGISTRY.get_scenario(scenario_id)
	var p_fid: String = str(sc.get("default_player", "gaia")) if use_defaults else REGISTRY.selected_player_faction
	var r_fid: String = str(sc.get("default_rival", "oracle")) if use_defaults else REGISTRY.selected_rival_faction
	REGISTRY.configure_match(scenario_id, arena_idx, p_fid, r_fid)
	FLOW.go_to_scene(get_tree(), scene_path)
