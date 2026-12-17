class_name PostMatchAnalyticsLab
extends CanvasLayer

## Scientific Post-Match Telemetry & Engineering Honor Analytics Lab.
## Procedurally displays dual-team comparisons, awards fair-play scientific medals,
## diagnoses agent weights via the AI Advisor, and lets the player tune or rematch.

const PANEL_BG_COLOR: Color = Color("#0B101E")
const CARD_BG_COLOR: Color = Color(0.075, 0.11, 0.20, 0.96)
const BACKDROP_COLOR: Color = Color(0.015, 0.025, 0.06, 0.80)
const ACCENT_CYAN: Color = Color("#00F0FF")
const GOLD_MEDAL_COLOR: Color = Color("#FFD740")
const ADVISOR_GREEN: Color = Color("#34E89E")

var _backdrop: ColorRect
var _main_panel: PanelContainer
var _winner_label: Label
var _medals_label: Label
var _team_pair_header: Label
var _summary_metrics_label: Label

var _rows_vbox: VBoxContainer
var _row_widgets: Dictionary = {}

var _advisor_message_label: Label
var _advisor_status_label: Label
var _apply_advice_button: Button
var _open_dock_button: Button
var _rematch_button: Button

var _player_team_id: int = 1
var _rival_team_id: int = 2
var _pending_recommendation: Dictionary = {}
var _entrance_tween: Tween


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS

	_build_ui()
	if _backdrop != null:
		_backdrop.visible = false

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null and bus.has_signal("match_analytics_ready"):
		if not bus.is_connected("match_analytics_ready", _on_match_analytics_ready):
			bus.connect("match_analytics_ready", _on_match_analytics_ready)


func _build_ui() -> void:
	var ui_root: Control = Control.new()
	ui_root.name = "AnalyticsLabRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui_root)

	_backdrop = ColorRect.new()
	_backdrop.name = "AnalyticsBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = BACKDROP_COLOR
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(_backdrop)

	var center_box: CenterContainer = CenterContainer.new()
	center_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_backdrop.add_child(center_box)

	_main_panel = PanelContainer.new()
	_main_panel.name = "AnalyticsMainPanel"
	_main_panel.custom_minimum_size = Vector2(820.0, 580.0)
	_main_panel.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BG_COLOR, ACCENT_CYAN, 16, 2))
	center_box.add_child(_main_panel)

	var outer_margin: MarginContainer = MarginContainer.new()
	outer_margin.add_theme_constant_override("margin_left", 24)
	outer_margin.add_theme_constant_override("margin_right", 24)
	outer_margin.add_theme_constant_override("margin_top", 20)
	outer_margin.add_theme_constant_override("margin_bottom", 20)
	_main_panel.add_child(outer_margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	outer_margin.add_child(root_vbox)

	_build_header_section(root_vbox)
	_build_comparison_section(root_vbox)
	_build_advisor_section(root_vbox)
	_build_footer_section(root_vbox)


func _build_header_section(parent_vbox: VBoxContainer) -> void:
	var header_card: PanelContainer = PanelContainer.new()
	header_card.add_theme_stylebox_override("panel", _make_panel_style(CARD_BG_COLOR, GOLD_MEDAL_COLOR, 16, 1))
	parent_vbox.add_child(header_card)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	header_card.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)

	var title_lbl: Label = Label.new()
	title_lbl.text = "مختبر التحليل العلمي ما بعد المباراة  //  POST-MATCH ANALYTICS LAB"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(title_lbl)

	_winner_label = Label.new()
	_winner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_winner_label.add_theme_font_size_override("font_size", 16)
	_winner_label.add_theme_color_override("font_color", ACCENT_CYAN)
	vbox.add_child(_winner_label)

	_medals_label = Label.new()
	_medals_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_medals_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_medals_label.add_theme_font_size_override("font_size", 13)
	_medals_label.add_theme_color_override("font_color", GOLD_MEDAL_COLOR)
	vbox.add_child(_medals_label)


