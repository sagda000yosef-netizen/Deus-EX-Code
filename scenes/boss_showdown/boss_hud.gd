class_name BossHud
extends CanvasLayer
## Cyber battle HUD for Rogue Mecha-Rex Showdown (Hero stats, Boss Phase Bar, 8-Weapon Arsenal).

signal weapon_picked(idx: int)
signal jump_pressed
signal dash_pressed
signal move_vec_changed(dir: Vector2)
signal pause_toggled
signal mute_toggled
signal rematch_requested
signal exit_requested

const LANG := preload("res://scripts/core/rts_language.gd")
const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const TEXTS := preload("res://scenes/boss_showdown/boss_showdown_texts.gd")
const WEAPON_CATALOG := preload("res://scenes/boss_showdown/boss_weapon_catalog.gd")
const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")


class BossTouchJoystick:
	extends Control

	signal stick_changed(dir: Vector2)

	var max_radius: float = 46.0
	var _dragging: bool = false
	var _touch_index: int = -1
	var _knob_offset: Vector2 = Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(138.0, 138.0)

	func _exit_tree() -> void:
		_reset_stick()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
			_reset_stick()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed and _touch_index == -1:
				_touch_index = st.index
				_dragging = true
				_update_stick(st.position)
				accept_event()
			elif not st.pressed and st.index == _touch_index:
				_reset_stick()
				accept_event()
		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			if _dragging and sd.index == _touch_index:
				_update_stick(sd.position)
				accept_event()
		elif event is InputEventMouseButton:
			if event.device == InputEvent.DEVICE_ID_EMULATION or _touch_index != -1:
				return
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true
					_update_stick(mb.position)
					accept_event()
				elif _dragging:
					_reset_stick()
					accept_event()
		elif event is InputEventMouseMotion and _dragging:
			if event.device == InputEvent.DEVICE_ID_EMULATION or _touch_index != -1:
				return
			var mm := event as InputEventMouseMotion
			_update_stick(mm.position)
			accept_event()

	func _update_stick(local_pos: Vector2) -> void:
		var center: Vector2 = size * 0.5
		_knob_offset = (local_pos - center).limit_length(max_radius)
		stick_changed.emit(_knob_offset / maxf(max_radius, 1.0))
		queue_redraw()

	func _reset_stick() -> void:
		_dragging = false
		_touch_index = -1
		_knob_offset = Vector2.ZERO
		stick_changed.emit(Vector2.ZERO)
		queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var ring_col: Color = Color("#00F5D4") if not _dragging else Color("#FFD93D")
		draw_circle(center, max_radius + 14.0, Color(0.05, 0.08, 0.16, 0.72))
		draw_arc(center, max_radius + 14.0, 0.0, TAU, 36, ring_col, 2.4, true)
		var knob_pos: Vector2 = center + _knob_offset
		draw_circle(knob_pos, 22.0, Color(0.0, 0.96, 0.83, 0.35 if not _dragging else 0.52))
		draw_arc(knob_pos, 22.0, 0.0, TAU, 24, ring_col, 2.4, true)
		draw_circle(knob_pos, 7.0, Color.WHITE)

const UI_DIR: String = "res://assets/boss_showdown/ui/"
const BG_PANEL := Color(0.05, 0.08, 0.16, 0.88)
const CARD_BG := Color(0.10, 0.14, 0.26, 0.94)
const CARD_ACTIVE := Color(0.16, 0.28, 0.44, 0.98)
const COLOR_CYAN := Color("#00F5D4")
const COLOR_CORAL := Color("#FF595E")
const COLOR_GOLD := Color("#FFD93D")
const COLOR_PURPLE := Color("#E879F9")

var _font: Font = null
var _root: Control = null
var _hero_hp_bar: ProgressBar = null
var _hero_hp_lbl: Label = null
var _hero_en_bar: ProgressBar = null
var _hero_en_lbl: Label = null
var _shield_lbl: Label = null
var _dash_lbl: Label = null

var _boss_name_lbl: Label = null
var _boss_hp_bar: ProgressBar = null
var _boss_hp_lbl: Label = null
var _boss_status_lbl: Label = null

var _lang_btn: Button = null
var _touch_toggle_btn: Button = null
var _pause_btn: Button = null
var _mute_btn: Button = null
var _exit_btn: Button = null
var _hint_lbl: Label = null
var _banner_lbl: Label = null
var _mobile_panel: HBoxContainer = null

