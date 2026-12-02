class_name RTSBuildingContextMenu
extends Control

## قائمة مصغّرة بصور منتجات وترقية المنشأة تظهر عند النقر المزدوج (Double-Click) على أي منشأة على الخريطة.

signal produce_unit_requested(unit_id: String)
signal skill_research_requested(skill_id: String)
signal building_upgrade_requested(building_id: String)
signal bank_action_requested(action_id: String)
signal market_action_requested(action_id: String)
signal open_diplomacy_requested()

const TEX_RECON: String = "res://assets/processed/deus/units/deus_recon_drone.png"
const TEX_BOT: String = "res://assets/processed/deus/units/deus_combat_bot.png"
const TEX_TANK: String = "res://assets/processed/deus/vehicles/deus_medium_tank.png"
const TEX_ENG: String = "res://assets/cyberforge/characters/ENG-12_character.png"
const TEX_SHIELD: String = "res://assets/cyberforge/assets/DRN-D11_shield_drone.png"
const TEX_CHIP: String = "res://assets/cyberforge/assets/CYB-N99_neural_chip.png"
const TEX_RAIL: String = "res://assets/cyberforge/assets/WPN-R15_rail_rifle.png"
const TEX_TERM: String = "res://assets/cyberforge/assets/PRP-T01_cyber_terminal.png"
const TEX_GAIA_TROOPER: String = "res://assets/processed/gaia/units/gaia_trooper.png"
const TEX_GAIA_CHAMPION: String = "res://assets/processed/gaia/units/gaia_champion.png"
const TEX_GAIA_VEHICLE: String = "res://assets/processed/gaia/vehicles/gaia_vehicle.png"
const TEX_GAIA_RECON: String = "res://assets/processed/gaia/units/gaia_recon_drone.png"
const TEX_GAIA_MAINT: String = "res://assets/processed/gaia/units/gaia_maintenance_drone.png"
const TEX_GAIA_MEDEVAC: String = "res://assets/processed/gaia/vehicles/gaia_medevac_helicopter.png"

var progression_tree: Node = null
var market_research: Node = null
var mining_system: Node2D = null

var active_building: Node2D = null
var active_building_id: String = ""

var _panel: PanelContainer = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _cards_grid: HFlowContainer = null
var _upgrade_btn: Button = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_popup()


func _unhandled_input(event: InputEvent) -> void:
	if _panel == null or not _panel.visible:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and k.keycode == KEY_ESCAPE:
			close_menu()
			get_viewport().set_input_as_handled()


func _build_popup() -> void:
	_panel = PanelContainer.new()
	_panel.name = "BuildingContextPanel"
	_panel.visible = false
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.offset_left = -260.0
	_panel.offset_right = 260.0
	_panel.offset_top = -310.0
	_panel.offset_bottom = -64.0

	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.08, 0.16, 0.94)
	st.border_color = Color("#00D4FF")
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 10.0
	st.content_margin_bottom = 10.0
	_panel.add_theme_stylebox_override("panel", st)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 14)
	_title_lbl.add_theme_color_override("font_color", Color("#00D4FF"))
	hdr.add_child(_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(28.0, 26.0)
	close_btn.pressed.connect(close_menu)
	hdr.add_child(close_btn)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.add_theme_font_size_override("font_size", 11)
	_subtitle_lbl.add_theme_color_override("font_color", Color("#FDE047"))
	vbox.add_child(_subtitle_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0.0, 128.0)
	vbox.add_child(scroll)

	_cards_grid = HFlowContainer.new()
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 8)
	_cards_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_cards_grid)

	_upgrade_btn = Button.new()
	_upgrade_btn.name = "BuildingUpgradeButton"
	_upgrade_btn.focus_mode = Control.FOCUS_NONE
	_upgrade_btn.custom_minimum_size = Vector2(0.0, 32.0)
	_upgrade_btn.pressed.connect(func() -> void:
		if not active_building_id.is_empty():
			building_upgrade_requested.emit(active_building_id)
			refresh_active()
	)
	vbox.add_child(_upgrade_btn)


func is_open() -> bool:
	return _panel != null and _panel.visible


func close_menu() -> void:
	active_building = null
	active_building_id = ""
	if _panel != null:
		_panel.visible = false


func open_for_building(building: Node2D) -> void:
	if building == null or not is_instance_valid(building):
		return
	active_building = building
	active_building_id = str(building.call("get_building_id"))
	_panel.visible = true
	refresh_active()


