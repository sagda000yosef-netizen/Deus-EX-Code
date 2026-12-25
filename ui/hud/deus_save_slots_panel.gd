class_name DeusSaveSlotsPanel
extends PanelContainer

## شاشة خانات الحفظ والتحميل (3 خانات: Auto-Save + خانتان يدويتان) بصور مصغّرة تلقائية
## ونوافذ تأكيد (استبدال / حذف / نجاح / خطأ) موحّدة بالهوية الدافئة.

signal slot_saved(slot_idx: int)
signal slot_loaded(slot_idx: int)
signal slot_deleted(slot_idx: int)

const SLOTS_MGR := preload("res://core/save_slots_manager.gd")
const CONFIRM_SCRIPT := preload("res://ui/hud/deus_confirm_dialog.gd")
const BG_CATALOG := preload("res://core/background_catalog.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const LANG := preload("res://scripts/core/rts_language.gd")

var _title_lbl: Label = null
var _active_badge_lbl: Label = null
var _slots_row: HBoxContainer = null
var _close_btn: Button = null
var _confirm_dialog: PanelContainer = null


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func open_panel() -> void:
	refresh()
	visible = true


func close_panel() -> void:
	if _confirm_dialog != null and _confirm_dialog.visible:
		_confirm_dialog.call("close_dialog")
	visible = false


func is_confirm_open() -> bool:
	return _confirm_dialog != null and _confirm_dialog.visible


func _build_ui() -> void:
	add_theme_stylebox_override("panel", DeusUiKit.make_warm_scrim_style())

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var inner := PanelContainer.new()
	inner.custom_minimum_size = Vector2(960.0, 0.0)
	inner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var st: StyleBoxFlat = DeusUiKit.make_frost_card_style(DeusUiKit.L_ACCENT, 18, true, 24.0, 20.0)
	st.shadow_size = 24
	st.shadow_color = Color(0.28, 0.20, 0.12, 0.24)
	inner.add_theme_stylebox_override("panel", st)
	center.add_child(inner)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	inner.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	v.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(_title_lbl, 22, DeusUiKit.L_TEXT)
	hdr.add_child(_title_lbl)

	var active_pill := PanelContainer.new()
	var ap_st := StyleBoxFlat.new()
	ap_st.bg_color = Color(DeusUiKit.L_OK.r, DeusUiKit.L_OK.g, DeusUiKit.L_OK.b, 0.14)
	ap_st.border_color = Color(DeusUiKit.L_OK.r, DeusUiKit.L_OK.g, DeusUiKit.L_OK.b, 0.40)
	ap_st.set_border_width_all(1)
	ap_st.set_corner_radius_all(999)
	ap_st.content_margin_left = 12.0
	ap_st.content_margin_right = 12.0
	ap_st.content_margin_top = 4.0
	ap_st.content_margin_bottom = 4.0
	active_pill.add_theme_stylebox_override("panel", ap_st)
	hdr.add_child(active_pill)

	_active_badge_lbl = Label.new()
	DeusUiKit.style_label(_active_badge_lbl, 12, DeusUiKit.L_OK)
	active_pill.add_child(_active_badge_lbl)

	v.add_child(DeusUiKit.make_warm_separator())

	_slots_row = HBoxContainer.new()
	_slots_row.name = "SaveSlotsRow"
	_slots_row.add_theme_constant_override("separation", 16)
	v.add_child(_slots_row)

	v.add_child(DeusUiKit.make_warm_separator())

	_close_btn = Button.new()
	_close_btn.name = "CloseSaveSlotsButton"
	_close_btn.custom_minimum_size = Vector2(0.0, 40.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_frost_button(_close_btn, 14, true, DeusUiKit.L_OK, 10)
	_close_btn.pressed.connect(close_panel)
	v.add_child(_close_btn)

	_confirm_dialog = CONFIRM_SCRIPT.new() as PanelContainer
	_confirm_dialog.name = "SaveSlotsConfirmDialog"
	add_child(_confirm_dialog)


func refresh() -> void:
	LANG.apply_direction(self)
	if _title_lbl != null:
		_title_lbl.text = LANG.pick("💾 Save & Load Slots", "💾 الحفظ والتحميل — 3 خانات")
	if _close_btn != null:
		_close_btn.text = LANG.pick("✔ Close", "✔ إغلاق")

	var cs: Node = get_node_or_null("/root/CampaignState")
	var comp: int = int(cs.call("get_completed_count")) if cs != null else 0
	var total: int = int(cs.call("get_stage_count")) if cs != null else FLOW.get_stage_count()
	if _active_badge_lbl != null:
		_active_badge_lbl.text = LANG.pick("Active Progress: %d / %d", "التقدم الحالي: %d / %d") % [comp, total]

	if _slots_row == null:
		return
	for ch: Node in _slots_row.get_children():
		ch.queue_free()

	var slots: Array[Dictionary] = SLOTS_MGR.get_all_slots()
	for meta: Dictionary in slots:
		_slots_row.add_child(_make_slot_card(meta))


func _slot_accent(slot_idx: int) -> Color:
	match slot_idx:
		0:
			return DeusUiKit.L_PURPLE
		1:
			return DeusUiKit.L_ACCENT
		_:
			return DeusUiKit.L_OK


func _make_slot_card(meta: Dictionary) -> PanelContainer:
	var idx: int = int(meta.get("slot_index", 0))
	var exists: bool = bool(meta.get("exists", false))
	var is_auto: bool = bool(meta.get("is_autosave", idx == 0))
	var accent: Color = _slot_accent(idx)

	var card := PanelContainer.new()
	card.name = "SaveSlotCard_%d" % idx
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_st: StyleBoxFlat = DeusUiKit.make_frost_card_style(
		accent if exists else DeusUiKit.L_BORDER,
		16,
		exists,
		14.0,
		14.0
	)
	if not exists:
		card_st.bg_color = DeusUiKit.L_SURFACE_ALT
	card_st.shadow_size = 8
	card.add_theme_stylebox_override("panel", card_st)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	# 1. عنوان الخانة والشارة
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)

	var slot_title := Label.new()
	if is_auto:
		slot_title.text = LANG.pick("⚡ Auto-Save", "⚡ حفظ تلقائي")
	else:
		slot_title.text = LANG.pick("Slot %d" % idx, "خانة %d" % idx)
	slot_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(slot_title, 15, DeusUiKit.L_TEXT)
	top.add_child(slot_title)

	var pill_txt: String = LANG.pick("Empty", "فارغة")
	var pill_col: Color = DeusUiKit.L_TEXT_SUBTLE
	if exists:
		pill_txt = LANG.pick("Auto-Saved", "تلقائي") if is_auto else LANG.pick("Saved", "محفوظة")
		pill_col = accent
	top.add_child(DeusUiKit.make_frost_badge(pill_txt, pill_col, 11))

	# 2. الصورة المصغّرة 16:9
	var thumb_wrap := PanelContainer.new()
	thumb_wrap.custom_minimum_size = Vector2(0.0, 128.0)
	thumb_wrap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var t_st := StyleBoxFlat.new()
	t_st.bg_color = Color("#EAE0D0")
	t_st.set_corner_radius_all(10)
	thumb_wrap.add_theme_stylebox_override("panel", t_st)
	v.add_child(thumb_wrap)

	if exists:
		var tex: Texture2D = SLOTS_MGR.load_slot_thumbnail(idx)
		if tex == null:
			tex = _fallback_stage_texture(str(meta.get("last_stage_id", "")))
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			thumb_wrap.add_child(tr)
		else:
			thumb_wrap.add_child(_make_empty_thumb("🎮", LANG.pick("Snapshot Ready", "لقطة محفوظة")))
	else:
		thumb_wrap.add_child(_make_empty_thumb("💾", LANG.pick("Empty Slot", "خانة فارغة")))

	# 3. بيانات الحفظ
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 3)
	info_box.custom_minimum_size = Vector2(0.0, 62.0)
	v.add_child(info_box)

	if exists:
		var name_lbl := Label.new()
		name_lbl.text = str(meta.get("slot_name", "DEUS"))
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		DeusUiKit.style_label(name_lbl, 13, DeusUiKit.L_TEXT)
		info_box.add_child(name_lbl)

		var prog_lbl := Label.new()
		prog_lbl.text = LANG.pick(
			"📊 %d/%d stages  |  🧬 Lv.%d" % [
				int(meta.get("completed_stages", 0)),
				int(meta.get("total_stages", FLOW.get_stage_count())),
				int(meta.get("commander_level", 1)),
			],
			"📊 %d/%d مراحل  |  🧬 مستوى %d" % [
				int(meta.get("completed_stages", 0)),
				int(meta.get("total_stages", FLOW.get_stage_count())),
				int(meta.get("commander_level", 1)),
			]
		)
		DeusUiKit.style_label(prog_lbl, 12, accent)
		info_box.add_child(prog_lbl)

		var time_lbl := Label.new()
		var pt: String = SLOTS_MGR.format_playtime(int(meta.get("playtime_sec", 0)))
		time_lbl.text = "📅 %s  |  ⏱ %s" % [str(meta.get("saved_date_str", "—")), pt]
		DeusUiKit.style_label(time_lbl, 11, DeusUiKit.L_TEXT_MUTED, false)
		info_box.add_child(time_lbl)
	else:
		var empty_lbl := Label.new()
		empty_lbl.text = LANG.pick("No save data stored yet.", "لا توجد بيانات حفظ بعد.")
		DeusUiKit.style_label(empty_lbl, 12, DeusUiKit.L_TEXT_SUBTLE)
		info_box.add_child(empty_lbl)

		var hint_lbl := Label.new()
		hint_lbl.text = LANG.pick("Click Save to capture progress.", "اضغط حفظ لتسجيل التقدم.")
		DeusUiKit.style_label(hint_lbl, 11, DeusUiKit.L_TEXT_SUBTLE)
		info_box.add_child(hint_lbl)

	# 4. أزرار الإجراءات: Save / Load / Delete
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	v.add_child(btns)

	var save_btn := Button.new()
	save_btn.name = "SaveSlotBtn_%d" % idx
	save_btn.text = LANG.pick("Save", "حفظ")
	save_btn.focus_mode = Control.FOCUS_NONE
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_frost_button(save_btn, 12, true, accent, 8)
	save_btn.pressed.connect(func() -> void: _on_save_clicked(idx, exists))
	btns.add_child(save_btn)

	var load_btn := Button.new()
	load_btn.name = "LoadSlotBtn_%d" % idx
	load_btn.text = LANG.pick("Load", "تحميل")
	load_btn.disabled = not exists
	load_btn.focus_mode = Control.FOCUS_NONE
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_frost_button(load_btn, 12, false, DeusUiKit.L_OK, 8)
	load_btn.pressed.connect(func() -> void: _on_load_clicked(idx))
	btns.add_child(load_btn)

	var del_btn := Button.new()
	del_btn.name = "DeleteSlotBtn_%d" % idx
	del_btn.text = LANG.pick("🗑", "🗑")
	del_btn.disabled = not exists
	del_btn.focus_mode = Control.FOCUS_NONE
	del_btn.custom_minimum_size = Vector2(42.0, 0.0)
	del_btn.tooltip_text = LANG.pick("Delete Slot", "حذف الخانة")
	DeusUiKit.style_frost_button(del_btn, 12, false, DeusUiKit.L_DANGER, 8)
	del_btn.pressed.connect(func() -> void: _on_delete_clicked(idx))
	btns.add_child(del_btn)

	return card


