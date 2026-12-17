class_name RTSScenarioPentagonUI
extends RefCounted

## مساعدات واجهة المسرح الخماسي: لوحة النصر، رصيف البناء، ولوحة الدبلوماسية ومسارات النصر.

const REGISTRY := preload("res://scripts/core/rts_conflict_registry.gd")
const FACTION_CATALOG := preload("res://scripts/core/rts_faction_catalog.gd")
const THEATER_DIPLO_SCRIPT := preload("res://scripts/core/rts_theater_diplomacy.gd")
const CLASSIC_FRAME := preload("res://ui/hud/rts_classic_hud_frame.gd")


static func build_victory_panel(
	hud_root: Control,
	on_next_arena: Callable,
	on_rotate_factions: Callable,
	on_open_hub: Callable
) -> Dictionary:
	var victory_panel := PanelContainer.new()
	victory_panel.name = "VictoryPanel"
	victory_panel.visible = false
	victory_panel.set_anchors_preset(Control.PRESET_CENTER)
	victory_panel.offset_left = -260.0
	victory_panel.offset_top = -135.0
	victory_panel.offset_right = 260.0
	victory_panel.offset_bottom = 135.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.07, 0.14, 0.97)
	st.border_color = DeusUiKit.C_OK
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 20.0
	st.content_margin_right = 20.0
	st.content_margin_top = 18.0
	st.content_margin_bottom = 18.0
	victory_panel.add_theme_stylebox_override("panel", st)
	hud_root.add_child(victory_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	victory_panel.add_child(v)

	var ttl := Label.new()
	ttl.text = "✅ حُسمت السيطرة التكتيكية على المسرح الخماسي!"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(ttl, 18, DeusUiKit.C_OK)
	v.add_child(ttl)

	var desc_lbl := Label.new()
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(desc_lbl, 13, DeusUiKit.C_TEXT)
	v.add_child(desc_lbl)

	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)

	var next_btn := Button.new()
	next_btn.text = "▶ الانتقال للساحة المقابلة"
	next_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(next_btn, 12)
	next_btn.pressed.connect(on_next_arena)
	h.add_child(next_btn)

	var rot_btn := Button.new()
	rot_btn.text = "🎲 إعادة بتوزيع فصائل جديد"
	rot_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(rot_btn, 12)
	rot_btn.pressed.connect(on_rotate_factions)
	h.add_child(rot_btn)

	var hub_btn := Button.new()
	hub_btn.text = "⚔️ مركز السيناريوهات"
	hub_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(hub_btn, 12)
	hub_btn.pressed.connect(on_open_hub)
	h.add_child(hub_btn)

	return {
		"panel": victory_panel,
		"desc_lbl": desc_lbl,
		"next_btn": next_btn,
	}


static func refresh_build_dock(
	build_dock_grid: HFlowContainer,
	constructible_keys: Array[String],
	building_labels_ar: Dictionary,
	player_faction_id: String,
	player_built_keys: Dictionary,
	building_manager: Node2D,
	on_hide_dock: Callable
) -> void:
	if build_dock_grid == null:
		return
	for ch: Node in build_dock_grid.get_children():
		ch.queue_free()
	for bkey: String in constructible_keys:
		var b_res: Resource = FACTION_CATALOG.load_building_data(player_faction_id, bkey)
		if b_res == null:
			continue
		var btn := Button.new()
		btn.name = "DockBuildBtn_%s" % bkey
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(96.0, 92.0)
		var b_cost: int = int(b_res.get("alloy_cost"))
		var e_out: int = int(b_res.get("energy_output"))
		var e_in: int = int(b_res.get("energy_consume"))
		var built: bool = bool(player_built_keys.get(bkey, false))
		btn.pressed.connect(func() -> void:
			if building_manager != null:
				building_manager.call("start_placement", b_res)
				on_hide_dock.call()
		)
		var vb := VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 2)
		btn.add_child(vb)
		var s_path: String = str(b_res.get("sprite_path"))
		if ResourceLoader.exists(s_path):
			var icon_rect := TextureRect.new()
			icon_rect.texture = load(s_path) as Texture2D
			icon_rect.custom_minimum_size = Vector2(44.0, 44.0)
			icon_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(icon_rect)
		var e_txt: String = "+%d⚡" % e_out if e_out > 0 else ("-%d⚡" % e_in if e_in > 0 else "")
		var lbl := Label.new()
		lbl.text = "%s%s\n%d 🔩 %s" % ["✅ " if built else "", str(building_labels_ar.get(bkey, bkey)), b_cost, e_txt]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 9)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(lbl)
		build_dock_grid.add_child(btn)
	CLASSIC_FRAME.style_hud_buttons(build_dock_grid, Color("#C8A45D"))


