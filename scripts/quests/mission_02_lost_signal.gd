class_name Mission02LostSignal
extends "res://scripts/quests/rts_mission_base.gd"

## المهمة الثانية من الحملة — DEUS EX CODE: MISSION 02 (LOST SIGNAL).
## تعيد استخدام أنظمة المهمة 1 المستقرة وتضيف:
## 1. الاستطلاع (Recon)  2. الرادار (RTSRadarSystem)  3. محطات الاتصالات (RTSCommRelay)
## 4. التشويش الإلكتروني (RTSSignalInterference)  5. ضباب الحرب (RTSFogOfWar)
## وتوظّف الأصول غير المستخدمة (Spider Bot, Cyber Terminal, HVY-01 Crimson, ENG-12, Shield Drone, Neural Chip, المركبات المهجورة).

const RELAY_SCRIPT := preload("res://scripts/buildings/rts_comm_relay.gd")
const JAMMER_SCRIPT := preload("res://scripts/buildings/rts_signal_interference.gd")
const MISSION_DATA_RES := preload("res://data/missions/mission_02_lost_signal_data.tres")
const HUD_FRAME := preload("res://ui/hud/rts_classic_hud_frame.gd")

const SPRITE_ENG12: String = "res://assets/cyberforge/characters/ENG-12_character.png"
const SPRITE_SHIELD_DRN: String = "res://assets/processed/deus/units/deus_maintenance_drone.png"
const ICON_PRIME_CHIP: String = "res://assets/cyberforge/assets/CYB-N99_neural_chip.png"

var props_layer: Node2D = null
var relay_alpha: Node2D = null
var relay_beta: Node2D = null
var recon_unit: CharacterBody2D = null

var _ares_units: Array[Node2D] = []
var _stranded_units: Array[Node2D] = []

# الأهداف الثمانية للمهمة 2
var obj1_recon_deployed: bool = false
var obj2_relay1_discovered: bool = false
var obj3_relay1_secured: bool = false
var obj4_relay1_active: bool = false
var obj5_relay2_discovered: bool = false
var obj6_jammer_disabled: bool = false
var obj7_comms_restored: bool = false
var obj8_prime_code_revealed: bool = false


func _get_mission_data() -> Resource:
	return MISSION_DATA_RES


func _get_mission_config() -> Dictionary:
	return {
		"stage_id": "mission_02_lost_signal",
		"hud_name": "Mission02HUD",
		"arena_plate_path": "res://assets/environment/terrain/arena_oracle_signal_sanctum.png",
		"arena_plate_is_diamond": true,
		"arena_rim_color": Color("#B388FF"),
		"panel_bg_color": Color(0.04, 0.08, 0.16, 0.74),
		"panel_border_color": Color(0.0, 0.83, 1.0, 0.65),
		"title_color": Color("#00D4FF"),
		"initial_res_text": "⚡ ENERGY: 0 / 120   |   🔩 ALLOYS: 380",
		"prev_scene": "res://scenes/battlefield/mission_01_system_reboot.tscn",
		"back_btn_name": "BackMission01Button",
		"back_btn_text": "◀ المرحلة 1",
		"next_scene": "res://scenes/battlefield/mission_03_first_contact.tscn",
		"next_btn_name": "TopNextStage03Button",
		"next_btn_text": "📡 المرحلة 3: FIRST CONTACT ▶",
		"hero_spawn_cell": Vector2i(4, 5),
		"default_bg_id": "oracle_signal_sanctum",
		"protocol_faction": "oracle",
		"audio_track": 1,
		"mount_economy_base": false,
		"objectives_count_override": 8,
		"obj_panel_size": Vector2(268.0, 200.0),
		"objectives_header": "الأهداف (Tab للإخفاء)",
		"pause_title": "المهمة 2: LOST SIGNAL",
		"debrief_par_time": 300.0,
		"quick_unit_res": UNIT_RECON_RES,
		"quick_unit_sprite": SPRITE_RECON,
		"quick_unit_btn_text": "🛸 إنتاج Recon (60 🔩)",
		"victory_panel_name": "PrimeCodeVictoryPanel",
		"victory_half_size": Vector2(280.0, 145.0),
		"victory_icon_path": ICON_PRIME_CHIP,
		"victory_title": "✅ MISSION COMPLETE — LOST SIGNAL",
		"victory_desc": (
			"تمت استعادة شبكة اتصالات DEUS وإنقاذ الوحدات المفقودة (ENG-12 و Shield Drone).\n"
			+ "تم فك تردد الإشارة الغامضة: [ THE PRIME CODE ]\n"
			+ "المرحلة التالية: المهمة 3 — FIRST CONTACT (أول تواصل مباشر مع ORACLE)."
		),
		"victory_next_btn_name": "VictoryNextStage03Button",
		"victory_next_btn_text": "▶ الانتقال إلى المرحلة 3: FIRST CONTACT",
		"victory_btn_width": 340.0,
	}


