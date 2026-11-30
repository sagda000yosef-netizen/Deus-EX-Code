class_name RTSCategoryDropdownDock
extends Control

## شريط أيقونات منسدلة منفصل لكل فئة لفتح ساحة المعركة بالكامل:
## 1. 🏗️ المنشآت (شجرة بناء مشروطة Tier 1..4)
## 2. ⚔️ وسائل القتال (وحدات DEUS القتالية)
## 3. ⬆️ الترقيات والأبحاث (مهارات الأبحاث + ترقية كل منشأة Lv.1 -> Lv.3)
## 4. 🔔 الإشعارات المحدثة (سجل حي مع عداد غير المقروء)

signal build_requested(building_id: String)
signal produce_unit_requested(unit_id: String)
signal skill_research_requested(skill_id: String)
signal building_upgrade_requested(building_id: String)

var progression_tree: Node = null

var _dock_bar: PanelContainer = null
var _active_menu: String = ""
var _menus: Dictionary = {} # key -> PanelContainer
var _menu_lists: Dictionary = {} # key -> VBoxContainer
var _notif_btn: Button = null
var _unread_count: int = 0
var _notifications: Array[String] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _make_style(alpha: float = 0.86) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.08, 0.16, alpha)
	st.border_color = Color(0.0, 0.83, 1.0, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.content_margin_left = 6.0
	st.content_margin_right = 6.0
	st.content_margin_top = 4.0
	st.content_margin_bottom = 4.0
	return st


func _build_ui() -> void:
	# الشريط السفلي المصغّر في أقصى يسار الشاشة (المنشآت + الإشعارات)
	_dock_bar = PanelContainer.new()
	_dock_bar.name = "CategoryDropdownBar"
	_dock_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_dock_bar.offset_left = 8.0
	_dock_bar.offset_top = -42.0
	_dock_bar.offset_right = 232.0
	_dock_bar.offset_bottom = -8.0
	_dock_bar.add_theme_stylebox_override("panel", _make_style(0.84))
	add_child(_dock_bar)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	hbox.add_theme_constant_override("separation", 6)
	_dock_bar.add_child(hbox)

	var categories: Array[Dictionary] = [
		{"key": "buildings", "label": "🏗️ المنشآت ▴", "width": 360.0, "height": 310.0},
		{"key": "notifications", "label": "🔔 الإشعارات (0) ▴", "width": 360.0, "height": 270.0},
	]

	for cat: Dictionary in categories:
		var k: String = str(cat["key"])
		var btn := Button.new()
		btn.name = "DropdownBtn_" + k
		btn.text = str(cat["label"])
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(96.0, 24.0)
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(_toggle_menu.bind(k))
		hbox.add_child(btn)
		if k == "notifications":
			_notif_btn = btn

		# القائمة المنسدلة المنفصلة لكل فئة (تفتح فوق الشريط في أقصى اليسار)
		var panel := PanelContainer.new()
		panel.name = "DropdownMenu_" + k
		panel.visible = false
		panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		var w: float = float(cat["width"])
		var h: float = float(cat["height"])
		panel.offset_left = 8.0
		panel.offset_right = 8.0 + w
		panel.offset_top = -48.0 - h
		panel.offset_bottom = -48.0
		panel.add_theme_stylebox_override("panel", _make_style(0.92))
		add_child(panel)

		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.add_child(scroll)

		var vbox := VBoxContainer.new()
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_theme_constant_override("separation", 5)
		scroll.add_child(vbox)

		_menus[k] = panel
		_menu_lists[k] = vbox


func _toggle_menu(key: String) -> void:
	if _active_menu == key:
		close_all_menus()
		return
	close_all_menus()
	_active_menu = key
	var panel: PanelContainer = _menus.get(key) as PanelContainer
	if panel != null:
		panel.visible = true
	if key == "notifications":
		_unread_count = 0
		_update_notif_button()
	refresh_all_menus()


func close_all_menus() -> void:
	_active_menu = ""
	for p in _menus.values():
		if p is PanelContainer:
			(p as PanelContainer).visible = false


func is_menu_open(key: String) -> bool:
	return _active_menu == key


func push_notification(msg: String) -> void:
	if msg.is_empty():
		return
	var sec_total: int = int(Time.get_ticks_msec() / 1000.0)
	var entry := "[%02d:%02d] %s" % [floori(float(sec_total) / 60.0), sec_total % 60, msg]
	_notifications.push_front(entry)
	if _notifications.size() > 14:
		_notifications.resize(14)
	if _active_menu != "notifications":
		_unread_count += 1
	_update_notif_button()
	if _active_menu == "notifications":
		_rebuild_notifications_menu()


func get_notification_count() -> int:
	return _notifications.size()


func _update_notif_button() -> void:
	if _notif_btn != null:
		_notif_btn.text = "🔔 الإشعارات (%d) ▴" % _unread_count
		_notif_btn.modulate = Color("#FDE047") if _unread_count > 0 else Color.WHITE


func refresh_all_menus() -> void:
	_rebuild_buildings_menu()
	_rebuild_combat_menu()
	_rebuild_upgrades_menu()
	_rebuild_notifications_menu()


func _clear_vbox(vbox: VBoxContainer) -> void:
	if vbox == null:
		return
	for c: Node in vbox.get_children():
		c.queue_free()


func _rebuild_buildings_menu() -> void:
	var vbox: VBoxContainer = _menu_lists.get("buildings") as VBoxContainer
	if vbox == null or progression_tree == null:
		return
	_clear_vbox(vbox)
	var hdr := Label.new()
	hdr.text = "🏗️ شجرة بناء المنشآت المتدرجة (Tier 1 -> Tier 4)"
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.add_theme_color_override("font_color", Color("#00D4FF"))
	vbox.add_child(hdr)

	var rules: Array = progression_tree.call("get_building_rules")
	for r: Dictionary in rules:
		var bid: String = str(r["id"])
		var chk: Dictionary = progression_tree.call("check_building_unlock", bid)
		var unlocked: bool = bool(chk["unlocked"])
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = not unlocked
		btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var icon: String = "✅" if unlocked else "🔒"
		btn.text = "%s [T%d] %s (%s) — %s" % [icon, int(r["tier"]), str(r["name_ar"]), str(r["cost_label"]), str(chk["reason"])]
		btn.pressed.connect(func() -> void:
			close_all_menus()
			build_requested.emit(bid)
		)
		vbox.add_child(btn)


func _rebuild_combat_menu() -> void:
	var vbox: VBoxContainer = _menu_lists.get("combat") as VBoxContainer
	if vbox == null or progression_tree == null:
		return
	_clear_vbox(vbox)
	var hdr := Label.new()
	hdr.text = "⚔️ وسائل القتال (DEUS Military)"
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.add_theme_color_override("font_color", Color("#38BDF8"))
	vbox.add_child(hdr)

	var combat_units: Array[Dictionary] = [
		{"id": "deus_recon_drone", "name_ar": "🛸 طائرة استطلاع (60 🔩 + 50$)"},
		{"id": "deus_combat_bot", "name_ar": "🤖 روبوت قتالي (90 🔩 + 75$)"},
		{"id": "deus_medium_tank", "name_ar": "🛡️ دبابة متوسطة (160 🔩 + 130$)"},
	]
	for u: Dictionary in combat_units:
		var uid: String = str(u["id"])
		var chk: Dictionary = progression_tree.call("check_unit_unlock", uid)
		var unlocked: bool = bool(chk["unlocked"])
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = not unlocked
		btn.text = "%s %s — %s" % ["✅" if unlocked else "🔒", str(u["name_ar"]), str(chk["reason"])]
		btn.pressed.connect(func() -> void: produce_unit_requested.emit(uid))
		vbox.add_child(btn)

	vbox.add_child(HSeparator.new())
	var hdr2 := Label.new()
	hdr2.text = "👷 العناصر المدنية والدعم (DEUS Civilian)"
	hdr2.add_theme_font_size_override("font_size", 12)
	hdr2.add_theme_color_override("font_color", Color("#00FFA3"))
	vbox.add_child(hdr2)

	var civ_units: Array[Dictionary] = [
		{"id": "deus_civilian_engineer", "name_ar": "👷 مهندس مدني ENG-12 (40 🔩 + 45$)"},
		{"id": "deus_civilian_drone", "name_ar": "🛡️ درون صيانة مدني DRN-D11 (50 🔩 + 55$)"},
	]
	for cu: Dictionary in civ_units:
		var cuid: String = str(cu["id"])
		var chk2: Dictionary = progression_tree.call("check_unit_unlock", cuid)
		var unlocked2: bool = bool(chk2["unlocked"])
		var btn2 := Button.new()
		btn2.focus_mode = Control.FOCUS_NONE
		btn2.disabled = not unlocked2
		btn2.text = "%s %s — %s" % ["✅" if unlocked2 else "🔒", str(cu["name_ar"]), str(chk2["reason"])]
		btn2.pressed.connect(func() -> void: produce_unit_requested.emit(cuid))
		vbox.add_child(btn2)


func _rebuild_upgrades_menu() -> void:
	var vbox: VBoxContainer = _menu_lists.get("upgrades") as VBoxContainer
	if vbox == null or progression_tree == null:
		return
	_clear_vbox(vbox)

	var h1 := Label.new()
	h1.text = "🔬 1) المهارات المكتسبة عبر مركز الأبحاث:"
	h1.add_theme_font_size_override("font_size", 11)
	h1.add_theme_color_override("font_color", Color("#38BDF8"))
	vbox.add_child(h1)

	var unlocked_skills: Dictionary = progression_tree.get("unlocked_skills")
	var skills: Array = progression_tree.call("get_research_skills")
	for sk: Dictionary in skills:
		var sid: String = str(sk["id"])
		var done: bool = bool(unlocked_skills.get(sid, false))
		var sb := Button.new()
		sb.focus_mode = Control.FOCUS_NONE
		sb.disabled = done
		sb.text = "%s %s [%d DATA, %d 💎]" % ["✅" if done else "🔬", str(sk["name_ar"]), int(sk["data_cost"]), int(sk["rare_cost"])]
		sb.pressed.connect(func() -> void: skill_research_requested.emit(sid))
		vbox.add_child(sb)

	vbox.add_child(HSeparator.new())
	var h2 := Label.new()
	h2.text = "⬆️ 2) ترقية المنشآت (مشروطة بالمهارة + التكلفة الاقتصادية):"
	h2.add_theme_font_size_override("font_size", 11)
	h2.add_theme_color_override("font_color", Color("#00FFA3"))
	vbox.add_child(h2)

	var levels: Dictionary = progression_tree.get("building_levels")
	var u_rules: Array = progression_tree.call("get_upgrade_rules")
	for ur: Dictionary in u_rules:
		var bid: String = str(ur["building_id"])
		var lv: int = int(levels.get(bid, 1))
		var chk: Dictionary = progression_tree.call("check_upgrade_unlock", bid)
		var ok: bool = bool(chk["unlocked"])
		var ub := Button.new()
		ub.focus_mode = Control.FOCUS_NONE
		ub.disabled = not ok
		ub.text = "%s %s [Lv.%d] — %s" % ["⬆️" if ok else "🔒", str(ur["name_ar"]), lv, str(chk["reason"])]
		ub.pressed.connect(func() -> void: building_upgrade_requested.emit(bid))
		vbox.add_child(ub)


func _rebuild_notifications_menu() -> void:
	var vbox: VBoxContainer = _menu_lists.get("notifications") as VBoxContainer
	if vbox == null:
		return
	_clear_vbox(vbox)
	var hdr := Label.new()
	hdr.text = "🔔 سجل الإشعارات والتغيّرات المحدّثة"
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.add_theme_color_override("font_color", Color("#FDE047"))
	vbox.add_child(hdr)

	if _notifications.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "لا توجد إشعارات جديدة بعد."
		empty_lbl.add_theme_font_size_override("font_size", 11)
		vbox.add_child(empty_lbl)
		return

	for entry: String in _notifications:
		var lbl := Label.new()
		lbl.text = "• " + entry
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 11)
		vbox.add_child(lbl)