func _build_comparison_section(parent_vbox: VBoxContainer) -> void:
	var comp_card: PanelContainer = PanelContainer.new()
	comp_card.add_theme_stylebox_override("panel", _make_panel_style(CARD_BG_COLOR, Color(0.24, 0.34, 0.50, 0.85), 16, 1))
	parent_vbox.add_child(comp_card)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	comp_card.add_child(margin)

	_rows_vbox = VBoxContainer.new()
	_rows_vbox.add_theme_constant_override("separation", 9)
	margin.add_child(_rows_vbox)

	_team_pair_header = Label.new()
	_team_pair_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_team_pair_header.add_theme_font_size_override("font_size", 13)
	_team_pair_header.add_theme_color_override("font_color", Color(0.82, 0.90, 1.0))
	_rows_vbox.add_child(_team_pair_header)

	var metrics: Array[Dictionary] = [
		{"key": "data_points", "title": "نقاط بلورات البيانات (Data Nodes)"},
		{"key": "mirror_points", "title": "نقاط المرايا الكهرومغناطيسية (Prism Alignment)"},
		{"key": "stability", "title": "الاستقرار الطاقي (Energy Stability)"},
		{"key": "ingenuity_score", "title": "نقاط الشرف الهندسي (Ingenuity Bonus)"},
	]
	for metric_def: Dictionary in metrics:
		_create_comparison_row(str(metric_def.get("key", "")), str(metric_def.get("title", "")))

	_summary_metrics_label = Label.new()
	_summary_metrics_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_metrics_label.add_theme_font_size_override("font_size", 12)
	_summary_metrics_label.add_theme_color_override("font_color", Color(0.66, 0.84, 0.98))
	_rows_vbox.add_child(_summary_metrics_label)


func _create_comparison_row(metric_key: String, title_text: String) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_rows_vbox.add_child(row)

	var left_val_lbl: Label = Label.new()
	left_val_lbl.custom_minimum_size = Vector2(76.0, 0.0)
	left_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left_val_lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(left_val_lbl)

	var left_bar: ProgressBar = ProgressBar.new()
	left_bar.custom_minimum_size = Vector2(150.0, 18.0)
	left_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_bar.show_percentage = false
	left_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	left_bar.max_value = 100.0
	left_bar.value = 0.0
	row.add_child(left_bar)

	var title_lbl: Label = Label.new()
	title_lbl.text = title_text
	title_lbl.custom_minimum_size = Vector2(245.0, 0.0)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 12)
	title_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	row.add_child(title_lbl)

	var right_bar: ProgressBar = ProgressBar.new()
	right_bar.custom_minimum_size = Vector2(150.0, 18.0)
	right_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_bar.show_percentage = false
	right_bar.max_value = 100.0
	right_bar.value = 0.0
	row.add_child(right_bar)

	var right_val_lbl: Label = Label.new()
	right_val_lbl.custom_minimum_size = Vector2(76.0, 0.0)
	right_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_val_lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(right_val_lbl)

	_row_widgets[metric_key] = {
		"left_bar": left_bar,
		"right_bar": right_bar,
		"left_lbl": left_val_lbl,
		"right_lbl": right_val_lbl,
	}


func _build_advisor_section(parent_vbox: VBoxContainer) -> void:
	var advisor_card: PanelContainer = PanelContainer.new()
	advisor_card.add_theme_stylebox_override("panel", _make_panel_style(CARD_BG_COLOR, ADVISOR_GREEN, 16, 1))
	parent_vbox.add_child(advisor_card)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	advisor_card.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var sec_title: Label = Label.new()
	sec_title.text = "المستشار الذكي للوكيل  //  AI ADVISOR DIAGNOSTIC"
	sec_title.add_theme_font_size_override("font_size", 13)
	sec_title.add_theme_color_override("font_color", ADVISOR_GREEN)
	vbox.add_child(sec_title)

	_advisor_message_label = Label.new()
	_advisor_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advisor_message_label.custom_minimum_size = Vector2(0.0, 38.0)
	_advisor_message_label.add_theme_font_size_override("font_size", 13)
	_advisor_message_label.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(_advisor_message_label)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 12)
	vbox.add_child(action_row)

	_apply_advice_button = Button.new()
	_apply_advice_button.text = "✨ تطبيق توصية الذكاء الاصطناعي تلقائياً"
	_apply_advice_button.custom_minimum_size = Vector2(310.0, 36.0)
	_apply_advice_button.add_theme_font_size_override("font_size", 13)
	_apply_advice_button.add_theme_stylebox_override(
		"normal",
		_make_panel_style(Color(0.08, 0.24, 0.18, 0.96), ADVISOR_GREEN, 12, 1)
	)
	_apply_advice_button.add_theme_stylebox_override(
		"hover",
		_make_panel_style(Color(0.12, 0.34, 0.24, 1.0), ADVISOR_GREEN, 12, 2)
	)
	_apply_advice_button.pressed.connect(_on_apply_advice_pressed)
	action_row.add_child(_apply_advice_button)

	_advisor_status_label = Label.new()
	_advisor_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_advisor_status_label.add_theme_font_size_override("font_size", 12)
	_advisor_status_label.add_theme_color_override("font_color", Color(0.76, 0.90, 1.0))
	action_row.add_child(_advisor_status_label)


