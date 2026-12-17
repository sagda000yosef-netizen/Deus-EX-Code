class_name DeusProgressionPanel
extends PanelContainer

## واجهة شجرة التقدم — «متجر PRIME CODE».
## اللاعب ينفق نقاط الإنجازات المكتسبة لفتح مزايا دائمة بين المراحل.
## الحالة تُحفظ عبر LocalSaveManager (مفتاح "progression_unlocks").

signal perks_changed()

const SAVE_MGR := preload("res://core/local_save_manager.gd")
const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const LANG := preload("res://scripts/core/rts_language.gd")
const SAVE_KEY: String = "progression_unlocks"

static var _cache_loaded: bool = false
static var _cached_unlocks: Dictionary = {}

## مزايا دائمة (تُفحص من أي نظام عبر is_perk_unlocked()).
## التكلفة بنقاط PRIME CODE من الإنجازات.
const PERKS: Array[Dictionary] = [
	{
		"id": "hero_hp_20", "title_en": "Hero Frame Calibration +20%",
		"desc_en": "Raises Hero maximum sync capacity to 120", "title_ar": "معايرة هيكل البطل +20%",
		"desc_ar": "يرفع سعة التزامن القصوى للبطل إلى 120", "icon": "🛡️", "cost": 3,
	},
	{
		"id": "hero_speed_15", "title_en": "Hero Thrusters +15%",
		"desc_en": "Increases Hero base movement speed by 15%", "title_ar": "محركات البطل +15%",
		"desc_ar": "سرعة حركة البطل الأساسية ترتفع 15%", "icon": "⚡", "cost": 4,
	},
	{
		"id": "hero_cooldown_20", "title_en": "Weapon Cooling -20%",
		"desc_en": "Reduces Hero weapon firing cooldown by 20%", "title_ar": "تبريد السلاح -20%",
		"desc_ar": "تقليل زمن التبريد بين إطلاقات البطل", "icon": "🔫", "cost": 5,
	},
	{
		"id": "start_resources", "title_en": "Opening Grant",
		"desc_en": "Start each stage with +200 ⚡ and +150 🔩", "title_ar": "تمويل افتتاحي",
		"desc_ar": "ابدأ كل مرحلة بـ +200 ⚡ و +150 🔩", "icon": "💎", "cost": 6,
	},
	{
		"id": "unit_cost_10", "title_en": "Production Discount 10%",
		"desc_en": "Reduces DEUS unit production cost by 10%", "title_ar": "خصم إنتاج 10%",
		"desc_ar": "تكلفة وحدات DEUS أقل 10%", "icon": "🏗️", "cost": 8,
	},
	{
		"id": "hero_standby_fast", "title_en": "Rapid Recalibration",
		"desc_en": "Shortens Hero STANDBY recovery from 5s to 3s", "title_ar": "إعادة معايرة سريعة",
		"desc_ar": "STANDBY يقصر من 5 ثوانٍ إلى 3", "icon": "♻️", "cost": 10,
	},
]

var _rows_vbox: VBoxContainer = null
var _title_label: Label = null
var _points_label: Label = null
var _hint_label: Label = null
var _close_btn: Button = null


func _ready() -> void:
	visible = false
	_build_panel()


func open_panel() -> void:
	visible = true
	_refresh()


func close_panel() -> void:
	visible = false


func _build_panel() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var outer := VBoxContainer.new()
	outer.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(outer)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 90.0)
	outer.add_child(spacer)

	var inner := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.02, 0.05, 0.1, 0.97)
	st.border_color = DeusUiKit.C_ACCENT
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 26.0
	st.content_margin_right = 26.0
	st.content_margin_top = 18.0
	st.content_margin_bottom = 18.0
	inner.add_theme_stylebox_override("panel", st)
	outer.add_child(inner)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660.0, 440.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(scroll)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(620.0, 0.0)
	scroll.add_child(v)

	_title_label = Label.new()
	_title_label.text = LANG.pick("🧬 Progression Tree — PRIME CODE Store", "🧬 شجرة التقدم — متجر PRIME CODE")
	DeusUiKit.style_label(_title_label, 22, DeusUiKit.C_ACCENT)
	v.add_child(_title_label)

	_points_label = Label.new()
	DeusUiKit.style_label(_points_label, 13, DeusUiKit.C_WARN)
	v.add_child(_points_label)

	_hint_label = Label.new()
	_hint_label.text = LANG.pick(
		"Earn points from Achievements 🏆 to unlock permanent perks across all stages.",
		"اكسب النقاط من الإنجازات 🏆 واجعل مزاياك دائمة في كل المراحل."
	)
	DeusUiKit.style_label(_hint_label, 11, DeusUiKit.C_TEXT_DIM)
	v.add_child(_hint_label)
	v.add_child(HSeparator.new())

	_rows_vbox = VBoxContainer.new()
	_rows_vbox.add_theme_constant_override("separation", 6)
	v.add_child(_rows_vbox)

	v.add_child(HSeparator.new())

	_close_btn = Button.new()
	_close_btn.text = LANG.pick("✔ Close", "✔ إغلاق")
	_close_btn.custom_minimum_size = Vector2(0.0, 38.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(_close_btn, 14)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.05, 0.16, 0.28, 0.95)
	bs.border_color = DeusUiKit.C_OK
	bs.set_border_width_all(1)
	bs.set_corner_radius_all(8)
	_close_btn.add_theme_stylebox_override("normal", bs)
	_close_btn.pressed.connect(close_panel)
	v.add_child(_close_btn)