func _setup_extra_world_layers() -> void:
	props_layer = Node2D.new()
	props_layer.name = "AbandonedPropsLayer"
	props_layer.y_sort_enabled = true
	add_child(props_layer)


func _spawn_abandoned_industrial_props() -> void:
	# مركبات مدنية مهجورة في المنطقة الصناعية لإبراز عالم 2189
	var prop_specs: Array[Dictionary] = [
		{"path": "res://assets/images/PNG/Police/police_SE.png", "cell": Vector2i(8, 5)},
		{"path": "res://assets/images/PNG/Ambulance/ambulance_SW.png", "cell": Vector2i(13, 9)},
		{"path": "res://assets/images/PNG/Taxi/taxi_NE.png", "cell": Vector2i(11, 14)},
	]
	for ps: Dictionary in prop_specs:
		var path: String = str(ps["path"])
		if not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path) as Texture2D
		if tex == null:
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.position = iso_map.call("cell_to_world", ps["cell"])
		sp.scale = Vector2(0.75, 0.75)
		sp.modulate = Color(0.68, 0.72, 0.78, 0.90)
		props_layer.add_child(sp)


func _spawn_mission_entities() -> void:
	_spawn_abandoned_industrial_props()

	var hq_cell: Vector2i = MISSION_DATA_RES.get("deus_hq_cell")
	hq_node = building_manager.call("place_building", BLD_CC_RES, hq_cell, false) as Node2D

	# 1. فرقة DEUS الابتدائية (Recon + Combat Bot + Medium Tank)
	recon_unit = _spawn_combat_unit(UNIT_RECON_RES, "deus", SPRITE_RECON, hq_cell + Vector2i(2, 2), "DEUS_Recon_Alpha")
	var bot1: CharacterBody2D = _spawn_combat_unit(UNIT_BOT_RES, "deus", SPRITE_BOT, hq_cell + Vector2i(1, 3), "DEUS_Bot_01")
	var tank1: CharacterBody2D = _spawn_combat_unit(UNIT_TANK_RES, "deus", SPRITE_TANK, hq_cell + Vector2i(3, 1), "DEUS_Tank_01")
	var starter: Array[Node2D] = [recon_unit, bot1, tank1]
	selection_manager.call("select_units", starter)
	selection_manager.call("assign_control_group", 1)

	# 2. محطتا الاتصالات (Relay Alpha و Relay Beta) + مصدر التشويش (Spider Jammer)
	var alpha_cell: Vector2i = MISSION_DATA_RES.get("relay_alpha_cell")
	var beta_cell: Vector2i = MISSION_DATA_RES.get("relay_beta_cell")
	var jammer_cell: Vector2i = MISSION_DATA_RES.get("jammer_cell")

	relay_alpha = RELAY_SCRIPT.new() as Node2D
	relay_alpha.name = "CommRelayAlpha"
	relay_alpha.set("relay_id", "relay_alpha")
	relay_alpha.set("display_name_ar", "محطة الاتصالات ألفا")
	relay_alpha.set("grid_cell", alpha_cell)
	relay_alpha.position = iso_map.call("cell_to_world", alpha_cell)
	relay_alpha.connect("relay_discovered", _on_relay_discovered)
	relay_alpha.connect("relay_secured", _on_relay_secured)
	relay_alpha.connect("relay_activated", _on_relay_activated)
	buildings_layer.add_child(relay_alpha)

	signal_jammer = JAMMER_SCRIPT.new() as CharacterBody2D
	signal_jammer.name = "SignalJammerCore"
	signal_jammer.set("grid_cell", jammer_cell)
	signal_jammer.position = iso_map.call("cell_to_world", jammer_cell)
	signal_jammer.connect("jammer_disabled", _on_jammer_disabled)
	units_layer.add_child(signal_jammer)

	relay_beta = RELAY_SCRIPT.new() as Node2D
	relay_beta.name = "CommRelayBeta"
	relay_beta.set("relay_id", "relay_beta")
	relay_beta.set("display_name_ar", "محطة الاتصالات بيتا")
	relay_beta.set("grid_cell", beta_cell)
	relay_beta.set("blocked_by_jammer", signal_jammer)
	relay_beta.position = iso_map.call("cell_to_world", beta_cell)
	relay_beta.connect("relay_discovered", _on_relay_discovered)
	relay_beta.connect("relay_secured", _on_relay_secured)
	relay_beta.connect("relay_activated", _on_relay_activated)
	buildings_layer.add_child(relay_beta)

	# 3. حراس ARES بأصولهم الجديدة حول المحطة الأولى ومصدر التشويش
	var guard_specs: Array[Dictionary] = [
		{"cell": alpha_cell + Vector2i(1, 1), "res": UNIT_ARES_RES, "sprite": SPRITE_ARES_BOT, "scale": 0.135, "off_y": -22.0, "name": "ARES_Guard_01"},
		{"cell": alpha_cell + Vector2i(-1, 2), "res": UNIT_ARES_RES, "sprite": SPRITE_ARES_MECH, "scale": 0.165, "off_y": -24.0, "name": "ARES_Mech_02"},
		{"cell": jammer_cell + Vector2i(-1, 1), "res": UNIT_TANK_RES, "sprite": SPRITE_ARES_TANK, "scale": 0.175, "off_y": -12.0, "name": "ARES_Tank_03"},
	]
	for gs: Dictionary in guard_specs:
		var g: CharacterBody2D = _spawn_combat_unit(
			gs["res"],
			"ares",
			str(gs["sprite"]),
			gs["cell"],
			str(gs["name"]),
			float(gs["scale"]),
			float(gs["off_y"]),
			false
		)
		g.set("permanent_neutralize_on_zero", true)
		_ares_units.append(g)

	# 4. وحدات DEUS المفقودة (ENG-12 + درون الصيانة) تبدأ معزولة في حالة STANDBY
	var strand_cell: Vector2i = MISSION_DATA_RES.get("stranded_squad_cell")
	var eng_unit: CharacterBody2D = _spawn_combat_unit(UNIT_BOT_RES, "deus", SPRITE_ENG12, strand_cell, "DEUS_Lost_ENG12")
	var shd_unit: CharacterBody2D = _spawn_combat_unit(
		UNIT_RECON_RES, "deus", SPRITE_SHIELD_DRN, strand_cell + Vector2i(-1, 1), "DEUS_Lost_ShieldDrone", 0.10, -20.0, true
	)
	for su: CharacterBody2D in [eng_unit, shd_unit]:
		su.set("permanent_neutralize_on_zero", true)
		su.call("apply_sync_disruption", 200.0) # معزولة تمامًا حتى استعادة الشبكة
		_stranded_units.append(su)