var _weapon_cards: Array[Dictionary] = []
var _end_overlay: Control = null
var _end_title: Label = null
var _end_desc: Label = null
var _paused_overlay: Control = null
var _paused_lbl: Label = null
var _banner_tween: Tween = null
var _is_muted_state: bool = false
var _last_dash_cd: float = 0.0


func _ready() -> void:
	_font = UI_KIT.arabic_font()
	_build_ui()
	LANG.subscribe(_on_language_changed)
	_refresh_texts()


func _exit_tree() -> void:
	LANG.unsubscribe(_on_language_changed)
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()


func set_muted_state(muted: bool) -> void:
	_is_muted_state = muted
	if _mute_btn != null:
		_mute_btn.text = "🔇" if _is_muted_state else "🔊"


func update_hero_stats(
	hp: float, max_hp: float, energy: float, max_energy: float, shield_sec: float, dash_cd: float
) -> void:
	_last_dash_cd = dash_cd
	if _hero_hp_bar != null:
		_hero_hp_bar.max_value = max_hp
		_hero_hp_bar.value = hp
		_hero_hp_lbl.text = "%d / %d" % [int(round(hp)), int(round(max_hp))]
	if _hero_en_bar != null:
		_hero_en_bar.max_value = max_energy
		_hero_en_bar.value = energy
		_hero_en_lbl.text = "%d / %d" % [int(floor(energy)), int(round(max_energy))]
	if _shield_lbl != null:
		_shield_lbl.visible = shield_sec > 0.0
		_shield_lbl.text = "🛡️ %.1fs" % shield_sec
	if _dash_lbl != null:
		_dash_lbl.text = (
			TEXTS.tr_key("boss_dash_ready") if dash_cd <= 0.05 else "⚡ %.1fs" % dash_cd
		)


func update_boss_stats(
	hp: float, max_hp: float, phase: int, cryo_sec: float, stun_sec: float
) -> void:
	if _boss_hp_bar != null:
		_boss_hp_bar.max_value = max_hp
		_boss_hp_bar.value = hp
		_boss_hp_lbl.text = "%d / %d" % [int(ceil(hp)), int(round(max_hp))]
	if _boss_status_lbl != null:
		var tags: Array[String] = ["P%d" % phase]
		if cryo_sec > 0.0:
			tags.append("❄️ %.1fs" % cryo_sec)
		if stun_sec > 0.0:
			tags.append("⚡ %.1fs" % stun_sec)
		_boss_status_lbl.text = " | ".join(tags)


func update_weapons(selected_idx: int, cooldowns: Array[float], energy: float) -> void:
	for i: int in range(_weapon_cards.size()):
		var entry: Dictionary = _weapon_cards[i]
		var btn := entry["btn"] as Button
		var cd_lbl := entry["cd_lbl"] as Label
		var cost: float = float(entry["energy"])
		var cd: float = cooldowns[i] if i < cooldowns.size() else 0.0
		var is_sel: bool = i == selected_idx
		var can_use: bool = energy >= cost and cd <= 0.02
		var border: Color = COLOR_CYAN if is_sel else (COLOR_GOLD if can_use else COLOR_CORAL)
		var bg: Color = CARD_ACTIVE if is_sel else CARD_BG
		btn.add_theme_stylebox_override("normal", _make_box(bg, border, 12, 3 if is_sel else 2))
		btn.modulate = Color.WHITE if can_use else Color(0.68, 0.72, 0.80, 0.90)
		cd_lbl.visible = cd > 0.05
		if cd > 0.05:
			cd_lbl.text = "%.1fs" % cd


func show_banner(text: String, col: Color = COLOR_GOLD) -> void:
	if _banner_lbl == null:
		return
	_banner_lbl.text = text
	_banner_lbl.add_theme_color_override("font_color", col)
	_banner_lbl.visible = true
	_banner_lbl.modulate.a = 1.0
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_interval(1.6)
	_banner_tween.tween_property(_banner_lbl, "modulate:a", 0.0, 0.4)


func set_paused_ui(is_paused: bool) -> void:
	if _paused_overlay != null:
		_paused_overlay.visible = is_paused


func show_end_screen(victory: bool) -> void:
	if _end_overlay == null:
		return
	_end_overlay.visible = true
	if victory:
		_end_title.text = TEXTS.tr_key("boss_victory_title")
		_end_title.add_theme_color_override("font_color", COLOR_CYAN)
		_end_desc.text = TEXTS.tr_key("boss_victory_desc")
	else:
		_end_title.text = TEXTS.tr_key("boss_defeat_title")
		_end_title.add_theme_color_override("font_color", COLOR_CORAL)
		_end_desc.text = TEXTS.tr_key("boss_defeat_desc")