static func refresh_pentagon_panel(ctx: Dictionary) -> void:
	var diplo_rows_box: VBoxContainer = ctx.get("diplo_rows_box") as VBoxContainer
	var theater_diplomacy: Node = ctx.get("theater_diplomacy") as Node
	if diplo_rows_box == null or theater_diplomacy == null:
		return

	var player_faction_id: String = str(ctx.get("player_faction_id", "deus"))
	var multi_faction_director: Node = ctx.get("multi_faction_director") as Node
	var ai_hq_nodes: Dictionary = ctx.get("ai_hq_nodes", {}) as Dictionary
	var rts_camera: Camera2D = ctx.get("rts_camera") as Camera2D
	var economy: Node = ctx.get("economy") as Node
	var player_built_keys: Dictionary = ctx.get("player_built_keys", {}) as Dictionary
	var objective_nodes: Array = ctx.get("objective_nodes", []) as Array
	var victory_paths_lbl: Label = ctx.get("victory_paths_lbl") as Label
	var on_alert: Callable = ctx.get("on_alert") as Callable
	var on_refresh: Callable = ctx.get("on_refresh") as Callable

	for ch: Node in diplo_rows_box.get_children():
		ch.queue_free()

	for fid: String in REGISTRY.get_faction_ids():
		if fid == player_faction_id:
			continue
		var fac: Dictionary = REGISTRY.get_faction(fid)
		var standing: int = int(theater_diplomacy.call("get_standing", player_faction_id, fid))
		var st_id: String = str(theater_diplomacy.call("get_relation_state", player_faction_id, fid))
		var st_lbl: String = str(THEATER_DIPLO_SCRIPT.state_label_ar(st_id))
		var built_n: int = int(multi_faction_director.call("get_built_count", fid)) if multi_faction_director != null else 1
		var col := Color.from_string(str(fac.get("accent_color", "#94A3B8")), Color("#94A3B8"))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		diplo_rows_box.add_child(row)

		var l_info := Label.new()
		l_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_info.text = "● %s | منشآت: %d/8 | %s (%d)" % [fid.to_upper(), built_n, st_lbl, standing]
		DeusUiKit.style_label(l_info, 11, col)
		row.add_child(l_info)

		var focus_btn := Button.new()
		focus_btn.text = "👁️"
		focus_btn.focus_mode = Control.FOCUS_NONE
		DeusUiKit.style_button(focus_btn, 10)
		focus_btn.pressed.connect(func() -> void:
			var hq_v: Variant = ai_hq_nodes.get(fid)
			if is_instance_valid(hq_v) and hq_v is Node2D and rts_camera != null:
				rts_camera.focus_on((hq_v as Node2D).global_position)
		)
		row.add_child(focus_btn)

		var aid_btn := Button.new()
		aid_btn.text = "🔩 معونة (+25)"
		aid_btn.focus_mode = Control.FOCUS_NONE
		DeusUiKit.style_button(aid_btn, 10)
		aid_btn.pressed.connect(func() -> void:
			if economy != null and bool(economy.call("spend_alloys", 40)):
				theater_diplomacy.call("adjust_standing", player_faction_id, fid, 25)
				on_refresh.call()
			else:
				on_alert.call("🔩 يلزم 40 سبيكة لإرسال معونة دبلوماسية.")
		)
		row.add_child(aid_btn)

		var pact_btn := Button.new()
		pact_btn.text = "🤝 تحالف" if st_id != "allied" else "⚔️ خصومة"
		pact_btn.focus_mode = Control.FOCUS_NONE
		DeusUiKit.style_button(pact_btn, 10)
		pact_btn.pressed.connect(func() -> void:
			if st_id == "allied":
				theater_diplomacy.call("declare_rivalry", player_faction_id, fid)
			elif bool(player_built_keys.get("diplomatic_tower", false)):
				theater_diplomacy.call("form_alliance", player_faction_id, fid)
			else:
				theater_diplomacy.call("form_ceasefire", player_faction_id, fid)
				on_alert.call("🏛️ تم توقيع هدنة! التحالف الكامل يتطلب بناء برج الخارجية.")
			on_refresh.call()
		)
		row.add_child(pact_btn)

	if victory_paths_lbl != null:
		var cap_n: int = 0
		for item_v: Variant in objective_nodes:
			if item_v is Dictionary and bool((item_v as Dictionary).get("captured", false)):
				cap_n += 1
		var allies_n: int = int(theater_diplomacy.call("count_allies_for", player_faction_id))
		var b_cnt: int = player_built_keys.size()
		var al_v: int = int(economy.get("alloys")) if economy != null else 0
		var dt_v: int = int(economy.get("data_res")) if economy != null else 0
		victory_paths_lbl.text = (
			"مسارات النصر الأربعة:\n"
			+ "1) المحاور و Prime Nexus: %d/%d  |  2) تحالف الفصائل (مع برج الخارجية): %d/3 حلفاء\n"
			+ "3) التفوق العلمي/الاقتصادي: %d/6 منشآت (%d/1200 🔩 | %d/200 💾)  |  4) هيمنة التزامن: تحييد المقرات المعادية"
		) % [cap_n, objective_nodes.size(), allies_n, b_cnt, al_v, dt_v]