func _build_footer_section(parent_vbox: VBoxContainer) -> void:
	var footer_row: HBoxContainer = HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 12)
	parent_vbox.add_child(footer_row)

	_open_dock_button = Button.new()
	_open_dock_button.text = "⚙️ فتح مختبر الكود للتعديل اليدوي"
	_open_dock_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_open_dock_button.custom_minimum_size = Vector2(0.0, 42.0)
	_open_dock_button.add_theme_font_size_override("font_size", 13)
	_open_dock_button.add_theme_stylebox_override(
		"normal",
		_make_panel_style(Color(0.09, 0.14, 0.25, 0.96), ACCENT_CYAN, 12, 1)
	)
	_open_dock_button.add_theme_stylebox_override(
		"hover",
		_make_panel_style(Color(0.14, 0.22, 0.38, 1.0), ACCENT_CYAN, 12, 2)
	)
	_open_dock_button.pressed.connect(_on_open_dock_pressed)
	footer_row.add_child(_open_dock_button)

	_rematch_button = Button.new()
	_rematch_button.text = "🔄 جولة جديدة بالكود المطور (Rematch)"
	_rematch_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rematch_button.custom_minimum_size = Vector2(0.0, 42.0)
	_rematch_button.add_theme_font_size_override("font_size", 14)
	_rematch_button.add_theme_stylebox_override(
		"normal",
		_make_panel_style(Color(0.05, 0.22, 0.32, 0.96), ACCENT_CYAN, 12, 2)
	)
	_rematch_button.add_theme_stylebox_override(
		"hover",
		_make_panel_style(Color(0.08, 0.32, 0.46, 1.0), ACCENT_CYAN, 12, 2)
	)
	_rematch_button.pressed.connect(_on_rematch_pressed)
	footer_row.add_child(_rematch_button)


func _on_match_analytics_ready(winning_team_id: int, analytics_report: Dictionary) -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = true

	_populate_report(winning_team_id, analytics_report)
	_show_animated()


func _resolve_compared_teams(report: Dictionary) -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		var gm: Node = tree.get_first_node_in_group("game_manager")
		if gm != null:
			var p_var: Variant = gm.get("player_team_id")
			if p_var != null:
				_player_team_id = int(p_var)
				_rival_team_id = 2 if _player_team_id == 1 else 1
				return

	var has_team0_activity: bool = _has_team_activity(report, 0)
	var has_team2_activity: bool = _has_team_activity(report, 2)
	if has_team0_activity and not has_team2_activity:
		_player_team_id = 0
		_rival_team_id = 1
	else:
		_player_team_id = 1
		_rival_team_id = 2


func _has_team_activity(report: Dictionary, team_id: int) -> bool:
	if not report.has(team_id):
		return false
	var entry: Dictionary = report[team_id] as Dictionary
	return (
		int(entry.get("data_points", 0)) > 0
		or int(entry.get("mirror_points", 0)) > 0
		or int(entry.get("standby_count", 0)) > 0
		or int(entry.get("gadgets_used", 0)) > 0
		or int(entry.get("ingenuity_score", 0)) > 0
		or float(entry.get("energy_recharged", 0.0)) > 0.0
	)


func _get_team_stats(report: Dictionary, team_id: int) -> Dictionary:
	var raw: Variant = report.get(team_id)
	if raw is Dictionary:
		return raw as Dictionary
	return {
		"data_points": 0,
		"mirror_points": 0,
		"standby_count": 0,
		"gadgets_used": 0,
		"energy_recharged": 0.0,
		"ingenuity_score": 0,
	}


