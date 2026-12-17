class_name DeusIntroShowcase
extends RefCounted

# cspell:disable
## منشئ بطاقات العرض الهولوغرامية للأصول والشعارات داخل لوحات المقدمة السينمائية.

const DATA := preload("res://scenes/intro/deus_intro_data.gd")
const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const LANG := preload("res://scripts/core/rts_language.gd")


static func rebuild_showcase(
	showcase_box: HBoxContainer,
	kind: String,
	accent: Color,
	tex_loader: Callable,
	latin_styler: Callable,
	on_hover: Callable = Callable()
) -> void:
	if showcase_box == null:
		return
	for ch: Node in showcase_box.get_children():
		showcase_box.remove_child(ch)
		ch.free()

	match kind:
		"prime_core":
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_OPERATOR, "◈ PRIME CODE // NR-07", Color("#00D4FF"), 96.0, tex_loader, "deus", on_hover))
		"signal_lost":
			showcase_box.add_child(make_holo_card("", "⚠ BROADCAST OFFLINE — 0.00 Hz", Color("#FF5252"), 0.0, tex_loader))
		"deus_awakening":
			showcase_box.add_child(make_holo_card(
				DATA.ASSET_DEUS_HERO_ART, LANG.pick("DEUS Commander", "قائد DEUS"),
				Color("#00FFA3"), 102.0, tex_loader, "deus", on_hover
			))
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_CC, LANG.pick("Command Center", "مركز القيادة"), Color("#00D4FF"), 96.0, tex_loader, "deus", on_hover))
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_BOT, LANG.pick("Response Squad", "فرقة الردع"), Color("#38BDF8"), 102.0, tex_loader, "deus", on_hover))
		"cyber_olympics":
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_BOT, "DEUS • SYNC 100%", Color("#00D4FF"), 108.0, tex_loader, "deus", on_hover))
			var vs_lbl := Label.new()
			vs_lbl.text = "⚡  STANDBY 5s  ⚡"
			vs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if latin_styler.is_valid():
				latin_styler.call(vs_lbl, 15, Color("#38BDF8"), true)
			showcase_box.add_child(vs_lbl)
			showcase_box.add_child(make_holo_card(DATA.ASSET_ARES_MECH, "ARES • CALIBRATING", Color("#FB923C"), 112.0, tex_loader, "ares", on_hover))
		"thrones_1":
			showcase_box.add_child(make_holo_card(
				DATA.ASSET_DEUS_HERO_ART, LANG.pick("DEUS • Order", "DEUS • هندسة الوجود"),
				Color("#00D4FF"), 110.0, tex_loader, "deus", on_hover
			))
			showcase_box.add_child(make_holo_card(
				DATA.ASSET_ARES_MECH, LANG.pick("ARES • Force", "ARES • قوة الحركة"),
				Color("#FB923C"), 110.0, tex_loader, "ares", on_hover
			))
			showcase_box.add_child(make_holo_card(
				DATA.ASSET_ORACLE_CHAMP, LANG.pick("◈ ORACLE • Foresight", "◈ ORACLE • الاستبصار"),
				Color("#B388FF"), 110.0, tex_loader, "oracle", on_hover
			))
		"thrones_2":
			showcase_box.add_child(make_holo_card(
				DATA.ASSET_GAIA_CHAMP, LANG.pick("GAIA • Nature", "GAIA • حكم الطبيعة"),
				Color("#00FFA3"), 110.0, tex_loader, "gaia", on_hover
			))
			showcase_box.add_child(make_holo_card(
				DATA.ASSET_DEUS_OPERATOR, LANG.pick("YOU • The Choice", "أنت • صانع القرار"),
				Color("#38BDF8"), 110.0, tex_loader, "deus", on_hover
			))
			showcase_box.add_child(make_holo_card(
				DATA.ASSET_PROM_CHAMP, LANG.pick("🔥 PROMETHEUS • Light", "🔥 PROMETHEUS • نور الحدود"),
				Color("#FFD740"), 110.0, tex_loader, "prometheus", on_hover
			))
		"all_factions":
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_BOT, "DEUS", Color("#00D4FF"), 96.0, tex_loader, "deus", on_hover))
			showcase_box.add_child(make_holo_card(DATA.ASSET_ARES_MECH, "ARES", Color("#FB923C"), 96.0, tex_loader, "ares", on_hover))
			showcase_box.add_child(make_holo_card(DATA.ASSET_ORACLE_CHAMP, "◈ ORACLE", Color("#B388FF"), 96.0, tex_loader, "oracle", on_hover))
			showcase_box.add_child(make_holo_card(DATA.ASSET_GAIA_CHAMP, "GAIA", Color("#00FFA3"), 96.0, tex_loader, "gaia", on_hover))
			showcase_box.add_child(make_holo_card(DATA.ASSET_PROM_CHAMP, "🔥 PROMETHEUS", Color("#FFD740"), 96.0, tex_loader, "prometheus", on_hover))
		_:
			showcase_box.add_child(make_holo_card("", "DEUS EX CODE", accent, 0.0, tex_loader))


static func make_holo_card(
	icon_path: String,
	caption: String,
	border_col: Color,
	img_size: float,
	tex_loader: Callable,
	faction_id: String = "",
	on_hover: Callable = Callable()
) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS if (not faction_id.is_empty() and on_hover.is_valid()) else Control.MOUSE_FILTER_IGNORE
	card.set_meta("faction_id", faction_id)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.08, 0.17, 0.78)
	st.border_color = Color(border_col.r, border_col.g, border_col.b, 0.88)
	st.set_border_width_all(1)
	st.border_width_top = 3
	st.set_corner_radius_all(10)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 8.0
	st.content_margin_bottom = 8.0
	card.add_theme_stylebox_override("panel", st)

	if not faction_id.is_empty() and on_hover.is_valid():
		var hover_st := st.duplicate() as StyleBoxFlat
		hover_st.bg_color = Color(border_col.r * 0.16, border_col.g * 0.16, border_col.b * 0.22, 0.90)
		hover_st.set_border_width_all(2)
		hover_st.border_width_top = 4
		card.mouse_entered.connect(func() -> void:
			card.add_theme_stylebox_override("panel", hover_st)
			on_hover.call(faction_id)
		)
		card.mouse_exited.connect(func() -> void:
			card.add_theme_stylebox_override("panel", st)
			on_hover.call("")
		)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)

	if not icon_path.is_empty() and ResourceLoader.exists(icon_path) and img_size > 0.0:
		var texture_rect := TextureRect.new()
		if tex_loader.is_valid():
			texture_rect.texture = tex_loader.call(icon_path) as Texture2D
		texture_rect.custom_minimum_size = Vector2(img_size, img_size)
		texture_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(texture_rect)

	var accent_bar := ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(maxf(img_size * 0.65, 48.0), 2.0)
	accent_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	accent_bar.color = Color(border_col.r, border_col.g, border_col.b, 0.72)
	accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(accent_bar)

	var lbl := Label.new()
	lbl.text = caption
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI_KIT.style_label(lbl, 12, border_col)
	v.add_child(lbl)
	return card
# cspell:enable
