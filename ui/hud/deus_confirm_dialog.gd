class_name DeusConfirmDialog
extends PanelContainer

## نافذة تأكيد وإشعار موحّدة بنمط الهوية الدافئة (Confirm Delete / Overwrite / Success / Error).

const LANG := preload("res://scripts/core/rts_language.gd")

var _inner_panel: PanelContainer = null
var _icon_lbl: Label = null
var _title_lbl: Label = null
var _msg_lbl: Label = null
var _accept_btn: Button = null
var _cancel_btn: Button = null
var _on_confirm: Callable = Callable()
var _current_kind: String = "overwrite"


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _build_ui() -> void:
	add_theme_stylebox_override("panel", DeusUiKit.make_warm_scrim_style())

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_inner_panel = PanelContainer.new()
	_inner_panel.custom_minimum_size = Vector2(440.0, 0.0)
	_inner_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var st: StyleBoxFlat = DeusUiKit.make_frost_card_style(DeusUiKit.L_WARN, 18, true, 24.0, 20.0)
	st.shadow_size = 24
	st.shadow_color = Color(0.28, 0.20, 0.12, 0.26)
	_inner_panel.add_theme_stylebox_override("panel", st)
	center.add_child(_inner_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_inner_panel.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	v.add_child(hdr)

	_icon_lbl = Label.new()
	_icon_lbl.text = "⚠️"
	DeusUiKit.style_label(_icon_lbl, 24, DeusUiKit.L_WARN, false)
	_icon_lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hdr.add_child(_icon_lbl)

	_title_lbl = Label.new()
	_title_lbl.name = "ConfirmDialogTitle"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(_title_lbl, 18, DeusUiKit.L_TEXT)
	hdr.add_child(_title_lbl)

	v.add_child(DeusUiKit.make_warm_separator())

	_msg_lbl = Label.new()
	_msg_lbl.name = "ConfirmDialogMessage"
	_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(_msg_lbl, 13, DeusUiKit.L_TEXT_MUTED)
	v.add_child(_msg_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(btn_row)

	_cancel_btn = Button.new()
	_cancel_btn.name = "ConfirmCancelButton"
	_cancel_btn.focus_mode = Control.FOCUS_NONE
	_cancel_btn.custom_minimum_size = Vector2(120.0, 38.0)
	DeusUiKit.style_frost_button(_cancel_btn, 13, false, DeusUiKit.L_ACCENT, 10)
	_cancel_btn.pressed.connect(close_dialog)
	btn_row.add_child(_cancel_btn)

	_accept_btn = Button.new()
	_accept_btn.name = "ConfirmAcceptButton"
	_accept_btn.focus_mode = Control.FOCUS_NONE
	_accept_btn.custom_minimum_size = Vector2(138.0, 38.0)
	DeusUiKit.style_frost_button(_accept_btn, 13, true, DeusUiKit.L_WARN, 10)
	_accept_btn.pressed.connect(_on_accept_pressed)
	btn_row.add_child(_accept_btn)


func open_confirm(
	kind: String,
	title: String,
	message: String,
	confirm_text: String,
	on_confirm: Callable
) -> void:
	_current_kind = kind
	_on_confirm = on_confirm
	var accent: Color = DeusUiKit.L_DANGER if kind == "delete" else DeusUiKit.L_WARN
	var icon_txt: String = "🗑️" if kind == "delete" else "⚠️"
	_apply_kind(accent, icon_txt, title, message)
	_cancel_btn.visible = true
	_cancel_btn.text = LANG.pick("Cancel", "إلغاء")
	_accept_btn.text = confirm_text
	DeusUiKit.style_frost_button(_accept_btn, 13, true, accent, 10)
	LANG.apply_direction(self)
	visible = true


func open_notice(kind: String, title: String, message: String) -> void:
	_current_kind = kind
	_on_confirm = Callable()
	var accent: Color = DeusUiKit.L_OK if kind == "success" else DeusUiKit.L_DANGER
	var icon_txt: String = "✅" if kind == "success" else "❌"
	_apply_kind(accent, icon_txt, title, message)
	_cancel_btn.visible = false
	_accept_btn.text = LANG.pick("OK", "حسناً")
	DeusUiKit.style_frost_button(_accept_btn, 13, true, accent, 10)
	LANG.apply_direction(self)
	visible = true


func close_dialog() -> void:
	visible = false
	_on_confirm = Callable()


func _apply_kind(accent: Color, icon_txt: String, title: String, message: String) -> void:
	var st: StyleBoxFlat = DeusUiKit.make_frost_card_style(accent, 18, true, 24.0, 20.0)
	st.shadow_size = 24
	st.shadow_color = Color(0.28, 0.20, 0.12, 0.26)
	_inner_panel.add_theme_stylebox_override("panel", st)
	_icon_lbl.text = icon_txt
	_title_lbl.text = title
	_msg_lbl.text = message


func _on_accept_pressed() -> void:
	var cb: Callable = _on_confirm
	close_dialog()
	if cb.is_valid():
		cb.call()