func hide_end_screen() -> void:
	if _end_overlay != null:
		_end_overlay.visible = false


func toggle_touch_controls() -> void:
	if _mobile_panel != null:
		_mobile_panel.visible = not _mobile_panel.visible


func _on_language_changed() -> void:
	_refresh_texts()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "BossHudRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_hero_panel(_root)
	_build_boss_panel(_root)
	_build_top_right_controls(_root)
	_build_weapon_dock(_root)
	_build_mobile_controls(_root)
	_build_overlays(_root)


func _build_hero_panel(root_ctrl: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.offset_left = 14.0
	panel.offset_top = 12.0
	panel.custom_minimum_size = Vector2(268.0, 0.0)
	panel.add_theme_stylebox_override("panel", _make_box(BG_PANEL, COLOR_CYAN, 14, 2))
	root_ctrl.add_child(panel)

	var col := _wrap_margin(panel, 10, 8)
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 6)
	col.add_child(hp_row)
	hp_row.add_child(_make_icon(UI_DIR + "cyber_icon_heart.png", 26))
	_hero_hp_bar = _make_bar(Color("#EF4444"), 150.0)
	hp_row.add_child(_hero_hp_bar)
	_hero_hp_lbl = _make_label("100", 13, Color.WHITE)
	hp_row.add_child(_hero_hp_lbl)

	var en_row := HBoxContainer.new()
	en_row.add_theme_constant_override("separation", 6)
	col.add_child(en_row)
	en_row.add_child(_make_icon(UI_DIR + "cyber_icon_energy.png", 26))
	_hero_en_bar = _make_bar(COLOR_CYAN, 150.0)
	en_row.add_child(_hero_en_bar)
	_hero_en_lbl = _make_label("100", 13, COLOR_CYAN)
	en_row.add_child(_hero_en_lbl)

	var st_row := HBoxContainer.new()
	st_row.add_theme_constant_override("separation", 10)
	col.add_child(st_row)
	_dash_lbl = _make_label("", 12, COLOR_GOLD)
	st_row.add_child(_dash_lbl)
	_shield_lbl = _make_label("", 12, COLOR_CYAN)
	_shield_lbl.visible = false
	st_row.add_child(_shield_lbl)


func _build_boss_panel(root_ctrl: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 300.0
	panel.offset_right = -360.0
	panel.offset_top = 12.0
	panel.add_theme_stylebox_override("panel", _make_box(BG_PANEL, COLOR_PURPLE, 14, 2))
	root_ctrl.add_child(panel)

	var col := _wrap_margin(panel, 12, 8)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	top.add_child(_make_icon(UI_DIR + "cyber_icon_dna.png", 26))
	_boss_name_lbl = _make_label("", 15, COLOR_GOLD)
	_boss_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_boss_name_lbl)
	_boss_status_lbl = _make_label("P1", 13, COLOR_CYAN)
	top.add_child(_boss_status_lbl)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 8)
	col.add_child(bar_row)
	_boss_hp_bar = _make_bar(COLOR_PURPLE, 260.0)
	_boss_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_row.add_child(_boss_hp_bar)
	_boss_hp_lbl = _make_label("2400", 13, Color.WHITE)
	bar_row.add_child(_boss_hp_lbl)

	_banner_lbl = _make_label("", 22, COLOR_GOLD)
	_banner_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner_lbl.offset_top = 96.0
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.visible = false
	root_ctrl.add_child(_banner_lbl)


