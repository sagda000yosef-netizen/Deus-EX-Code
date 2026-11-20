class_name OlympicScoreboardHUD
extends CanvasLayer

## Slim, de-cluttered Stage 1 Broadcast HUD (44px high) strictly displaying Team 0 vs Team 1
## and the central countdown clock without obstructing the stadium.

const HUD_BG_COLOR: Color = Color(0.051, 0.075, 0.133, 0.86)
const CLOCK_BORDER_COLOR: Color = Color(0.28, 0.78, 0.96, 0.80)
const CRITICAL_CLOCK_COLOR: Color = Color(1.0, 0.65, 0.15)
const CYBERFORGE_ASSETS := preload("res://core/cyberforge_assets.gd")

var _root_control: Control
var _top_hbox: HBoxContainer
var _left_wings_box: HBoxContainer
var _right_wings_box: HBoxContainer
var _clock_panel: PanelContainer
var _clock_label: Label

var _result_banner: PanelContainer
var _result_title_label: Label
var _result_detail_label: Label

var _team_cards: Dictionary = {}
var _team_featured_unit: Dictionary = {}
var _unit_records: Dictionary = {}
var _clock_urgent: bool = false
var _urgent_pulse_time: float = 0.0


func _ready() -> void:
	layer = 10
	_build_hud_tree()
	_connect_telemetry()
	update_timer_display(120)


func _process(delta: float) -> void:
	if _clock_urgent and _clock_label != null:
		_urgent_pulse_time += delta * 5.0
		var pulse_mix: float = 0.5 + 0.5 * sin(_urgent_pulse_time)
		_clock_label.add_theme_color_override(
			"font_color",
			CRITICAL_CLOCK_COLOR.lerp(Color(1.0, 0.92, 0.55), pulse_mix)
		)


func _build_hud_tree() -> void:
	_root_control = Control.new()
	_root_control.name = "ScoreboardRoot"
	_root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_control)

	var top_margin: MarginContainer = MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.offset_top = 8.0
	top_margin.offset_bottom = 52.0
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_control.add_child(top_margin)

	_top_hbox = HBoxContainer.new()
	_top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_hbox.add_theme_constant_override("separation", 10)
	_top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(_top_hbox)

	_left_wings_box = HBoxContainer.new()
	_left_wings_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_hbox.add_child(_left_wings_box)

	_build_central_clock()
	_top_hbox.add_child(_clock_panel)

	_right_wings_box = HBoxContainer.new()
	_right_wings_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_hbox.add_child(_right_wings_box)

	# Strictly 1v1 in Stage 1: Team 0 (Left) vs Team 1 (Right)
	_ensure_team_card(0)
	_ensure_team_card(1)

	_build_result_banner()


func _build_central_clock() -> void:
	_clock_panel = PanelContainer.new()
	_clock_panel.custom_minimum_size = Vector2(126.0, 42.0)
	_clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_panel.add_theme_stylebox_override("panel", _make_panel_style(CLOCK_BORDER_COLOR, 14))

	_clock_label = Label.new()
	_clock_label.text = "02:00"
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clock_label.add_theme_font_size_override("font_size", 20)
	_clock_label.add_theme_color_override("font_color", Color.WHITE)
	_clock_panel.add_child(_clock_label)


func _build_result_banner() -> void:
	_result_banner = PanelContainer.new()
	_result_banner.set_anchors_preset(Control.PRESET_CENTER)
	_result_banner.offset_left = -260.0
	_result_banner.offset_right = 260.0
	_result_banner.offset_top = -62.0
	_result_banner.offset_bottom = 62.0
	_result_banner.pivot_offset = Vector2(260.0, 62.0)
	_result_banner.visible = false
	_result_banner.modulate.a = 0.0
	_result_banner.scale = Vector2(0.86, 0.86)
	_result_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(1.0, 0.82, 0.25), 18))
	_root_control.add_child(_result_banner)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_banner.add_child(vbox)

	_result_title_label = Label.new()
	_result_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title_label.add_theme_font_size_override("font_size", 20)
	_result_title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	vbox.add_child(_result_title_label)

	_result_detail_label = Label.new()
	_result_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_detail_label.add_theme_font_size_override("font_size", 13)
	_result_detail_label.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	vbox.add_child(_result_detail_label)


