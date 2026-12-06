class_name RTSCampaignDecisionDialog
extends PanelContainer

# cspell:disable
## نافذة القرار السياسي/الأخلاقي وعرض النهاية الختامية (Phase 4 | GDD v1.0).
## تُفتح بعد نقاط التحول في الحملة لتسجيل قرار اللاعب في CampaignState ثم عرض النهاية المستحقة.

signal decision_made(decision_id: String, option_id: String)
signal dialog_closed()

const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const LANG := preload("res://scripts/core/rts_language.gd")
const DECISIONS := preload("res://scripts/core/rts_campaign_decisions.gd")

var _title_lbl: Label = null
var _prompt_lbl: Label = null
var _options_vbox: VBoxContainer = null
var _close_btn: Button = null

var _active_decision_id: String = ""
var _show_ending_after: bool = false


func _ready() -> void:
	visible = false
	_build_ui()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var inner := PanelContainer.new()
	inner.custom_minimum_size = Vector2(620.0, 340.0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.06, 0.14, 0.98)
	st.border_color = Color("#C084FC")
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 22.0
	st.content_margin_right = 22.0
	st.content_margin_top = 18.0
	st.content_margin_bottom = 18.0
	inner.add_theme_stylebox_override("panel", st)
	center.add_child(inner)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	inner.add_child(v)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI_KIT.style_label(_title_lbl, 19, Color("#FDE047"))
	v.add_child(_title_lbl)

	_prompt_lbl = Label.new()
	_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI_KIT.style_label(_prompt_lbl, 13, UI_KIT.C_TEXT)
	v.add_child(_prompt_lbl)

	v.add_child(HSeparator.new())

	_options_vbox = VBoxContainer.new()
	_options_vbox.add_theme_constant_override("separation", 8)
	_options_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_options_vbox)

	_close_btn = Button.new()
	_close_btn.name = "DecisionCloseButton"
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.custom_minimum_size = Vector2(0.0, 36.0)
	_close_btn.visible = false
	UI_KIT.style_button(_close_btn, 13)
	_close_btn.pressed.connect(func() -> void:
		visible = false
		dialog_closed.emit()
	)
	v.add_child(_close_btn)


func open_decision(decision_id: String, show_ending_after: bool = false) -> void:
	var dec: Dictionary = DECISIONS.get_decision(decision_id)
	if dec.is_empty():
		return
	_active_decision_id = decision_id
	_show_ending_after = show_ending_after
	LANG.apply_direction(self)
	if _title_lbl != null:
		_title_lbl.text = LANG.pick(str(dec.get("title_en", "")), str(dec.get("title_ar", "")))
	if _prompt_lbl != null:
		_prompt_lbl.text = LANG.pick(str(dec.get("prompt_en", "")), str(dec.get("prompt_ar", "")))
	if _close_btn != null:
		_close_btn.visible = false

	_clear_options()
	var opts: Array = dec.get("options", []) as Array
	for o: Variant in opts:
		if not (o is Dictionary):
			continue
		var od: Dictionary = o as Dictionary
		var oid: String = str(od.get("id", ""))
		var btn := Button.new()
		btn.name = "OptionBtn_" + oid
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0.0, 38.0)
		btn.text = LANG.pick(str(od.get("label_en", oid)), str(od.get("label_ar", oid)))
		UI_KIT.style_button(btn, 13)
		btn.pressed.connect(func() -> void: _on_option_chosen(decision_id, oid))
		_options_vbox.add_child(btn)
	visible = true


func open_ending(ending: Dictionary) -> void:
	_active_decision_id = ""
	LANG.apply_direction(self)
	var eid: String = str(ending.get("id", "the_perfect_order"))
	if _title_lbl != null:
		_title_lbl.text = "🏆 " + DECISIONS.get_ending_title(eid)
	if _prompt_lbl != null:
		_prompt_lbl.text = "%s\n\n%s" % [
			LANG.pick(str(ending.get("subtitle_en", "")), str(ending.get("subtitle_ar", ""))),
			DECISIONS.get_ending_epilogue(eid),
		]
	_clear_options()
	if _close_btn != null:
		_close_btn.text = LANG.pick("✔ Return to Campaign", "✔ إنهاء والعودة")
		_close_btn.visible = true
	visible = true


func _clear_options() -> void:
	if _options_vbox == null:
		return
	for ch: Node in _options_vbox.get_children():
		ch.queue_free()


func _on_option_chosen(decision_id: String, option_id: String) -> void:
	var cs: Node = null
	if is_inside_tree() and get_tree() != null and get_tree().root != null:
		cs = get_tree().root.get_node_or_null("CampaignState")
	if cs != null and cs.has_method("record_moral_choice"):
		cs.call("record_moral_choice", decision_id, option_id)
	decision_made.emit(decision_id, option_id)
	if _show_ending_after and cs != null and cs.has_method("evaluate_campaign_ending"):
		var ending: Dictionary = cs.call("evaluate_campaign_ending", true) as Dictionary
		open_ending(ending)
	else:
		visible = false
		dialog_closed.emit()