func _get_total_earned_points() -> int:
	var earned: int = 0
	if not is_inside_tree():
		return earned
	var ach: Node = get_node_or_null("/root/Achievements")
	if ach != null:
		earned += int(ach.call("get_total_reward_points"))
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null and cs.has_method("get_total_stars"):
		earned += int(cs.call("get_total_stars"))
	return earned


func _refresh() -> void:
	LANG.apply_direction(self)
	if _title_label != null:
		_title_label.text = LANG.pick("🧬 Progression Tree — PRIME CODE Store", "🧬 شجرة التقدم — متجر PRIME CODE")
	if _hint_label != null:
		_hint_label.text = LANG.pick(
			"Earn points from Achievements 🏆 to unlock permanent perks across all stages.",
			"اكسب النقاط من الإنجازات 🏆 واجعل مزاياك دائمة في كل المراحل."
		)
	if _close_btn != null:
		_close_btn.text = LANG.pick("✔ Close", "✔ إغلاق")

	var earned: int = _get_total_earned_points()
	var spent: int = _get_spent_points()
	var available: int = maxi(0, earned - spent)
	if _points_label != null:
		_points_label.text = LANG.pick("Available: %d / %d earned (spent %d)", "نقاط متاحة: %d / %d مكتسبة (أُنفقت %d)") % [available, earned, spent]

	if _rows_vbox == null:
		return
	for child: Node in _rows_vbox.get_children():
		child.queue_free()

	var unlocks: Dictionary = _load_unlocks()
	for perk: Dictionary in PERKS:
		var pid: String = str(perk.get("id", ""))
		var owned: bool = bool(unlocks.get(pid, false))
		_rows_vbox.add_child(_make_perk_row(perk, owned, available))


func _make_perk_row(perk: Dictionary, owned: bool, available: int) -> PanelContainer:
	var row := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.12, 0.2, 0.85) if owned else Color(0.03, 0.06, 0.11, 0.75)
	st.border_color = DeusUiKit.C_OK if owned else DeusUiKit.C_ACCENT
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 8.0
	st.content_margin_bottom = 8.0
	row.add_theme_stylebox_override("panel", st)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)

	var icon := Label.new()
	icon.text = str(perk.get("icon", "✦"))
	DeusUiKit.style_label(icon, 20, DeusUiKit.C_TEXT, false)
	icon.layout_direction = Control.LAYOUT_DIRECTION_LTR
	h.add_child(icon)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)

	var title := Label.new()
	title.text = LANG.pick(str(perk.get("title_en", perk.get("title_ar", ""))), str(perk.get("title_ar", "")))
	DeusUiKit.style_label(title, 14, DeusUiKit.C_TEXT)
	v.add_child(title)

	var desc := Label.new()
	desc.text = LANG.pick(str(perk.get("desc_en", perk.get("desc_ar", ""))), str(perk.get("desc_ar", "")))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(desc, 11, DeusUiKit.C_TEXT_DIM)
	v.add_child(desc)

	if owned:
		var lbl := Label.new()
		lbl.text = LANG.pick("✔ Unlocked", "✔ مُفتوح")
		DeusUiKit.style_label(lbl, 13, DeusUiKit.C_OK)
		h.add_child(lbl)
	else:
		var cost: int = int(perk.get("cost", 0))
		var btn := Button.new()
		btn.text = LANG.pick("Unlock (%d)", "فتح (%d)") % cost
		btn.disabled = available < cost
		btn.custom_minimum_size = Vector2(110.0, 32.0)
		btn.focus_mode = Control.FOCUS_NONE
		DeusUiKit.style_button(btn, 12)
		if btn.disabled:
			btn.modulate = Color(1.0, 1.0, 1.0, 0.4)
		var pid: String = str(perk.get("id", ""))
		btn.pressed.connect(func() -> void: _buy_perk(pid, cost))
		h.add_child(btn)
	return row


func _buy_perk(perk_id: String, cost: int) -> void:
	var unlocks: Dictionary = _load_unlocks()
	if bool(unlocks.get(perk_id, false)):
		return
	# تحقق نهائي من الرصيد: النقاط المكتسبة (الإنجازات + النجوم) − المنفقة يجب أن تكفي
	var earned: int = _get_total_earned_points()
	if earned - _get_spent_points() < cost:
		return
	unlocks[perk_id] = true
	var data: Dictionary = SAVE_MGR.load_game_data()
	data[SAVE_KEY] = unlocks
	SAVE_MGR.save_game_data(data)
	invalidate_cache()
	_refresh()
	perks_changed.emit()


# === الاستعلام والحفظ ===

static func invalidate_cache() -> void:
	_cache_loaded = false
	_cached_unlocks.clear()


static func _load_unlocks() -> Dictionary:
	if not _cache_loaded:
		_cache_loaded = true
		_cached_unlocks = {}
		var data: Dictionary = SAVE_MGR.load_game_data()
		var raw: Variant = data.get(SAVE_KEY, {})
		if raw is Dictionary:
			_cached_unlocks = (raw as Dictionary).duplicate(true)
	return _cached_unlocks.duplicate(true)


## هل الميزة الدائمة مفتوحة؟ (يُستدعى من أنظمة اللعب لتطبيق المزايا)
static func is_perk_unlocked(perk_id: String) -> bool:
	return bool(_load_unlocks().get(perk_id, false))


static func _get_spent_points() -> int:
	var total: int = 0
	for pid: Variant in _load_unlocks().keys():
		for perk: Dictionary in PERKS:
			if str(perk.get("id", "")) == str(pid):
				total += int(perk.get("cost", 0))
	return total