func _make_empty_thumb(icon_txt: String, label_txt: String) -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	c.add_child(vb)

	var ico := Label.new()
	ico.text = icon_txt
	ico.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(ico, 28, DeusUiKit.L_TEXT_SUBTLE, false)
	vb.add_child(ico)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(lbl, 11, DeusUiKit.L_TEXT_SUBTLE)
	vb.add_child(lbl)
	return c


func _fallback_stage_texture(stage_id: String) -> Texture2D:
	var bg_id: String = "deus_reboot_citadel"
	if stage_id.contains("lost_signal") or stage_id.contains("unknown_code"):
		bg_id = "oracle_signal_sanctum"
	elif stage_id.contains("economy") or stage_id.contains("gods_at_war"):
		bg_id = "ares_iron_front"
	elif stage_id.contains("gaia") or stage_id.contains("golden_city"):
		bg_id = "gaia_bio_domain"
	return BG_CATALOG.load_texture_by_id(bg_id)


func _on_save_clicked(slot_idx: int, already_exists: bool) -> void:
	if already_exists and _confirm_dialog != null:
		_confirm_dialog.call(
			"open_confirm",
			"overwrite",
			LANG.pick("Confirm Overwrite", "تأكيد الاستبدال"),
			LANG.pick(
				"Overwrite Slot %d with your current campaign progress?" % slot_idx,
				"هل تريد استبدال بيانات الخانة %d بالتقدم الحالي؟" % slot_idx
			),
			LANG.pick("Overwrite", "استبدال"),
			func() -> void: _perform_save(slot_idx)
		)
	else:
		_perform_save(slot_idx)


