class_name RTSCommanderRPGPanel
extends PanelContainer

# cspell:disable
## واجهة تطوير القائد RPG (4 مسارات) والدبلوماسية والنهايات الخمس (Phase 4 | GDD v1.0).
## ترتبط مباشرةً بـ CampaignState لعرض وترقية المسارات ومراقبة علاقات الفصائل والنهاية المتوقعة.

signal tracks_updated()

const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const LANG := preload("res://scripts/core/rts_language.gd")
const COMMANDER_RPG := preload("res://scripts/core/rts_commander_rpg.gd")
const DECISIONS := preload("res://scripts/core/rts_campaign_decisions.gd")

var _title_lbl: Label = null
var _meta_lbl: Label = null
var _tracks_vbox: VBoxContainer = null
var _diplomacy_vbox: VBoxContainer = null
var _ending_title_lbl: Label = null
var _ending_desc_lbl: Label = null
var _close_btn: Button = null
var _upgrade_buttons: Dictionary = {} # track_id -> Button


func _ready() -> void:
	visible = false
	_build_ui()


func open_panel() -> void:
	visible = true
	refresh()


func close_panel() -> void:
	visible = false


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var dim := ColorRect.new()
	dim.color = Color(0.20, 0.16, 0.12, 0.44)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var inner := PanelContainer.new()
	inner.custom_minimum_size = Vector2(740.0, 510.0)
	var st: StyleBoxFlat = UI_KIT.make_frost_card_style(UI_KIT.L_PURPLE, 18, true, 22.0, 16.0)
	st.shadow_size = 24
	st.shadow_color = Color(0.28, 0.20, 0.12, 0.24)
	inner.add_theme_stylebox_override("panel", st)
	center.add_child(inner)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	inner.add_child(v)

	_title_lbl = Label.new()
	UI_KIT.style_label(_title_lbl, 20, UI_KIT.L_TEXT)
	v.add_child(_title_lbl)

	_meta_lbl = Label.new()
	UI_KIT.style_label(_meta_lbl, 13, UI_KIT.L_WARN)
	v.add_child(_meta_lbl)

	v.add_child(UI_KIT.make_warm_separator())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(690.0, 345.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)

	var rpg_hdr := Label.new()
	rpg_hdr.text = LANG.pick("Section 1 — Commander RPG Tracks (4 Paths)", "القسم 1 — مسارات تطوير القائد (4 مسارات)")
	UI_KIT.style_label(rpg_hdr, 14, UI_KIT.L_OK)
	body.add_child(rpg_hdr)

	_tracks_vbox = VBoxContainer.new()
	_tracks_vbox.add_theme_constant_override("separation", 6)
	body.add_child(_tracks_vbox)

	body.add_child(UI_KIT.make_warm_separator())

	var dip_hdr := Label.new()
	dip_hdr.text = LANG.pick("Section 2 — Faction Standing & Projected Ending", "القسم 2 — العلاقات الدبلوماسية والنهاية المتوقعة")
	UI_KIT.style_label(dip_hdr, 14, UI_KIT.L_ACCENT)
	body.add_child(dip_hdr)

	_diplomacy_vbox = VBoxContainer.new()
	_diplomacy_vbox.add_theme_constant_override("separation", 4)
	body.add_child(_diplomacy_vbox)

	var end_box := PanelContainer.new()
	var est := StyleBoxFlat.new()
	est.bg_color = Color("#F5F0FE")
	est.border_color = UI_KIT.L_PURPLE.lerp(UI_KIT.L_BORDER, 0.30)
	est.set_border_width_all(1)
	est.set_corner_radius_all(12)
	est.content_margin_left = 14.0
	est.content_margin_right = 14.0
	est.content_margin_top = 10.0
	est.content_margin_bottom = 10.0
	end_box.add_theme_stylebox_override("panel", est)
	body.add_child(end_box)

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 4)
	end_box.add_child(ev)

	_ending_title_lbl = Label.new()
	UI_KIT.style_label(_ending_title_lbl, 14, UI_KIT.L_PURPLE)
	ev.add_child(_ending_title_lbl)

	_ending_desc_lbl = Label.new()
	_ending_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI_KIT.style_label(_ending_desc_lbl, 12, UI_KIT.L_TEXT_MUTED)
	ev.add_child(_ending_desc_lbl)

	_close_btn = Button.new()
	_close_btn.name = "CloseCommanderRPGButton"
	_close_btn.custom_minimum_size = Vector2(0.0, 38.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	UI_KIT.style_frost_button(_close_btn, 13, true, UI_KIT.L_OK, 10)
	_close_btn.pressed.connect(close_panel)
	v.add_child(_close_btn)


func _get_campaign_state() -> Node:
	if not is_inside_tree() or get_tree() == null or get_tree().root == null:
		return null
	return get_tree().root.get_node_or_null("CampaignState")


func refresh() -> void:
	LANG.apply_direction(self)
	if _title_lbl != null:
		_title_lbl.text = LANG.pick("🧬 DEUS Commander RPG & Diplomacy", "🧬 تطوير القائد DEUS والعلاقات الدبلوماسية")
	if _close_btn != null:
		_close_btn.text = LANG.pick("✔ Close", "✔ إغلاق")

	var cs: Node = _get_campaign_state()
	var lvl: int = int(cs.call("get_commander_level")) if cs != null and cs.has_method("get_commander_level") else 1
	var xp: int = int(cs.get("commander_xp")) if cs != null else 0
	var pts: int = int(cs.get("commander_points")) if cs != null else 0
	var tracks: Dictionary = (
		cs.get("commander_tracks") as Dictionary
		if cs != null and cs.get("commander_tracks") is Dictionary
		else COMMANDER_RPG.default_tracks()
	)
	var skirm_w: int = int(cs.get("skirmish_wins")) if cs != null else 0

	if _meta_lbl != null:
		_meta_lbl.text = LANG.pick(
			"Commander Lv.%d (%d XP)   |   Skill Points: %d   |   Skirmish Wins: %d" % [lvl, xp, pts, skirm_w],
			"مستوى القائد: %d (%d XP)   |   نقاط المهارة: %d   |   انتصارات Skirmish: %d" % [lvl, xp, pts, skirm_w]
		)

	_rebuild_tracks(tracks, pts)
	_rebuild_diplomacy(cs)


func _rebuild_tracks(tracks: Dictionary, pts: int) -> void:
	if _tracks_vbox == null:
		return
	for ch: Node in _tracks_vbox.get_children():
		ch.queue_free()
	_upgrade_buttons.clear()

	for spec: Dictionary in COMMANDER_RPG.get_all_tracks():
		var tid: String = str(spec["id"])
		var cur_lvl: int = clampi(int(tracks.get(tid, 0)), 0, COMMANDER_RPG.MAX_LEVEL)
		var raw_accent := Color.from_string(str(spec.get("accent", "#39A7DF")), UI_KIT.L_ACCENT)
		var accent: Color = UI_KIT.light_safe_accent(raw_accent)

		var row_panel := PanelContainer.new()
		var pst: StyleBoxFlat = UI_KIT.make_frost_subcard_style(accent, 10, 12.0, 8.0)
		row_panel.add_theme_stylebox_override("panel", pst)
		_tracks_vbox.add_child(row_panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		row_panel.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info)

		var pips: String = ""
		for p_idx: int in range(COMMANDER_RPG.MAX_LEVEL):
			pips += "◆ " if p_idx < cur_lvl else "◇ "

		var t_lbl := Label.new()
		t_lbl.text = "%s %s  [%s] (%d/%d)" % [str(spec["icon"]), COMMANDER_RPG.get_track_title(tid), pips.strip_edges(), cur_lvl, COMMANDER_RPG.MAX_LEVEL]
		UI_KIT.style_label(t_lbl, 13, accent)
		info.add_child(t_lbl)

		var d_lbl := Label.new()
		d_lbl.text = COMMANDER_RPG.get_track_desc(tid)
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UI_KIT.style_label(d_lbl, 11, UI_KIT.L_TEXT_MUTED)
		info.add_child(d_lbl)

		var up_btn := Button.new()
		up_btn.name = "UpgradeTrack_" + tid
		up_btn.focus_mode = Control.FOCUS_NONE
		up_btn.custom_minimum_size = Vector2(126.0, 34.0)
		if cur_lvl >= COMMANDER_RPG.MAX_LEVEL:
			up_btn.text = LANG.pick("MAX", "مكتمل")
			up_btn.disabled = true
		else:
			up_btn.text = LANG.pick("+ Upgrade (1pt)", "+ ترقية (1 نقطة)")
			up_btn.disabled = pts <= 0
		up_btn.pressed.connect(func() -> void: _on_upgrade_pressed(tid))
		UI_KIT.style_frost_button(up_btn, 12, not up_btn.disabled, accent, 8)
		hbox.add_child(up_btn)
		_upgrade_buttons[tid] = up_btn


func _on_upgrade_pressed(track_id: String) -> void:
	var cs: Node = _get_campaign_state()
	if cs != null and cs.has_method("upgrade_commander_track"):
		if bool(cs.call("upgrade_commander_track", track_id)):
			tracks_updated.emit()
	refresh()


func _rebuild_diplomacy(cs: Node) -> void:
	if _diplomacy_vbox != null:
		for ch: Node in _diplomacy_vbox.get_children():
			ch.queue_free()
		for fid: String in DECISIONS.RIVAL_FACTIONS:
			var val: int = int(cs.call("get_faction_standing", fid)) if cs != null and cs.has_method("get_faction_standing") else 0
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			_diplomacy_vbox.add_child(row)

			var flbl := Label.new()
			flbl.text = fid.to_upper()
			flbl.custom_minimum_size = Vector2(110.0, 0.0)
			UI_KIT.style_label(flbl, 12, UI_KIT.L_TEXT)
			row.add_child(flbl)

			var bar := ProgressBar.new()
			bar.min_value = -100.0
			bar.max_value = 100.0
			bar.value = float(val)
			bar.show_percentage = false
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.custom_minimum_size = Vector2(200.0, 14.0)
			UI_KIT.style_frost_progress_bar(bar, UI_KIT.L_OK if val >= 0 else UI_KIT.L_DANGER)
			row.add_child(bar)

			var vlbl := Label.new()
			vlbl.text = "%+d" % val
			vlbl.custom_minimum_size = Vector2(54.0, 0.0)
			UI_KIT.style_label(vlbl, 12, UI_KIT.L_OK if val >= 0 else UI_KIT.L_DANGER)
			row.add_child(vlbl)

	var choices_count: int = (cs.get("moral_choices") as Dictionary).size() if cs != null and cs.get("moral_choices") is Dictionary else 0
	var ending: Dictionary = (
		cs.call("evaluate_campaign_ending", false) as Dictionary
		if cs != null and cs.has_method("evaluate_campaign_ending")
		else DECISIONS.get_ending("the_perfect_order")
	)
	var eid: String = str(ending.get("id", "the_perfect_order"))
	if _ending_title_lbl != null:
		_ending_title_lbl.text = LANG.pick(
			"Projected Ending (%d choices): %s" % [choices_count, DECISIONS.get_ending_title(eid)],
			"النهاية المتوقعة (%d قرارات): %s" % [choices_count, DECISIONS.get_ending_title(eid)]
		)
	if _ending_desc_lbl != null:
		_ending_desc_lbl.text = DECISIONS.get_ending_epilogue(eid)