func _register_offscreen_markers() -> void:
	if relay_alpha != null:
		offscreen_indicators.call("set_objective_marker", "relay_alpha", relay_alpha, "محطة ألفا", Color("#FDE047"), "📡", 1)
	if relay_beta != null:
		offscreen_indicators.call("set_objective_marker", "relay_beta", relay_beta, "محطة بيتا", Color("#FDE047"), "📡", 1)
	if signal_jammer != null:
		offscreen_indicators.call("set_objective_marker", "signal_jammer", signal_jammer, "مصدر التشويش", Color("#EF4444"), "⚠", 2)


func _append_extra_vision_sources(sources: Array[Dictionary]) -> void:
	for rel: Node2D in [relay_alpha, relay_beta]:
		if rel != null and is_instance_valid(rel) and bool(rel.call("is_relay_active")):
			sources.append({"cell": rel.get("grid_cell"), "radius": int(rel.get("vision_radius_cells"))})


func _get_fog_tracked_enemies() -> Array[Node2D]:
	return _ares_units


func _mount_radar_widget(hud_root: Control, top_hbox: HBoxContainer, _style: StyleBoxFlat) -> void:
	# لوحة الرادار المصغّر التفاعلية (أعلى اليمين — كليك يسار: تحريك الكاميرا | كليك يمين: تحريك الوحدات)
	var radar_panel := PanelContainer.new()
	radar_panel.name = "TacticalMinimapPanel"
	radar_panel.visible = false
	radar_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	radar_panel.offset_left = -180.0
	radar_panel.offset_top = 48.0
	radar_panel.offset_right = -10.0
	radar_panel.offset_bottom = 228.0
	radar_panel.add_theme_stylebox_override("panel", HUD_FRAME.make_classic_panel_style(Color("#C8A45D"), 0.95, true))
	hud_root.add_child(radar_panel)

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 3)
	radar_panel.add_child(r_vbox)

	var r_lbl := Label.new()
	r_lbl.text = "📡 RADAR (يسار:كاميرا | يمين:أمر)"
	r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_lbl.add_theme_font_size_override("font_size", 9)
	r_lbl.add_theme_color_override("font_color", Color("#EAD096"))
	r_vbox.add_child(r_lbl)

	radar_widget = RADAR_SCRIPT.new() as Control
	radar_widget.name = "RTSRadarSystem"
	radar_widget.set("iso_map", iso_map)
	radar_widget.set("fog_of_war", fog_of_war)
	radar_widget.set("units_layer", units_layer)
	radar_widget.set("buildings_layer", buildings_layer)
	radar_widget.set("rts_camera", rts_camera)
	radar_widget.set("host_panel", radar_panel)

	var toggle_radar_btn := Button.new()
	toggle_radar_btn.name = "ToggleRadarButton"
	toggle_radar_btn.text = "📡 [M] ▾"
	toggle_radar_btn.focus_mode = Control.FOCUS_NONE
	toggle_radar_btn.add_theme_font_size_override("font_size", 11)
	HUD_FRAME.style_dropdown_button(toggle_radar_btn, Color("#C8A45D"))
	toggle_radar_btn.pressed.connect(func() -> void:
		radar_panel.visible = not radar_panel.visible
	)
	radar_panel.visibility_changed.connect(func() -> void:
		if is_instance_valid(toggle_radar_btn):
			toggle_radar_btn.text = "📡 [M] ▴" if radar_panel.visible else "📡 [M] ▾"
	)
	top_hbox.add_child(toggle_radar_btn)

	var rel_arr: Array[Node2D] = [relay_alpha, relay_beta]
	var jam_arr: Array[Node2D] = [signal_jammer]
	radar_widget.set("relays", rel_arr)
	radar_widget.set("jammers", jam_arr)
	radar_widget.connect("radar_focus_requested", func(wp: Vector2) -> void:
		if rts_camera != null:
			rts_camera.call("focus_on", wp)
	)
	radar_widget.connect("radar_move_order_requested", func(wp: Vector2) -> void:
		if selection_manager != null:
			selection_manager.call("issue_move_to", wp)
	)
	r_vbox.add_child(radar_widget)