func _ensure_team_card(team_id: int) -> Dictionary:
	if team_id != 0 and team_id != 1:
		return {}
	if _team_cards.has(team_id):
		return _team_cards[team_id] as Dictionary

	var colors: Dictionary = TeamPalette.get_team_colors(team_id)
	var primary: Color = colors["primary"] as Color
	var secondary: Color = colors["secondary"] as Color
	var glow: Color = colors["glow"] as Color

	var card_panel: PanelContainer = PanelContainer.new()
	card_panel.custom_minimum_size = Vector2(284.0, 42.0)
	card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_panel.add_theme_stylebox_override("panel", _make_panel_style(primary, 14))

	var target_container: HBoxContainer = _left_wings_box if team_id == 0 else _right_wings_box
	target_container.add_child(card_panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 8)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_panel.add_child(hbox)

	var portrait_tex: Texture2D = CYBERFORGE_ASSETS.load_texture(
		CYBERFORGE_ASSETS.CHAR_PLAYER_AVATAR if team_id == 0 else CYBERFORGE_ASSETS.CHAR_RIVAL_FULL
	)
	if portrait_tex != null:
		var portrait_rect: TextureRect = TextureRect.new()
		portrait_rect.texture = portrait_tex
		portrait_rect.custom_minimum_size = Vector2(32.0, 32.0)
		portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(portrait_rect)

	var avatar_label: Label = Label.new()
	var role_tag: String = "اللاعب" if team_id == 0 else "المنافس"
	avatar_label.text = "T%d %s • ARCHITECT" % [team_id, role_tag]
	avatar_label.custom_minimum_size = Vector2(110.0, 0.0)
	avatar_label.add_theme_font_size_override("font_size", 11)
	avatar_label.add_theme_color_override("font_color", glow)
	hbox.add_child(avatar_label)

	var sync_bar: ProgressBar = ProgressBar.new()
	sync_bar.min_value = 0.0
	sync_bar.max_value = 100.0
	sync_bar.value = 100.0
	sync_bar.show_percentage = false
	sync_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sync_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sync_bar.custom_minimum_size = Vector2(68.0, 8.0)
	sync_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sync_bar.add_theme_stylebox_override("background", _make_bar_style(Color(0.10, 0.14, 0.22, 0.95), 4))
	sync_bar.add_theme_stylebox_override("fill", _make_bar_style(primary.lerp(secondary, 0.25), 4))
	hbox.add_child(sync_bar)

	var score_label: Label = Label.new()
	score_label.text = "0"
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.custom_minimum_size = Vector2(36.0, 0.0)
	score_label.pivot_offset = Vector2(18.0, 12.0)
	score_label.add_theme_font_size_override("font_size", 18)
	score_label.add_theme_color_override("font_color", Color.WHITE)
	hbox.add_child(score_label)

	var card_data: Dictionary = {
		"panel": card_panel,
		"score_label": score_label,
		"avatar_label": avatar_label,
		"sync_bar": sync_bar,
		"last_score": 0,
	}
	_team_cards[team_id] = card_data
	return card_data