func _perform_save(slot_idx: int) -> void:
	# نُخفي اللوحة مؤقتًا فقط إذا لم نكن في headless؟ نبقي اللقطة واضحة من الـ viewport
	var res: Dictionary = SLOTS_MGR.save_to_slot(slot_idx, get_viewport())
	if bool(res.get("ok", false)):
		refresh()
		slot_saved.emit(slot_idx)
		if _confirm_dialog != null:
			_confirm_dialog.call(
				"open_notice",
				"success",
				LANG.pick("Save Successful", "تم الحفظ بنجاح"),
				LANG.pick(
					"Your progress was saved to Slot %d." % slot_idx,
					"تم حفظ تقدمك في الخانة %d بنجاح." % slot_idx
				)
			)
	elif _confirm_dialog != null:
		_confirm_dialog.call(
			"open_notice",
			"error",
			LANG.pick("Save Failed", "تعذر الحفظ"),
			LANG.pick("Could not write save slot data.", "تعذر كتابة بيانات الحفظ على القرص.")
		)


func _on_load_clicked(slot_idx: int) -> void:
	var res: Dictionary = SLOTS_MGR.load_from_slot(slot_idx, get_tree())
	if bool(res.get("ok", false)):
		refresh()
		slot_loaded.emit(slot_idx)
		if _confirm_dialog != null:
			_confirm_dialog.call(
				"open_notice",
				"success",
				LANG.pick("Load Successful", "تم التحميل بنجاح"),
				LANG.pick(
					"Loaded progress from Slot %d." % slot_idx,
					"تم استرجاع التقدم من الخانة %d بنجاح." % slot_idx
				)
			)
	elif _confirm_dialog != null:
		_confirm_dialog.call(
			"open_notice",
			"error",
			LANG.pick("Load Failed", "فشل التحميل"),
			LANG.pick("Save slot is missing or corrupted.", "ملف الحفظ غير موجود أو تالف.")
		)


func _on_delete_clicked(slot_idx: int) -> void:
	if _confirm_dialog == null:
		return
	_confirm_dialog.call(
		"open_confirm",
		"delete",
		LANG.pick("Confirm Delete", "تأكيد الحذف"),
		LANG.pick(
			"Permanently delete Slot %d and its thumbnail?" % slot_idx,
			"هل تريد حذف الخانة %d والصورة المصغّرة نهائيًا؟" % slot_idx
		),
		LANG.pick("Delete", "حذف"),
		func() -> void:
			SLOTS_MGR.delete_slot(slot_idx)
			refresh()
			slot_deleted.emit(slot_idx)
	)