func refresh_active() -> void:
	if not is_open() or active_building == null or not is_instance_valid(active_building):
		return

	var b_name: String = str(active_building.call("get_display_name_ar"))
	var lv: int = 1
	if progression_tree != null:
		var lv_map: Dictionary = progression_tree.get("building_levels")
		lv = int(lv_map.get(active_building_id, 1))
	_title_lbl.text = "%s  [Lv.%d]" % [b_name, lv]
	_subtitle_lbl.text = "انقر على أي منتج مصغّر لتنفيذه أو اختر الترقية بالأسفل:"

	for c: Node in _cards_grid.get_children():
		c.queue_free()

	match active_building_id:
		"deus_command_center":
			_add_unit_card("deus_civilian_engineer", "مهندس مدني", "40🔩 + 45$", TEX_ENG)
			_add_unit_card("deus_civilian_drone", "درون صيانة", "50🔩 + 55$", TEX_SHIELD)
		"deus_unit_factory":
			_add_unit_card("deus_recon_drone", "طائرة استطلاع", "60🔩 + 50$", TEX_RECON)
			_add_unit_card("deus_combat_bot", "روبوت قتالي", "90🔩 + 75$", TEX_BOT)
			_add_unit_card("deus_medium_tank", "دبابة متوسطة", "160🔩 + 130$", TEX_TANK)
		"deus_bank":
			_add_action_card("وديعة كمّية", "120$ -> +25%", TEX_CHIP, false, func() -> void: bank_action_requested.emit("deposit"))
			_add_action_card("قرض حربي", "+150$ فوري", TEX_TERM, false, func() -> void: bank_action_requested.emit("loan"))
		"deus_financial_market":
			if market_research != null:
				_subtitle_lbl.text = "📰 " + str(market_research.get("current_market_event_ar"))
				var rp: int = int(market_research.get("rare_price"))
				var ap: int = int(market_research.get("alloy_price"))
				var dp: int = int(market_research.get("data_price"))
				_add_action_card("بيع 10 نادر", "+%d$" % rp, TEX_CHIP, false, func() -> void: market_action_requested.emit("sell_rare"))
				_add_action_card("بيع 50 معدن", "+%d$" % ap, TEX_TERM, false, func() -> void: market_action_requested.emit("sell_alloys"))
				_add_action_card("شراء 50 معدن", "-%d$" % ap, TEX_TERM, false, func() -> void: market_action_requested.emit("buy_alloys"))
				_add_action_card("شراء 20 DATA", "-%d$" % dp, TEX_CHIP, false, func() -> void: market_action_requested.emit("buy_data"))
		"deus_research_center":
			if progression_tree != null:
				var unlocked: Dictionary = progression_tree.get("unlocked_skills")
				var skills: Array = progression_tree.call("get_research_skills")
				for sk: Dictionary in skills:
					var sid: String = str(sk["id"])
					var done: bool = bool(unlocked.get(sid, false))
					var tex_p: String = TEX_RAIL if sid == "rail_rifle" else (TEX_SHIELD if sid == "shield_matrix" else TEX_CHIP)
					var short_title: String = str(sk["name_ar"]).replace("مهارة: ", "")
					var cost_txt: String = "مكتمل ✅" if done else "%d DATA | %d💎" % [int(sk["data_cost"]), int(sk["rare_cost"])]
					_add_action_card(short_title, cost_txt, tex_p, done, func() -> void:
						skill_research_requested.emit(sid)
						refresh_active()
					)
		"deus_mining_cave":
			var rare_v: int = int(mining_system.get("rare_elements")) if mining_system != null else 0
			var ym: float = float(mining_system.get("yield_multiplier")) if mining_system != null else 1.0
			_subtitle_lbl.text = "⛏️ احتياطي العناصر النادرة: %d 💎 | كفاءة الاستخراج: %.0f%%" % [rare_v, ym * 100.0]
		"deus_power_plant":
			_subtitle_lbl.text = "⚡ محطة توليد الطاقة الأساسية — قم بترقيتها لرفع سعة الطاقة +60 ⚡."
		"deus_diplomatic_tower":
			_add_action_card("مجلس الخارجية", "فتح الاتفاقيات و ?", TEX_TERM, false, func() -> void:
				close_menu()
				open_diplomacy_requested.emit()
			)
		"gaia_hq":
			_subtitle_lbl.text = "🌿 نواة قيادة GAIA — مركز التوازن الحيوي وإطلاق الدعم الجوي"
			_add_unit_card("gaia_maintenance_drone", "درون صيانة GAIA", "85🔩", TEX_GAIA_MAINT)
			_add_unit_card("gaia_medevac_helicopter", "مروحية إنقاذ GAIA", "145🔩", TEX_GAIA_MEDEVAC)
		"gaia_unit_factory":
			_add_unit_card("gaia_trooper", "حارس GAIA", "60🔩", TEX_GAIA_TROOPER)
			_add_unit_card("gaia_recon_drone", "درون استطلاع GAIA", "65🔩", TEX_GAIA_RECON)
			_add_unit_card("gaia_maintenance_drone", "درون صيانة GAIA", "85🔩", TEX_GAIA_MAINT)
			_add_unit_card("gaia_champion", "بطل التوازن GAIA", "95🔩", TEX_GAIA_CHAMPION)
			_add_unit_card("gaia_vehicle", "مركبة GAIA", "130🔩", TEX_GAIA_VEHICLE)
			_add_unit_card("gaia_medevac_helicopter", "مروحية إنقاذ GAIA", "145🔩", TEX_GAIA_MEDEVAC)
		"gaia_power_plant":
			_subtitle_lbl.text = "⚡ محطة الطاقة الحيوية GAIA — تولّد +80 ⚡ طاقة متجددة."
		"gaia_mining_cave":
			_subtitle_lbl.text = "⛏️ كهف تعدين GAIA — يستخلص السبائك والعناصر النادرة باستمرار."
		"gaia_research_center":
			_subtitle_lbl.text = "🔬 مركز أبحاث GAIA — إعادة معايرة التزامن الحيوي وتحليل وحدات ARES."
		"gaia_diplomatic_tower":
			_subtitle_lbl.text = "🏛️ برج العلاقات الدبلوماسية GAIA — منارة التفاوض وتوازن الفصائل."
		"gaia_bank":
			_subtitle_lbl.text = "🏦 بنك وخزينة بذور GAIA — يدعم احتياطي السبائك والتمويل المستدام."
		"gaia_financial_market":
			_subtitle_lbl.text = "📈 سوق التبادل الحيوي GAIA — يعزّز تدفق الموارد والعائد التجاري."

	# زر الترقية الخاص بهذه المنشأة فقط
	if active_building_id == "deus_command_center" or active_building_id == "gaia_hq" or progression_tree == null:
		_upgrade_btn.visible = false
	else:
		_upgrade_btn.visible = true
		var chk: Dictionary = progression_tree.call("check_upgrade_unlock", active_building_id)
		var ok: bool = bool(chk["unlocked"])
		_upgrade_btn.disabled = not ok
		_upgrade_btn.text = "%s ترقية %s [Lv.%d] — %s" % ["⬆️" if ok else "🔒", b_name, lv, str(chk["reason"])]