func _populate_report(winning_team_id: int, report: Dictionary) -> void:
	_resolve_compared_teams(report)

	var player_stats: Dictionary = _get_team_stats(report, _player_team_id)
	var rival_stats: Dictionary = _get_team_stats(report, _rival_team_id)

	var p_palette: Dictionary = TeamPalette.get_team_colors(_player_team_id)
	var r_palette: Dictionary = TeamPalette.get_team_colors(_rival_team_id)
	var p_color: Color = p_palette.get("primary", ACCENT_CYAN) as Color
	var r_color: Color = r_palette.get("primary", Color("#00E676")) as Color
	var p_name: String = str(p_palette.get("name", "Team %d" % _player_team_id))
	var r_name: String = str(r_palette.get("name", "Team %d" % _rival_team_id))

	if winning_team_id >= 0:
		var win_palette: Dictionary = TeamPalette.get_team_colors(winning_team_id)
		var win_color: Color = win_palette.get("primary", ACCENT_CYAN) as Color
		var win_name: String = str(win_palette.get("name", "Team %d" % winning_team_id))
		_winner_label.text = "🏆 التفوق الأولمبي: الفريق %d (%s)" % [winning_team_id, win_name]
		_winner_label.add_theme_color_override("font_color", win_color)
	else:
		_winner_label.text = "🤝 تعادل علمي متكافئ بين الفريقين في الكفاءة!"
		_winner_label.add_theme_color_override("font_color", GOLD_MEDAL_COLOR)

	_medals_label.text = _build_medals_summary(player_stats, rival_stats)
	_team_pair_header.text = "فريقك (%d - %s)   ⚔️   المنافس (%d - %s)" % [
		_player_team_id,
		p_name,
		_rival_team_id,
		r_name,
	]

	var p_data: int = int(player_stats.get("data_points", 0))
	var r_data: int = int(rival_stats.get("data_points", 0))
	var p_mirror: int = int(player_stats.get("mirror_points", 0))
	var r_mirror: int = int(rival_stats.get("mirror_points", 0))
	var p_standby: int = int(player_stats.get("standby_count", 0))
	var r_standby: int = int(rival_stats.get("standby_count", 0))
	var p_ingenuity: int = int(player_stats.get("ingenuity_score", 0))
	var r_ingenuity: int = int(rival_stats.get("ingenuity_score", 0))

	var p_stability: int = maxi(100 - p_standby * 20, 0)
	var r_stability: int = maxi(100 - r_standby * 20, 0)

	_update_metric_row("data_points", float(p_data), float(r_data), maxf(float(maxi(p_data, r_data)), 20.0), str(p_data), str(r_data), p_color, r_color)
	_update_metric_row(
		"mirror_points", float(p_mirror), float(r_mirror), maxf(float(maxi(p_mirror, r_mirror)), 20.0),
		str(p_mirror), str(r_mirror), p_color, r_color
	)
	_update_metric_row(
		"stability", float(p_stability), float(r_stability), 100.0,
		"%d%% (%d)" % [p_stability, p_standby], "%d%% (%d)" % [r_stability, r_standby], p_color, r_color
	)
	_update_metric_row("ingenuity_score", float(p_ingenuity), float(r_ingenuity), 40.0, "+%d" % p_ingenuity, "+%d" % r_ingenuity, p_color, r_color)

	_summary_metrics_label.text = (
		"مناورات الأدوات النظيفة: فريقك %d ضد %d  |  طاقة مستعادة بذكاء: %.0f ضد %.0f"
		% [
			int(player_stats.get("gadgets_used", 0)),
			int(rival_stats.get("gadgets_used", 0)),
			float(player_stats.get("energy_recharged", 0.0)),
			float(rival_stats.get("energy_recharged", 0.0)),
		]
	)

	_run_ai_advisor(player_stats, rival_stats)


