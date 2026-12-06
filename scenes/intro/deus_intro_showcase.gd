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
	latin_styler: Callable
) -> void:
	if showcase_box == null:
		return
	for ch: Node in showcase_box.get_children():
		showcase_box.remove_child(ch)
		ch.free()

	match kind:
		"prime_core":
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_EMBLEM, "◈ PRIME CODE // 2189", Color("#00D4FF"), 42.0, tex_loader))
		"signal_lost":
			showcase_box.add_child(make_holo_card("", "⚠ BROADCAST OFFLINE — 0.00 Hz", Color("#FF5252"), 0.0, tex_loader))
		"deus_awakening":
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_EMBLEM, "DEUS CORE ONLINE", Color("#00FFA3"), 40.0, tex_loader))
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_CC, LANG.pick("Command Center", "مركز القيادة"), Color("#00D4FF"), 56.0, tex_loader))
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_BOT, LANG.pick("Response Squad", "فرقة الردع"), Color("#38BDF8"), 52.0, tex_loader))
		"cyber_olympics":
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_BOT, "DEUS • SYNC 100%", Color("#00D4FF"), 52.0, tex_loader))
			var vs_lbl := Label.new()
			vs_lbl.text = "⚡  STANDBY 5s  ⚡"
			vs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if latin_styler.is_valid():
				latin_styler.call(vs_lbl, 14, Color("#38BDF8"), true)
			showcase_box.add_child(vs_lbl)
			showcase_box.add_child(make_holo_card(DATA.ASSET_ARES_MECH, "ARES • CALIBRATING", Color("#FB923C"), 56.0, tex_loader))
		"thrones_1":
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_EMBLEM, LANG.pick("DEUS • Order", "DEUS • هندسة الوجود"), Color("#00D4FF"), 40.0, tex_loader))
			showcase_box.add_child(make_holo_card(DATA.ASSET_ARES_EMBLEM, LANG.pick("ARES • Force", "ARES • قوة الحركة"), Color("#FB923C"), 40.0, tex_loader))
			showcase_box.add_child(make_holo_card(DATA.ASSET_ORACLE_CHAMP, LANG.pick("◈ ORACLE • Foresight", "◈ ORACLE • الاستبصار"), Color("#B388FF"), 52.0, tex_loader))
		"thrones_2":
			showcase_box.add_child(make_holo_card(DATA.ASSET_GAIA_EMBLEM, LANG.pick("GAIA • Nature", "GAIA • حكم الطبيعة"), Color("#00FFA3"), 40.0, tex_loader))
			showcase_box.add_child(make_holo_card(DATA.ASSET_GAIA_CHAMP, LANG.pick("Bio-Guardians", "حراس التوازن"), Color("#FBBF24"), 52.0, tex_loader))
			showcase_box.add_child(make_holo_card(DATA.ASSET_PROM_CHAMP, LANG.pick("🔥 PROMETHEUS • Light", "🔥 PROMETHEUS • نور الحدود"), Color("#FFD740"), 52.0, tex_loader))
		"all_factions":
			showcase_box.add_child(make_holo_card(DATA.ASSET_DEUS_EMBLEM, "DEUS", Color("#00D4FF"), 36.0, tex_loader))
			showcase_box.add_child(make_holo_card(DATA.ASSET_ARES_EMBLEM, "ARES", Color("#FB923C"), 36.0, tex_loader))
			showcase_box.add_child(make_holo_card(DATA.ASSET_ORACLE_HQ, "◈ ORACLE", Color("#B388FF"), 42.0, tex_loader))
			showcase_box.add_child(make_holo_card(DATA.ASSET_GAIA_EMBLEM, "GAIA", Color("#00FFA3"), 36.0, tex_loader))
			showcase_box.add_child(make_holo_card(DATA.ASSET_PROM_HQ, "🔥 PROMETHEUS", Color("#FFD740"), 42.0, tex_loader))
		_:
			showcase_box.add_child(make_holo_card("", "DEUS EX CODE", accent, 0.0, tex_loader))


static func make_holo_card(
	icon_path: String,
	caption: String,
	border_col: Color,
	img_size: float,
	tex_loader: Callable
) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.08, 0.16, 0.72)
	st.border_color = Color(border_col.r, border_col.g, border_col.b, 0.85)
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 10.0
	st.content_margin_right = 10.0
	st.content_margin_top = 6.0
	st.content_margin_bottom = 6.0
	card.add_theme_stylebox_override("panel", st)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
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

	var lbl := Label.new()
	lbl.text = caption
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI_KIT.style_label(lbl, 12, border_col)
	v.add_child(lbl)
	return card
# cspell:enable
