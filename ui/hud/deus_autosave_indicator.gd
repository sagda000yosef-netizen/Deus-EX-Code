class_name DeusAutoSaveIndicator
extends CanvasLayer

## مؤشر الحفظ التلقائي (3 حالات: جاري الحفظ / تم الحفظ / خطأ) بأسلوب الهوية الدافئة.

const LANG := preload("res://scripts/core/rts_language.gd")
const AUTO_HIDE_SEC: float = 2.6

var _pill: PanelContainer = null
var _lbl: Label = null
var _current_state: String = "idle"
var _hide_tween: Tween = null


static func create(parent: Node) -> CanvasLayer:
	var ind_script: GDScript = load("res://ui/hud/deus_autosave_indicator.gd") as GDScript
	var ind: CanvasLayer = ind_script.new() as CanvasLayer
	ind.name = "AutoSaveIndicator"
	ind.layer = 115
	parent.add_child(ind)
	return ind


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null and cs.has_signal("autosave_status_changed"):
		cs.connect("autosave_status_changed", show_state)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_pill = PanelContainer.new()
	_pill.name = "AutoSavePill"
	_pill.visible = false
	_pill.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_pill.offset_left = 18.0
	_pill.offset_top = 18.0
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_pill)

	_lbl = Label.new()
	_lbl.name = "AutoSaveLabel"
	DeusUiKit.style_label(_lbl, 12, DeusUiKit.L_OK)
	_pill.add_child(_lbl)


func get_current_state() -> String:
	return _current_state


func show_state(state: String, custom_text: String = "") -> void:
	_current_state = state
	if _pill == null or _lbl == null:
		return

	var accent: Color = DeusUiKit.L_OK
	var txt: String = custom_text
	match state:
		"saving":
			accent = DeusUiKit.L_ACCENT
			if txt.is_empty():
				txt = LANG.pick("⏳ Saving...", "⏳ جاري الحفظ...")
		"saved":
			accent = DeusUiKit.L_OK
			if txt.is_empty():
				txt = LANG.pick("✔ Auto-Saved", "✔ تم الحفظ التلقائي")
		"error":
			accent = DeusUiKit.L_DANGER
			if txt.is_empty():
				txt = LANG.pick("⚠ Save Failed", "⚠ تعذر الحفظ")
		_:
			_pill.visible = false
			return

	var st: StyleBoxFlat = DeusUiKit.make_frost_card_style(accent, 999, false, 16.0, 7.0)
	st.border_color = accent.lerp(DeusUiKit.L_BORDER, 0.25)
	st.shadow_size = 10
	_pill.add_theme_stylebox_override("panel", st)
	_lbl.text = txt
	_lbl.add_theme_color_override("font_color", accent)
	_pill.visible = true
	_pill.modulate.a = 1.0

	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()
	if not DisplayServer.get_name().to_lower().contains("headless") and state != "saving":
		_hide_tween = create_tween()
		_hide_tween.tween_interval(AUTO_HIDE_SEC)
		_hide_tween.tween_property(_pill, "modulate:a", 0.0, 0.35)
		_hide_tween.tween_callback(func() -> void: _pill.visible = false)