func _build_medals_summary(player_stats: Dictionary, rival_stats: Dictionary) -> String:
	var medals: Array[String] = []
	var p_standby: int = int(player_stats.get("standby_count", 0))
	var r_standby: int = int(rival_stats.get("standby_count", 0))
	var p_mirror: int = int(player_stats.get("mirror_points", 0))
	var r_mirror: int = int(rival_stats.get("mirror_points", 0))
	var p_data: int = int(player_stats.get("data_points", 0))

	if p_standby == 0 or r_standby == 0:
		medals.append("🏅 وسام الكفاءة الطاقية القصوى")
	if p_mirror > 0 or r_mirror > 0:
		medals.append("🔬 وسام المهندس البصري")
	if p_data > 0 and p_mirror > 0:
		medals.append("⚡ وسام الشرف الهندسي")

	if medals.is_empty():
		return "🏅 وسام الروح الرياضية والانضباط الهندسي"
	return "  |  ".join(medals)


func _update_metric_row(
	metric_key: String,
	left_val: float,
	right_val: float,
	max_val: float,
	left_text: String,
	right_text: String,
	left_color: Color,
	right_color: Color
) -> void:
	var row_var: Variant = _row_widgets.get(metric_key)
	if not (row_var is Dictionary):
		return
	var widgets: Dictionary = row_var as Dictionary

	var left_bar: ProgressBar = widgets.get("left_bar") as ProgressBar
	var right_bar: ProgressBar = widgets.get("right_bar") as ProgressBar
	var left_lbl: Label = widgets.get("left_lbl") as Label
	var right_lbl: Label = widgets.get("right_lbl") as Label

	if left_lbl != null:
		left_lbl.text = left_text
		left_lbl.add_theme_color_override("font_color", left_color.lightened(0.2))
	if right_lbl != null:
		right_lbl.text = right_text
		right_lbl.add_theme_color_override("font_color", right_color.lightened(0.2))

	_style_progress_bar(left_bar, left_color)
	_style_progress_bar(right_bar, right_color)

	if left_bar != null:
		left_bar.max_value = max_val
		left_bar.value = 0.0
		var t_left: Tween = create_tween()
		t_left.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		t_left.tween_property(left_bar, "value", clampf(left_val, 0.0, max_val), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if right_bar != null:
		right_bar.max_value = max_val
		right_bar.value = 0.0
		var t_right: Tween = create_tween()
		t_right.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		t_right.tween_property(right_bar, "value", clampf(right_val, 0.0, max_val), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _run_ai_advisor(player_stats: Dictionary, rival_stats: Dictionary) -> void:
	var p_standby: int = int(player_stats.get("standby_count", 0))
	var p_mirror: int = int(player_stats.get("mirror_points", 0))
	var r_mirror: int = int(rival_stats.get("mirror_points", 0))
	var p_data: int = int(player_stats.get("data_points", 0))
	var r_data: int = int(rival_stats.get("data_points", 0))

	if p_standby >= 2:
		_advisor_message_label.text = (
			"💡 تشخيص الكود: دخل وكيلك في وضع السكون عدة مرات. ننصح برفع [أولوية توازن الطاقة] بـ +15% ورفع [عتبة الانسحاب الآمن] إلى 40%."
		)
		_pending_recommendation = {
			"weight_key": "maintain_energy_balance",
			"weight_delta": 0.15,
			"retreat_pct": 40.0,
		}
	elif r_mirror > p_mirror:
		_advisor_message_label.text = (
			"💡 تشخيص الكود: تفوق المنافس عبر أشعة المرايا الكهرومغناطيسية. ننصح برفع [أولوية توجيه المرايا] بـ +20%."
		)
		_pending_recommendation = {
			"weight_key": "control_prism_mirrors",
			"weight_delta": 0.20,
		}
	elif p_data < 30 or p_data < r_data:
		_advisor_message_label.text = (
			"💡 تشخيص الكود: معدل جمع بلورات البيانات منخفض نسبياً. ننصح برفع [أولوية جمع عُقد البيانات] بـ +15%."
		)
		_pending_recommendation = {
			"weight_key": "capture_data_node",
			"weight_delta": 0.15,
		}
	else:
		_advisor_message_label.text = (
			"💡 تشخيص الكود: كفاءة ممتازة في المسار والطاقة! ننصح بصقل [أولوية جمع عُقد البيانات] بـ +10% لتسريع التفوق."
		)
		_pending_recommendation = {
			"weight_key": "capture_data_node",
			"weight_delta": 0.10,
		}

	if _apply_advice_button != null:
		_apply_advice_button.disabled = false
	if _advisor_status_label != null:
		_advisor_status_label.text = "جاهز للتطبيق التلقائي وحفظ الكود الجديد."


func _on_apply_advice_pressed() -> void:
	var loader: Node = get_node_or_null("/root/DataLoader")
	if loader == null or not loader.has_method("get_active_player_config"):
		_advisor_status_label.text = "⚠️ DataLoader غير متاح."
		return

	var cfg_var: Variant = loader.call("get_active_player_config", "architect")
	var cfg: Dictionary = (cfg_var as Dictionary).duplicate(true) if cfg_var is Dictionary else {}
	if cfg.is_empty():
		cfg["id"] = "architect"

	var weights: Dictionary = (cfg.get("priority_weights", {}) as Dictionary).duplicate(true)
	var thresholds: Dictionary = (cfg.get("tactical_thresholds", {}) as Dictionary).duplicate(true)

	var weight_key: String = str(_pending_recommendation.get("weight_key", "capture_data_node"))
	var weight_delta: float = float(_pending_recommendation.get("weight_delta", 0.15))
	var current_weight: float = float(weights.get(weight_key, 0.50))
	weights[weight_key] = clampf(snappedf(current_weight + weight_delta, 0.05), 0.05, 1.0)
	cfg["priority_weights"] = weights

	if _pending_recommendation.has("retreat_pct"):
		var target_retreat: float = float(_pending_recommendation.get("retreat_pct", 40.0))
		var current_retreat: float = float(thresholds.get("critical_sync_retreat_pct", 35.0))
		thresholds["critical_sync_retreat_pct"] = maxf(current_retreat, target_retreat)
	cfg["tactical_thresholds"] = thresholds

	if loader.has_method("save_custom_player_config"):
		loader.call("save_custom_player_config", cfg)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("player_agent_deployed", cfg.duplicate(true))

	_apply_advice_button.disabled = true
	_advisor_status_label.text = "✅ تم تطبيق توصية الذكاء الاصطناعي وحفظها في الوكيل!"


func _on_open_dock_pressed() -> void:
	if _backdrop != null:
		_backdrop.visible = false

	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return

	var docks: Array[Node] = tree.root.find_children("*", "TacticalTuningDock", true, false)
	for node: Node in docks:
		if node is TacticalTuningDock:
			var dock: TacticalTuningDock = node as TacticalTuningDock
			dock.open_dock()
			return


func _on_rematch_pressed() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	tree.paused = false
	tree.reload_current_scene()


func _show_animated() -> void:
	if _backdrop == null or _main_panel == null:
		return

	if _entrance_tween != null and _entrance_tween.is_running():
		_entrance_tween.kill()

	_backdrop.visible = true
	_backdrop.modulate.a = 0.0
	_main_panel.pivot_offset = _main_panel.custom_minimum_size * 0.5
	_main_panel.scale = Vector2(0.92, 0.92)

	_entrance_tween = create_tween()
	_entrance_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_entrance_tween.set_parallel(true)
	_entrance_tween.tween_property(_backdrop, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_entrance_tween.tween_property(_main_panel, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _style_progress_bar(bar: ProgressBar, fill_color: Color) -> void:
	if bar == null:
		return
	var bg_style: StyleBoxFlat = StyleBoxFlat.new()
	bg_style.bg_color = Color(0.11, 0.16, 0.27, 0.95)
	bg_style.corner_radius_top_left = 6
	bg_style.corner_radius_top_right = 6
	bg_style.corner_radius_bottom_left = 6
	bg_style.corner_radius_bottom_right = 6
	bar.add_theme_stylebox_override("background", bg_style)

	var fill_style: StyleBoxFlat = StyleBoxFlat.new()
	fill_style.bg_color = fill_color
	fill_style.corner_radius_top_left = 6
	fill_style.corner_radius_top_right = 6
	fill_style.corner_radius_bottom_left = 6
	fill_style.corner_radius_bottom_right = 6
	bar.add_theme_stylebox_override("fill", fill_style)


func _make_panel_style(bg_color: Color, border_color: Color, radius: int = 16, border_width: int = 2) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = border_width
	style.border_width_right = border_width
	style.border_width_top = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style
