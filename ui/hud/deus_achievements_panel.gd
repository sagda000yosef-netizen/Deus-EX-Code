class_name DeusAchievementsPanel
extends PanelContainer

## لوحة الإنجازات — تعرض كل الإنجازات (مفتوح/مقفل) + إحصائيات الحساب من ملف الحفظ.
## تُفتح من القائمة الرئيسية عبر `open_panel()`.

const SAVE_MGR := preload("res://core/local_save_manager.gd")
const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const LANG := preload("res://scripts/core/rts_language.gd")

const ACH_SCRIPT := preload("res://core/achievements_manager.gd")

var _rows_vbox: VBoxContainer = null
var _title_label: Label = null
var _summary_label: Label = null
var _stats_label: Label = null
var _close_btn: Button = null


func _ready() -> void:
	visible = false
	_build_panel()


func open_panel() -> void:
	visible = true
	_refresh()


func close_panel() -> void:
	visible = false


func _build_panel() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var outer := VBoxContainer.new()
	outer.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(outer)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 90.0)
	outer.add_child(spacer)

	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override("panel", _panel_style())
	outer.add_child(inner)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640.0, 420.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(scroll)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(600.0, 0.0)
	scroll.add_child(v)

	_title_label = Label.new()
	_title_label.text = LANG.pick("🏆 Achievements", "🏆 الإنجازات")
	DeusUiKit.style_label(_title_label, 22, DeusUiKit.C_ACCENT)
	v.add_child(_title_label)

	_summary_label = Label.new()
	DeusUiKit.style_label(_summary_label, 13, DeusUiKit.C_OK)
	v.add_child(_summary_label)

	_stats_label = Label.new()
	DeusUiKit.style_label(_stats_label, 12, DeusUiKit.C_TEXT_DIM)
	v.add_child(_stats_label)
	v.add_child(HSeparator.new())

	_rows_vbox = VBoxContainer.new()
	_rows_vbox.add_theme_constant_override("separation", 6)
	v.add_child(_rows_vbox)

	v.add_child(HSeparator.new())

	_close_btn = Button.new()
	_close_btn.text = LANG.pick("✔ Close", "✔ إغلاق")
	_close_btn.custom_minimum_size = Vector2(0.0, 38.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(_close_btn, 14)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.05, 0.16, 0.28, 0.95)
	bs.border_color = DeusUiKit.C_OK
	bs.set_border_width_all(1)
	bs.set_corner_radius_all(8)
	_close_btn.add_theme_stylebox_override("normal", bs)
	_close_btn.pressed.connect(close_panel)
	v.add_child(_close_btn)


func _panel_style() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.02, 0.05, 0.1, 0.97)
	st.border_color = DeusUiKit.C_ACCENT
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 24.0
	st.content_margin_right = 24.0
	st.content_margin_top = 18.0
	st.content_margin_bottom = 18.0
	return st


func _refresh() -> void:
	LANG.apply_direction(self)
	if _title_label != null:
		_title_label.text = LANG.pick("🏆 Achievements", "🏆 الإنجازات")
	if _close_btn != null:
		_close_btn.text = LANG.pick("✔ Close", "✔ إغلاق")
	var ach: Node = null
	if is_inside_tree() and get_tree() != null and get_tree().root != null:
		ach = get_tree().root.get_node_or_null("Achievements")
	if ach == null or _rows_vbox == null:
		return

	var unlocked: int = int(ach.call("get_unlocked_count"))
	var total: int = int(ach.call("get_total_count"))
	var points: int = int(ach.call("get_total_reward_points"))
	if _summary_label != null:
		_summary_label.text = LANG.pick("%d / %d Achievements — %d PRIME CODE pts", "%d / %d إنجاز — %d نقطة PRIME CODE مكتسبة") % [unlocked, total, points]
	if _stats_label != null:
		_stats_label.text = _career_stats_text()

	# أعد بناء الصفوف
	for child: Node in _rows_vbox.get_children():
		child.queue_free()

	for def: Dictionary in (ach.ACHIEVEMENTS as Array):
		var id: String = str(def.get("id", ""))
		var got: bool = bool(ach.call("is_unlocked", id))
		_rows_vbox.add_child(_make_row(def, got))


func _career_stats_text() -> String:
	var data: Dictionary = SAVE_MGR.load_game_data()
	var raw: Variant = data.get("career_stats", {})
	if not (raw is Dictionary):
		return ""
	var stats: Dictionary = raw as Dictionary
	var played: int = int(stats.get("matches_played", 0))
	var wins: int = int(stats.get("wins", 0))
	var score: int = int(stats.get("total_score", 0))
	if played == 0 and wins == 0 and score == 0:
		return LANG.pick("No career stats recorded yet — start your first stage!", "لا إحصائيات مسجلة بعد — ابدأ أول مرحلة!")
	return LANG.pick("📊 Matches: %d | Wins: %d | Total Score: %d", "📊 مباريات: %d | انتصارات: %d | مجموع النقاط: %d") % [played, wins, score]


func _make_row(def: Dictionary, got: bool) -> PanelContainer:
	var row := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.12, 0.2, 0.85) if got else Color(0.03, 0.06, 0.11, 0.75)
	st.border_color = DeusUiKit.C_OK if got else Color(0.3, 0.36, 0.45, 0.5)
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 8.0
	st.content_margin_bottom = 8.0
	row.add_theme_stylebox_override("panel", st)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)

	var icon := Label.new()
	icon.text = str(def.get("icon", "⭐"))
	DeusUiKit.style_label(icon, 22, DeusUiKit.C_TEXT, false)
	icon.layout_direction = Control.LAYOUT_DIRECTION_LTR
	h.add_child(icon)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)

	var en_title_fallback: String = str(def.get("id", "")).replace("_", " ").capitalize()
	var title := Label.new()
	title.text = LANG.pick(str(def.get("title_en", en_title_fallback)), str(def.get("title_ar", "")))
	DeusUiKit.style_label(title, 14, DeusUiKit.C_TEXT if got else DeusUiKit.C_TEXT_DIM)
	v.add_child(title)

	var desc := Label.new()
	desc.text = LANG.pick(str(def.get("desc_en", def.get("desc_ar", ""))), str(def.get("desc_ar", "")))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(desc, 11, DeusUiKit.C_TEXT_DIM)
	v.add_child(desc)

	var reward := Label.new()
	var r: int = int(def.get("reward", 0))
	reward.text = LANG.pick("✔ %d pts" % r if got else "🔒 %d pts" % r, "✔ %d نقاط" % r if got else "🔒 %d نقاط" % r)
	DeusUiKit.style_label(reward, 12, DeusUiKit.C_OK if got else DeusUiKit.C_TEXT_DIM, false)
	reward.layout_direction = Control.LAYOUT_DIRECTION_LTR
	h.add_child(reward)
	return row