func _make_panel_style(border_col: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = HUD_BG_COLOR
	style.border_color = border_col
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _make_bar_style(fill_col: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill_col
	style.set_corner_radius_all(radius)
	return style


func _connect_telemetry() -> void:
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus == null:
		return
	bus.connect("unit_registered", _on_unit_registered)
	bus.connect("unit_sync_changed", _on_unit_sync_changed)
	bus.connect("unit_standby_toggled", _on_unit_standby_toggled)
	bus.connect("team_total_score_changed", _on_team_total_score_changed)
	bus.connect("match_timer_tick", _on_match_timer_tick)
	bus.connect("match_ended", _on_match_ended)


func _on_unit_registered(unit_id: String, team_id: int, avatar_id: String) -> void:
	if team_id != 0 and team_id != 1:
		return
	_ensure_team_card(team_id)
	var existing: Dictionary = _unit_records.get(unit_id, {}) as Dictionary
	_unit_records[unit_id] = {
		"team_id": team_id,
		"avatar_id": avatar_id,
		"sync": float(existing.get("sync", 100.0)),
		"max_sync": float(existing.get("max_sync", 100.0)),
		"is_standby": bool(existing.get("is_standby", false)),
	}
	if not _team_featured_unit.has(team_id):
		_team_featured_unit[team_id] = unit_id
	_refresh_team_subbar(team_id)


func _on_unit_sync_changed(unit_id: String, current_sync: float, max_sync: float) -> void:
	if not _unit_records.has(unit_id):
		return
	var record: Dictionary = _unit_records[unit_id] as Dictionary
	record["sync"] = current_sync
	record["max_sync"] = maxf(max_sync, 1.0)
	var t_id: int = int(record.get("team_id", 0))
	if str(_team_featured_unit.get(t_id, "")) == unit_id:
		_refresh_team_subbar(t_id)


func _on_unit_standby_toggled(unit_id: String, is_standby: bool) -> void:
	if not _unit_records.has(unit_id):
		return
	var record: Dictionary = _unit_records[unit_id] as Dictionary
	record["is_standby"] = is_standby
	var t_id: int = int(record.get("team_id", 0))
	if str(_team_featured_unit.get(t_id, "")) == unit_id:
		_refresh_team_subbar(t_id)


func _on_team_total_score_changed(team_id: int, total_score: int) -> void:
	if team_id != 0 and team_id != 1:
		return
	var card: Dictionary = _ensure_team_card(team_id)
	if card.is_empty():
		return
	var score_label: Label = card["score_label"] as Label
	var prev_score: int = int(card.get("last_score", 0))
	card["last_score"] = total_score
	score_label.text = str(total_score)

	if total_score > prev_score:
		var tween: Tween = create_tween()
		tween.tween_property(score_label, "scale", Vector2(1.26, 1.26), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(score_label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE)


func _on_match_timer_tick(seconds_left: int) -> void:
	update_timer_display(seconds_left)
	if seconds_left > 1 and _result_banner != null and _result_banner.visible:
		_result_banner.visible = false
		_result_banner.modulate.a = 0.0


func update_timer_display(seconds_left: int) -> void:
	if _clock_label == null:
		return
	_clock_label.text = MatchManager.format_time(seconds_left)
	_clock_urgent = seconds_left < 15 and seconds_left > 0
	if not _clock_urgent:
		_clock_label.add_theme_color_override("font_color", Color.WHITE)


func _on_match_ended(winning_team_id: int, final_scores: Dictionary) -> void:
	if _result_banner == null:
		return

	if winning_team_id >= 0:
		var colors: Dictionary = TeamPalette.get_team_colors(winning_team_id)
		var primary: Color = colors["primary"] as Color
		_result_banner.add_theme_stylebox_override("panel", _make_panel_style(primary, 18))
		_result_title_label.text = "🏆 تفوق الفريق [%d]" % winning_team_id
		_result_title_label.add_theme_color_override("font_color", colors["glow"] as Color)
	else:
		_result_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(1.0, 0.82, 0.25), 18))
		_result_title_label.text = "🤝 تعادل تكتيكي متكافئ"
		_result_title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))

	var s0: int = int(final_scores.get(0, final_scores.get("0", 0)))
	var s1: int = int(final_scores.get(1, final_scores.get("1", 0)))
	_result_detail_label.text = "Team 0: %d  |  Team 1: %d" % [s0, s1]

	_result_banner.visible = true
	_result_banner.modulate.a = 0.0
	_result_banner.scale = Vector2(0.84, 0.84)
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(_result_banner, "modulate:a", 1.0, 0.28).set_ease(Tween.EASE_OUT)
	tween.tween_property(_result_banner, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_team_subbar(team_id: int) -> void:
	if not _team_cards.has(team_id):
		return
	var featured_id: String = str(_team_featured_unit.get(team_id, ""))
	if featured_id.is_empty() or not _unit_records.has(featured_id):
		return

	var card: Dictionary = _team_cards[team_id] as Dictionary
	var record: Dictionary = _unit_records[featured_id] as Dictionary
	var avatar_label: Label = card["avatar_label"] as Label
	var sync_bar: ProgressBar = card["sync_bar"] as ProgressBar

	var role_tag: String = "اللاعب" if team_id == 0 else "المنافس"
	var avatar_text: String = str(record.get("avatar_id", "architect")).to_upper()
	if bool(record.get("is_standby", false)):
		avatar_label.text = "T%d %s • STANDBY" % [team_id, role_tag]
	else:
		avatar_label.text = "T%d %s • %s" % [team_id, role_tag, avatar_text]

	sync_bar.max_value = maxf(float(record.get("max_sync", 100.0)), 1.0)
	sync_bar.value = clampf(float(record.get("sync", 100.0)), 0.0, sync_bar.max_value)