func _on_mission_tick(delta: float, deus_active: Array[Node2D]) -> void:
	# الهدف 1: تحرك وحدة Recon نحو منطقة الإشارة الأولى
	if not obj1_recon_deployed and recon_unit != null and is_instance_valid(recon_unit) and relay_alpha != null:
		var hq_pos: Vector2 = iso_map.call("cell_to_world", MISSION_DATA_RES.get("deus_hq_cell"))
		if recon_unit.global_position.distance_to(hq_pos) > 190.0 or recon_unit.global_position.distance_to(relay_alpha.global_position) <= 320.0:
			obj1_recon_deployed = true
			objective_completed.emit(1)
			_on_status_message("تم إرسال وحدة الاستطلاع إلى القطاع الصناعي المهجور.")
			_refresh_objectives_ui()

	if relay_alpha != null:
		relay_alpha.call("evaluate_step", delta, deus_active, _ares_units)
	if relay_beta != null:
		relay_beta.call("evaluate_step", delta, deus_active, _ares_units)


func _on_relay_discovered(_rel: Node2D, r_id: String) -> void:
	if r_id == "relay_alpha" and not obj2_relay1_discovered:
		obj1_recon_deployed = true
		obj2_relay1_discovered = true
		objective_completed.emit(2)
		_play_voice(VOICE_SOLVED_PATH)
		_on_status_message("تم اكتشاف محطة الاتصالات ألفا! أمّن المنطقة من حراس ARES.")
	elif r_id == "relay_beta" and not obj5_relay2_discovered:
		obj5_relay2_discovered = true
		objective_completed.emit(5)
		_play_voice(VOICE_SOLVED_PATH)
		_on_status_message("تم رصد محطة الاتصالات بيتا تحت تشويش إلكتروني قوي! حيّد مصدر التشويش.")
	_refresh_objectives_ui()