func _build_top_right_controls(root_ctrl: Control) -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_top = 12.0
	row.offset_right = -14.0
	row.add_theme_constant_override("separation", 6)
	root_ctrl.add_child(row)

	_touch_toggle_btn = _make_btn("", COLOR_CYAN, Vector2(70.0, 42.0))
	_touch_toggle_btn.name = "TouchPadToggleButton"
	_touch_toggle_btn.pressed.connect(toggle_touch_controls)
	row.add_child(_touch_toggle_btn)

	_lang_btn = _make_btn("🌐", COLOR_CYAN, Vector2(54.0, 42.0))
	_lang_btn.name = "BossLangToggleButton"
	_lang_btn.pressed.connect(func() -> void: LANG.toggle_lang(true))
	row.add_child(_lang_btn)

	_pause_btn = _make_btn("", COLOR_CYAN, Vector2(44.0, 42.0))
	var pause_path: String = UI_DIR + "cyber_icon_pause.png"
	if ResourceLoader.exists(pause_path):
		_pause_btn.icon = load(pause_path) as Texture2D
	_pause_btn.expand_icon = true
	_pause_btn.pressed.connect(func() -> void: pause_toggled.emit())
	row.add_child(_pause_btn)

	_mute_btn = _make_btn("🔊", COLOR_GOLD, Vector2(46.0, 42.0))
	_mute_btn.pressed.connect(func() -> void: mute_toggled.emit())
	row.add_child(_mute_btn)

	_exit_btn = _make_btn("", COLOR_CORAL, Vector2(118.0, 42.0))
	_exit_btn.name = "BossExitButton"
	_exit_btn.pressed.connect(func() -> void: exit_requested.emit())
	row.add_child(_exit_btn)


func _build_weapon_dock(root_ctrl: Control) -> void:
	var dock := CenterContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_top = -114.0
	dock.offset_bottom = -8.0
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(dock)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	dock.add_child(vbox)

	_hint_lbl = _make_label("", 12, Color(0.88, 0.94, 1.0))
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_hint_lbl)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box(BG_PANEL, COLOR_CYAN, 16, 2))
	vbox.add_child(panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_right", 8)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(pad)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	pad.add_child(row)

	for i: int in range(WEAPON_CATALOG.get_count()):
		var wpn: Dictionary = WEAPON_CATALOG.get_weapon(i)
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(78.0, 74.0)
		btn.add_theme_stylebox_override("normal", _make_box(CARD_BG, COLOR_CYAN, 12, 2))
		btn.add_theme_stylebox_override("hover", _make_box(CARD_ACTIVE, COLOR_GOLD, 12, 2))
		var idx_copy: int = i
		btn.pressed.connect(func() -> void: weapon_picked.emit(idx_copy))

		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		btn.add_child(box)

		var top_row := HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(top_row)
		top_row.add_child(_make_label("[%d]" % (i + 1), 10, COLOR_GOLD))
		var cost: int = int(wpn["energy"])
		if cost > 0:
			top_row.add_child(_make_label(" %d⚡" % cost, 10, COLOR_CYAN))

		var icon := _make_icon(str(wpn["tex"]), 38)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(icon)

		var wname_lbl := _make_label("", 10, Color.WHITE)
		wname_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(wname_lbl)

		var cd_lbl := _make_label("", 13, COLOR_CORAL)
		cd_lbl.set_anchors_preset(Control.PRESET_CENTER)
		cd_lbl.visible = false
		btn.add_child(cd_lbl)

		row.add_child(btn)
		_weapon_cards.append(
			{
				"btn": btn,
				"name_lbl": wname_lbl,
				"name_key": str(wpn["name_key"]),
				"cd_lbl": cd_lbl,
				"energy": float(wpn["energy"]),
			}
		)


func _build_mobile_controls(root_ctrl: Control) -> void:
	_mobile_panel = HBoxContainer.new()
	_mobile_panel.name = "MobileTouchPad"
	_mobile_panel.visible = PLATFORM.is_mobile() or PLATFORM.is_touch_ui_enabled()
	_mobile_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_mobile_panel.offset_left = 16.0
	_mobile_panel.offset_top = -156.0
	_mobile_panel.offset_right = 236.0
	_mobile_panel.offset_bottom = -14.0
	_mobile_panel.add_theme_constant_override("separation", 10)
	_mobile_panel.alignment = BoxContainer.ALIGNMENT_END
	root_ctrl.add_child(_mobile_panel)

	var joy := BossTouchJoystick.new()
	joy.name = "BossTouchJoystick"
	joy.stick_changed.connect(func(d: Vector2) -> void: move_vec_changed.emit(d))
	_mobile_panel.add_child(joy)

	var act_col := VBoxContainer.new()
	act_col.add_theme_constant_override("separation", 8)
	act_col.alignment = BoxContainer.ALIGNMENT_END
	_mobile_panel.add_child(act_col)

	var jump_btn := _make_btn("⬆", COLOR_CYAN, Vector2(56.0, 52.0))
	jump_btn.pressed.connect(func() -> void: jump_pressed.emit())
	act_col.add_child(jump_btn)

	var dash_btn := _make_btn("⚡", COLOR_GOLD, Vector2(56.0, 52.0))
	dash_btn.pressed.connect(func() -> void: dash_pressed.emit())
	act_col.add_child(dash_btn)


func _build_overlays(root_ctrl: Control) -> void:
	_paused_overlay = ColorRect.new()
	_paused_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paused_overlay.color = Color(0.02, 0.04, 0.08, 0.65)
	_paused_overlay.visible = false
	root_ctrl.add_child(_paused_overlay)

	_paused_lbl = _make_label("PAUSED ⏸", 34, COLOR_CYAN)
	_paused_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_paused_overlay.add_child(_paused_lbl)

	_end_overlay = ColorRect.new()
	_end_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.color = Color(0.02, 0.04, 0.10, 0.78)
	_end_overlay.visible = false
	root_ctrl.add_child(_end_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.add_child(cc)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(460.0, 240.0)
	frame.add_theme_stylebox_override("panel", _make_box(BG_PANEL, COLOR_CYAN, 20, 3))
	cc.add_child(frame)

	var vb := _wrap_margin(frame, 22, 18)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_end_title = _make_label("", 26, COLOR_CYAN)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_end_title)

	_end_desc = _make_label("", 16, Color.WHITE)
	_end_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_end_desc)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	vb.add_child(btns)

	var retry_btn := _make_btn("", COLOR_CYAN, Vector2(180.0, 44.0))
	retry_btn.name = "RetryBtn"
	retry_btn.pressed.connect(func() -> void: rematch_requested.emit())
	btns.add_child(retry_btn)

	var park_btn := _make_btn("", COLOR_GOLD, Vector2(180.0, 44.0))
	park_btn.name = "ParkBtn"
	park_btn.pressed.connect(func() -> void: exit_requested.emit())
	btns.add_child(park_btn)