func _add_unit_card(unit_id: String, title: String, cost_lbl: String, tex_path: String) -> void:
	var locked: bool = false
	var sub: String = cost_lbl
	if progression_tree != null:
		var chk: Dictionary = progression_tree.call("check_unit_unlock", unit_id)
		if not bool(chk["unlocked"]):
			locked = true
			sub = "🔒 " + str(chk["reason"])
	_add_action_card(title, sub, tex_path, locked, func() -> void:
		produce_unit_requested.emit(unit_id)
		refresh_active()
	)


func _add_action_card(title: String, sub_text: String, tex_path: String, is_disabled: bool, callback: Callable) -> void:
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.disabled = is_disabled
	card.custom_minimum_size = Vector2(114.0, 106.0)
	card.pressed.connect(callback)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)

	if ResourceLoader.exists(tex_path):
		var icon_rect := TextureRect.new()
		icon_rect.texture = load(tex_path) as Texture2D
		icon_rect.custom_minimum_size = Vector2(52.0, 52.0)
		icon_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(icon_rect)

	var l1 := Label.new()
	l1.text = title
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l1.add_theme_font_size_override("font_size", 10)
	l1.add_theme_color_override("font_color", Color("#F8FAFC"))
	l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(l1)

	var l2 := Label.new()
	l2.text = sub_text
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l2.add_theme_font_size_override("font_size", 9)
	l2.add_theme_color_override("font_color", Color("#94A3B8") if is_disabled else Color("#00FFA3"))
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(l2)

	_cards_grid.add_child(card)