func _on_relay_secured(_rel: Node2D, r_id: String) -> void:
	if r_id == "relay_alpha" and not obj3_relay1_secured:
		obj3_relay1_secured = true
		objective_completed.emit(3)
		_on_status_message("تم تأمين محيط المحطة ألفا — أبقِ وحدة DEUS قريبة لإعادة التشغيل.")
	_refresh_objectives_ui()


func _on_relay_activated(_rel: Node2D, r_id: String) -> void:
	_play_voice(VOICE_ONLINE_PATH)
	if r_id == "relay_alpha" and not obj4_relay1_active:
		obj4_relay1_active = true
		objective_completed.emit(4)
		_on_status_message("المحطة ألفا متصلة الآن! تم توسيع الرادار — استطلع المحطة الثانية جنوب شرق الخريطة.")
	elif r_id == "relay_beta":
		_restore_lost_deus_units()
	_update_fog_and_visibility()
	_refresh_objectives_ui()


func _on_jammer_disabled(_jammer: Node2D) -> void:
	if not obj6_jammer_disabled:
		obj6_jammer_disabled = true
		objective_completed.emit(6)
		_play_voice(VOICE_SOLVED_PATH)
		_on_status_message("تم تحييد مصدر التشويش الإلكتروني! أعد تشغيل المحطة بيتا الآن.")
		_refresh_objectives_ui()


func _restore_lost_deus_units() -> void:
	if obj7_comms_restored:
		return
	obj7_comms_restored = true
	for su: Node2D in _stranded_units:
		if is_instance_valid(su):
			su.set("permanent_neutralize_on_zero", false)
			su.call("_exit_standby")
	objective_completed.emit(7)

	# الهدف 8: ظهور إشارة THE PRIME CODE وإتمام المهمة 2
	obj8_prime_code_revealed = true
	objective_completed.emit(8)
	_complete_mission("mission_02_lost_signal", [])


func _refresh_objectives_ui() -> void:
	var states: Array[bool] = [
		obj1_recon_deployed,
		obj2_relay1_discovered,
		obj3_relay1_secured,
		obj4_relay1_active,
		obj5_relay2_discovered,
		obj6_jammer_disabled,
		obj7_comms_restored,
		obj8_prime_code_revealed,
	]
	var texts: Array[String] = [
		"1. إرسال وحدة Recon لمنطقة الإشارة",
		"2. اكتشاف أول محطة اتصالات (ألفا)",
		"3. تأمين محيط المحطة ألفا",
		"4. إعادة تشغيل المحطة ألفا",
		"5. اكتشاف المحطة الثانية تحت التشويش (بيتا)",
		"6. تحييد مصدر التشويش الإلكتروني",
		"7. استعادة الاتصال بوحدات DEUS المفقودة",
		"8. فك إشارة THE PRIME CODE",
	]
	for i: int in range(mini(_obj_labels.size(), states.size())):
		var done: bool = states[i]
		_obj_labels[i].text = "%s %s" % ["✅" if done else "⬜", texts[i]]
		_obj_labels[i].add_theme_color_override("font_color", Color("#00FFA3") if done else Color("#F8FAFC"))