func _refresh_texts() -> void:
	if _boss_name_lbl != null:
		_boss_name_lbl.text = TEXTS.tr_key("boss_rex_name")
	if _touch_toggle_btn != null:
		_touch_toggle_btn.text = TEXTS.tr_key("boss_touch_btn")
	if _exit_btn != null:
		_exit_btn.text = TEXTS.tr_key("boss_exit_btn")
	if _mute_btn != null:
		_mute_btn.text = "🔇" if _is_muted_state else "🔊"
	if _hint_lbl != null:
		_hint_lbl.text = TEXTS.tr_key("boss_controls_hint")
	if _paused_lbl != null:
		_paused_lbl.text = TEXTS.tr_key("boss_paused")
	if _dash_lbl != null and _last_dash_cd <= 0.05:
		_dash_lbl.text = TEXTS.tr_key("boss_dash_ready")
	for entry: Dictionary in _weapon_cards:
		var lbl := entry["name_lbl"] as Label
		lbl.text = TEXTS.tr_key(str(entry["name_key"]))
	if _end_overlay != null:
		var retry_btn := _end_overlay.find_child("RetryBtn", true, false) as Button
		var park_btn := _end_overlay.find_child("ParkBtn", true, false) as Button
		if retry_btn != null:
			retry_btn.text = TEXTS.tr_key("boss_rematch_btn")
		if park_btn != null:
			park_btn.text = TEXTS.tr_key("boss_return_btn")


func _wrap_margin(panel: PanelContainer, mx: int, my: int) -> VBoxContainer:
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", mx)
	pad.add_theme_constant_override("margin_right", mx)
	pad.add_theme_constant_override("margin_top", my)
	pad.add_theme_constant_override("margin_bottom", my)
	panel.add_child(pad)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pad.add_child(vb)
	return vb


func _make_icon(path: String, size_px: int) -> TextureRect:
	var tr := TextureRect.new()
	if ResourceLoader.exists(path):
		tr.texture = load(path) as Texture2D
	tr.custom_minimum_size = Vector2(float(size_px), float(size_px))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _make_bar(fill_col: Color, min_w: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(min_w, 16.0)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.11, 0.20)
	bg.set_corner_radius_all(6)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _make_label(txt: String, size_px: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	if _font != null:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 0.92))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _make_btn(txt: String, accent: Color, min_sz: Vector2) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = min_sz
	if _font != null:
		btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _make_box(CARD_BG, accent, 10, 2))
	btn.add_theme_stylebox_override("hover", _make_box(CARD_ACTIVE, COLOR_GOLD, 10, 2))
	return btn


func _make_box(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb
