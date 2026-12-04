class_name Mission02LostSignal
extends Node2D

## المهمة الثانية من الحملة — DEUS EX CODE: MISSION 02 (LOST SIGNAL).
## تعيد استخدام أنظمة المهمة 1 المستقرة وتضيف:
## 1. الاستطلاع (Recon)  2. الرادار (RTSRadarSystem)  3. محطات الاتصالات (RTSCommRelay)
## 4. التشويش الإلكتروني (RTSSignalInterference)  5. ضباب الحرب (RTSFogOfWar)
## وتوظّف الأصول غير المستخدمة (Spider Bot, Cyber Terminal, HVY-01 Crimson, ENG-12, Shield Drone, Neural Chip, المركبات المهجورة).

signal objective_completed(index: int)
signal mission_completed()

const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const RTS_CAMERA_SCRIPT := preload("res://scripts/managers/rts_camera.gd")
const SELECTION_MGR_SCRIPT := preload("res://scripts/managers/rts_selection_manager.gd")
const ECONOMY_SCRIPT := preload("res://scripts/economy/rts_economy_manager.gd")
const BUILDING_MGR_SCRIPT := preload("res://scripts/managers/rts_building_manager.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")

const FOG_SCRIPT := preload("res://scripts/managers/rts_fog_of_war.gd")
const RADAR_SCRIPT := preload("res://scripts/managers/rts_radar_system.gd")
const RELAY_SCRIPT := preload("res://scripts/buildings/rts_comm_relay.gd")
const JAMMER_SCRIPT := preload("res://scripts/buildings/rts_signal_interference.gd")
const HERO_BRIDGE_SCRIPT := preload("res://scripts/managers/rts_hero_stage_bridge.gd")
const REACTIVE_BG_SCRIPT := preload("res://scripts/managers/rts_reactive_backdrop.gd")
const AUDIO_DECK_SCRIPT := preload("res://scripts/managers/rts_audio_deck.gd")
const PROTOCOL_SCRIPT := preload("res://scripts/managers/rts_faction_protocol.gd")
const OFFSCREEN_SCRIPT := preload("res://scripts/managers/rts_offscreen_indicators.gd")
const PAUSE_MENU_SCRIPT := preload("res://ui/hud/rts_pause_menu.gd")
const SQUAD_BAR_SCRIPT := preload("res://ui/hud/rts_squad_command_bar.gd")
const DEBRIEF_SCRIPT := preload("res://ui/hud/rts_mission_debrief.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")

const MISSION_DATA_RES := preload("res://data/missions/mission_02_lost_signal_data.tres")
const BLD_CC_RES := preload("res://data/buildings/deus_command_center.tres")
const BLD_PP_RES := preload("res://data/buildings/deus_power_plant.tres")
const BLD_UF_RES := preload("res://data/buildings/deus_unit_factory.tres")

const UNIT_RECON_RES := preload("res://data/units/deus_recon_drone.tres")
const UNIT_BOT_RES := preload("res://data/units/deus_combat_bot.tres")
const UNIT_TANK_RES := preload("res://data/units/deus_medium_tank.tres")
const UNIT_ARES_RES := preload("res://data/units/ares_assault_bot.tres")

const SPRITE_RECON: String = "res://assets/processed/deus/units/deus_recon_drone.png"
const SPRITE_BOT: String = "res://assets/processed/deus/units/deus_combat_bot.png"
const SPRITE_TANK: String = "res://assets/processed/deus/vehicles/deus_medium_tank.png"
const SPRITE_ARES_BOT: String = "res://assets/processed/ares/units/ares_assault_bot.png"
const SPRITE_ARES_MECH: String = "res://assets/processed/ares/units/ares_heavy_mech.png"
const SPRITE_ARES_TANK: String = "res://assets/processed/ares/vehicles/ares_assault_tank.png"
const SPRITE_ENG12: String = "res://assets/cyberforge/characters/ENG-12_character.png"
const SPRITE_SHIELD_DRN: String = "res://assets/processed/deus/units/deus_maintenance_drone.png"
const ICON_PRIME_CHIP: String = "res://assets/cyberforge/assets/CYB-N99_neural_chip.png"

const VOICE_ONLINE_PATH: String = "res://assets/sounds/voices/voice_online.wav"
const VOICE_SOLVED_PATH: String = "res://assets/sounds/voices/voice_challenge_solved.wav"
const VOICE_COMPLETE_PATH: String = "res://assets/sounds/voices/voice_stage_complete.wav"

var iso_map: Node2D = null
var rts_camera: Camera2D = null
var economy: Node = null
var buildings_layer: Node2D = null
var units_layer: Node2D = null
var props_layer: Node2D = null
var fog_of_war: Node2D = null
var building_manager: Node2D = null
var selection_manager: Node2D = null
var radar_widget: Control = null
var offscreen_indicators: Control = null
var pause_menu: CanvasLayer = null
var squad_bar: PanelContainer = null
var mission_debrief: Node = null

var relay_alpha: Node2D = null
var relay_beta: Node2D = null
var signal_jammer: CharacterBody2D = null
var recon_unit: CharacterBody2D = null

var _ares_units: Array[Node2D] = []
var _stranded_units: Array[Node2D] = []
var _voice_player: AudioStreamPlayer = null

# الأهداف الثمانية للمهمة 2
var obj1_recon_deployed: bool = false
var obj2_relay1_discovered: bool = false
var obj3_relay1_secured: bool = false
var obj4_relay1_active: bool = false
var obj5_relay2_discovered: bool = false
var obj6_jammer_disabled: bool = false
var obj7_comms_restored: bool = false
var obj8_prime_code_revealed: bool = false
var is_mission_complete: bool = false

var _hud_layer: CanvasLayer = null
var _res_label: Label = null
var _status_label: Label = null
var _obj_panel: PanelContainer = null
var _obj_labels: Array[Label] = []
var _victory_panel: PanelContainer = null
var _fog_timer: float = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_TAB:
			if _obj_panel != null:
				_obj_panel.visible = not _obj_panel.visible


func _ready() -> void:
	_setup_audio()
	_setup_world_systems()
	_spawn_abandoned_industrial_props()
	_spawn_mission_entities()
	_build_mission_hud()
	_update_fog_and_visibility()
	_refresh_objectives_ui()


func _setup_audio() -> void:
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "MissionVoicePlayer"
	_voice_player.volume_db = -6.0
	add_child(_voice_player)


func _play_voice(res_path: String) -> void:
	if _voice_player == null or not ResourceLoader.exists(res_path):
		return
	var st: AudioStream = load(res_path) as AudioStream
	if st != null:
		_voice_player.stream = st
		_voice_player.play()


## تحرير مشغل الصوت المخصص للمهمة عند مغادرة الشجرة (يمنع بقاء AudioStream مرجعًا).
func _exit_tree() -> void:
	if _voice_player != null and is_instance_valid(_voice_player):
		if _voice_player.is_inside_tree():
			_voice_player.stop()
		_voice_player.stream = null


func _setup_world_systems() -> void:
	iso_map = ISO_MAP_SCRIPT.new() as Node2D
	iso_map.name = "RTSIsoMap"
	iso_map.set("arena_plate_path", "res://assets/environment/terrain/arena_oracle_signal_sanctum.png")
	iso_map.set("arena_plate_is_diamond", true)
	iso_map.set("arena_rim_color", Color("#B388FF"))
	add_child(iso_map)

	economy = ECONOMY_SCRIPT.new()
	economy.name = "RTSEconomyManager"
	add_child(economy)
	economy.call("setup_initial", int(MISSION_DATA_RES.get("starting_energy")), int(MISSION_DATA_RES.get("starting_alloys")))
	economy.connect("resources_changed", _on_resources_changed)

	props_layer = Node2D.new()
	props_layer.name = "AbandonedPropsLayer"
	props_layer.y_sort_enabled = true
	add_child(props_layer)

	buildings_layer = Node2D.new()
	buildings_layer.name = "BuildingsLayer"
	buildings_layer.y_sort_enabled = true
	add_child(buildings_layer)

	units_layer = Node2D.new()
	units_layer.name = "UnitsLayer"
	units_layer.y_sort_enabled = true
	add_child(units_layer)

	fog_of_war = FOG_SCRIPT.new() as Node2D
	fog_of_war.name = "RTSFogOfWar"
	add_child(fog_of_war)
	fog_of_war.call("initialize", iso_map)

	building_manager = BUILDING_MGR_SCRIPT.new() as Node2D
	building_manager.name = "RTSBuildingManager"
	building_manager.set("iso_map", iso_map)
	building_manager.set("economy", economy)
	building_manager.set("buildings_layer", buildings_layer)
	building_manager.set("units_layer", units_layer)
	building_manager.connect("status_message", _on_status_message)
	add_child(building_manager)

	selection_manager = SELECTION_MGR_SCRIPT.new() as Node2D
	selection_manager.name = "RTSSelectionManager"
	selection_manager.set("iso_map", iso_map)
	selection_manager.set("units_container", units_layer)
	add_child(selection_manager)

	rts_camera = RTS_CAMERA_SCRIPT.new() as Camera2D
	rts_camera.name = "RTSCamera"
	add_child(rts_camera)
	var bounds: Rect2 = iso_map.call("get_map_world_bounds")
	var hq_cell: Vector2i = MISSION_DATA_RES.get("deus_hq_cell")
	rts_camera.call("configure_bounds", bounds, iso_map.call("cell_to_world", hq_cell))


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
	var hq_cell: Vector2i = MISSION_DATA_RES.get("deus_hq_cell")
	building_manager.call("place_building", BLD_CC_RES, hq_cell, false)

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
	var shd_unit: CharacterBody2D = _spawn_combat_unit(UNIT_RECON_RES, "deus", SPRITE_SHIELD_DRN, strand_cell + Vector2i(-1, 1), "DEUS_Lost_ShieldDrone", 0.10, -20.0, true)
	for su: CharacterBody2D in [eng_unit, shd_unit]:
		su.set("permanent_neutralize_on_zero", true)
		su.call("apply_sync_disruption", 200.0) # معزولة تمامًا حتى استعادة الشبكة
		_stranded_units.append(su)


func _spawn_combat_unit(
	u_res: Resource,
	f_id: String,
	s_path: String,
	cell: Vector2i,
	node_name: String,
	c_scale: float = 0.0,
	off_y: float = -10.0,
	faces_right: bool = true
) -> CharacterBody2D:
	var u: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	u.name = node_name
	u.set("unit_data", u_res)
	u.set("faction_id", f_id)
	u.set("sprite_path", s_path)
	u.set("native_faces_right", faces_right)
	u.set("sprite_offset_y", off_y)
	if c_scale > 0.0:
		u.set("custom_sprite_scale", c_scale)
	u.position = iso_map.call("cell_to_world", cell)

	var brain: Node = COMBAT_BRAIN_SCRIPT.new()
	brain.name = "RTSAvatarBrain"
	u.add_child(brain)
	units_layer.add_child(u)
	return u


func _process(delta: float) -> void:
	_fog_timer += delta
	if _fog_timer >= 0.15:
		_fog_timer = 0.0
		_update_fog_and_visibility()

	var deus_active: Array[Node2D] = []
	for child: Node in units_layer.get_children():
		if child is Node2D and is_instance_valid(child) and str(child.get("faction_id")) == "deus":
			if not bool(child.get("is_in_standby")):
				deus_active.append(child as Node2D)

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


func _update_fog_and_visibility() -> void:
	if fog_of_war == null or iso_map == null:
		return
	var sources: Array[Dictionary] = []
	var hq_cell: Vector2i = MISSION_DATA_RES.get("deus_hq_cell")
	sources.append({"cell": hq_cell, "radius": 5})

	for child: Node in units_layer.get_children():
		if not (child is Node2D) or not is_instance_valid(child):
			continue
		var u := child as Node2D
		if str(u.get("faction_id")) == "deus" and not bool(u.get("is_in_standby")):
			var uc: Vector2i = iso_map.call("world_to_cell", u.global_position)
			var is_recon: bool = str(u.call("get_unit_class")) == "recon" if u.has_method("get_unit_class") else false
			sources.append({"cell": uc, "radius": 6 if is_recon else 4})

	for rel: Node2D in [relay_alpha, relay_beta]:
		if rel != null and is_instance_valid(rel) and bool(rel.call("is_relay_active")):
			sources.append({"cell": rel.get("grid_cell"), "radius": int(rel.get("vision_radius_cells"))})

	fog_of_war.call("refresh_visibility", sources)

	# إخفاء الأعداء ومصدر التشويش داخل ضباب الحرب غير المرئي
	for e: Node2D in _ares_units:
		if is_instance_valid(e):
			e.visible = bool(fog_of_war.call("is_world_visible", e.global_position)) or bool(e.get("is_in_standby"))
	if signal_jammer != null and is_instance_valid(signal_jammer):
		var j_vis: bool = bool(fog_of_war.call("is_world_visible", signal_jammer.global_position))
		signal_jammer.visible = j_vis or bool(signal_jammer.get("is_in_standby"))
		if j_vis:
			signal_jammer.call("mark_discovered")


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
	is_mission_complete = true
	objective_completed.emit(8)
	_play_voice(VOICE_COMPLETE_PATH)
	if mission_debrief != null:
		mission_debrief.call("attach_to_victory_panel", _victory_panel)
	if _victory_panel != null:
		_victory_panel.visible = true
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs != null and cs.has_method("complete_stage"):
		cs.call("complete_stage", "mission_02_lost_signal")
	mission_completed.emit()


func _build_mission_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "Mission02HUD"
	_hud_layer.layer = 16
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.08, 0.16, 0.74)
	style.border_color = Color(0.0, 0.83, 1.0, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0

	# الشريط العلوي المدمج
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 10.0
	top.offset_top = 6.0
	top.offset_right = -10.0
	top.offset_bottom = 42.0
	top.add_theme_stylebox_override("panel", style)
	root.add_child(top)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 10)
	top.add_child(top_hbox)

	var toggle_obj_btn := Button.new()
	toggle_obj_btn.name = "ToggleObjectivesButton"
	toggle_obj_btn.text = "📋 الأهداف [Tab]"
	toggle_obj_btn.focus_mode = Control.FOCUS_NONE
	toggle_obj_btn.pressed.connect(func() -> void:
		if _obj_panel != null:
			_obj_panel.visible = not _obj_panel.visible
	)
	top_hbox.add_child(toggle_obj_btn)

	var title_lbl := Label.new()
	title_lbl.text = "%s — %s" % [str(MISSION_DATA_RES.get("chapter_title_ar")), str(MISSION_DATA_RES.get("mission_title_ar"))]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", Color("#00D4FF"))
	top_hbox.add_child(title_lbl)

	_res_label = Label.new()
	_res_label.text = "⚡ ENERGY: 0 / 120   |   🔩 ALLOYS: 380"
	_res_label.add_theme_font_size_override("font_size", 12)
	top_hbox.add_child(_res_label)

	var back_m1_btn := Button.new()
	back_m1_btn.name = "BackMission01Button"
	back_m1_btn.text = "◀ المرحلة 1"
	back_m1_btn.focus_mode = Control.FOCUS_NONE
	back_m1_btn.pressed.connect(func() -> void:
		var tree: SceneTree = get_tree()
		if tree != null and ResourceLoader.exists("res://scenes/battlefield/mission_01_system_reboot.tscn"):
			tree.change_scene_to_file("res://scenes/battlefield/mission_01_system_reboot.tscn")
	)
	top_hbox.add_child(back_m1_btn)

	var next_m3_top := Button.new()
	next_m3_top.name = "TopNextStage03Button"
	next_m3_top.text = "🏦 المرحلة 3: الاقتصاد والخارجية ▶"
	next_m3_top.focus_mode = Control.FOCUS_NONE
	next_m3_top.pressed.connect(func() -> void:
		var tree: SceneTree = get_tree()
		if tree != null and ResourceLoader.exists("res://scenes/battlefield/deus_mining_diplomacy_hub.tscn"):
			tree.change_scene_to_file("res://scenes/battlefield/deus_mining_diplomacy_hub.tscn")
	)
	top_hbox.add_child(next_m3_top)
	FLOW.make_map_button(top_hbox)

	var hero_bridge: Node = HERO_BRIDGE_SCRIPT.new()
	hero_bridge.name = "RTSHeroStageBridge"
	add_child(hero_bridge)
	var hero_ref: Node2D = hero_bridge.call("mount", iso_map, units_layer, rts_camera, Vector2i(4, 5))
	# التمرير يضيف زر [E] في نهاية الشريط بعد بقية أزرار المرحلة
	if hero_bridge.has_method("build_toggle_button"):
		hero_bridge.call("build_toggle_button", top_hbox)

	var bg_layer: CanvasLayer = REACTIVE_BG_SCRIPT.new() as CanvasLayer
	bg_layer.name = "RTSReactiveBackdrop"
	bg_layer.set("default_bg_id", "oracle_signal_sanctum")
	add_child(bg_layer)
	bg_layer.call("bind_targets", rts_camera, hero_ref)

	var protocol: Node2D = PROTOCOL_SCRIPT.new() as Node2D
	protocol.name = "RTSFactionProtocol"
	add_child(protocol)
	protocol.call("configure", "oracle", units_layer, buildings_layer, fog_of_war, rts_camera)
	protocol.call("mount_ui", top_hbox, root)

	var audio_deck: Node = AUDIO_DECK_SCRIPT.new()
	audio_deck.name = "RTSAudioDeck"
	add_child(audio_deck)
	audio_deck.call("mount_ui", top_hbox, root)
	audio_deck.call("bind_stage_signals", building_manager, selection_manager, null, hero_ref)
	audio_deck.call("set_track", 1)

	offscreen_indicators = OFFSCREEN_SCRIPT.new() as Control
	offscreen_indicators.name = "RTSOffscreenIndicators"
	root.add_child(offscreen_indicators)
	offscreen_indicators.call("configure", rts_camera, units_layer, buildings_layer, "deus")
	if relay_alpha != null:
		offscreen_indicators.call("set_objective_marker", "relay_alpha", relay_alpha, "محطة ألفا", Color("#FDE047"), "📡", 1)
	if relay_beta != null:
		offscreen_indicators.call("set_objective_marker", "relay_beta", relay_beta, "محطة بيتا", Color("#FDE047"), "📡", 1)
	if signal_jammer != null:
		offscreen_indicators.call("set_objective_marker", "signal_jammer", signal_jammer, "مصدر التشويش", Color("#EF4444"), "⚠", 2)

	# لوحة الأهداف الثمانية المدمجة والقابلة للطي (أعلى اليسار)
	_obj_panel = PanelContainer.new()
	_obj_panel.name = "ObjectivesPanel"
	_obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_obj_panel.offset_left = 10.0
	_obj_panel.offset_top = 48.0
	_obj_panel.offset_right = 278.0
	_obj_panel.offset_bottom = 248.0
	_obj_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_obj_panel)

	var obj_vbox := VBoxContainer.new()
	obj_vbox.add_theme_constant_override("separation", 3)
	_obj_panel.add_child(obj_vbox)

	var ot := Label.new()
	ot.text = "الأهداف (Tab للإخفاء)"
	ot.add_theme_font_size_override("font_size", 11)
	ot.add_theme_color_override("font_color", Color("#38BDF8"))
	obj_vbox.add_child(ot)

	_obj_labels.clear()
	for _i: int in range(8):
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 10)
		obj_vbox.add_child(lbl)
		_obj_labels.append(lbl)

	# لوحة الرادار المصغّر التفاعلية (أعلى اليمين — كليك يسار: تحريك الكاميرا | كليك يمين: تحريك الوحدات)
	var radar_panel := PanelContainer.new()
	radar_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	radar_panel.offset_left = -180.0
	radar_panel.offset_top = 48.0
	radar_panel.offset_right = -10.0
	radar_panel.offset_bottom = 228.0
	radar_panel.add_theme_stylebox_override("panel", style)
	root.add_child(radar_panel)

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 3)
	radar_panel.add_child(r_vbox)

	var r_lbl := Label.new()
	r_lbl.text = "📡 RADAR (يسار:كاميرا | يمين:أمر)"
	r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_lbl.add_theme_font_size_override("font_size", 9)
	r_lbl.add_theme_color_override("font_color", Color("#00F0FF"))
	r_vbox.add_child(r_lbl)

	radar_widget = RADAR_SCRIPT.new() as Control
	radar_widget.name = "RTSRadarSystem"
	radar_panel.name = "TacticalMinimapPanel"
	radar_widget.set("iso_map", iso_map)
	radar_widget.set("fog_of_war", fog_of_war)
	radar_widget.set("units_layer", units_layer)
	radar_widget.set("buildings_layer", buildings_layer)
	radar_widget.set("rts_camera", rts_camera)
	radar_widget.set("host_panel", radar_panel)
	var toggle_radar_btn := Button.new()
	toggle_radar_btn.name = "ToggleRadarButton"
	toggle_radar_btn.text = "📡 [M]"
	toggle_radar_btn.focus_mode = Control.FOCUS_NONE
	toggle_radar_btn.add_theme_font_size_override("font_size", 11)
	toggle_radar_btn.pressed.connect(func() -> void:
		radar_panel.visible = not radar_panel.visible
	)
	top_hbox.add_child(toggle_radar_btn)

	squad_bar = SQUAD_BAR_SCRIPT.new() as PanelContainer
	root.add_child(squad_bar)
	squad_bar.call("bind_selection_manager", selection_manager, -76.0)

	pause_menu = PAUSE_MENU_SCRIPT.new() as CanvasLayer
	add_child(pause_menu)
	pause_menu.call("mount", top_hbox, building_manager, "المهمة 2: LOST SIGNAL")

	mission_debrief = DEBRIEF_SCRIPT.new()
	mission_debrief.name = "RTSMissionDebrief"
	add_child(mission_debrief)
	mission_debrief.call("configure", "mission_02_lost_signal", units_layer, 300.0)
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

	# الشريط السفلي العائم المدمج (لا يحجب زوايا الخريطة)
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.offset_left = -320.0
	bottom.offset_top = -70.0
	bottom.offset_right = 320.0
	bottom.offset_bottom = -8.0
	bottom.add_theme_stylebox_override("panel", style)
	root.add_child(bottom)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 5)
	bottom.add_child(b_vbox)

	_status_label = Label.new()
	_status_label.text = str(MISSION_DATA_RES.get("briefing_ar"))
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color("#FDE047"))
	b_vbox.add_child(_status_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	b_vbox.add_child(btn_row)

	var btn_pp := Button.new()
	btn_pp.text = "⚡ محطة طاقة (120 🔩)"
	btn_pp.focus_mode = Control.FOCUS_NONE
	btn_pp.pressed.connect(func() -> void: building_manager.call("start_placement", BLD_PP_RES))
	btn_row.add_child(btn_pp)

	var btn_uf := Button.new()
	btn_uf.text = "🏭 مصنع وحدات (180 🔩)"
	btn_uf.focus_mode = Control.FOCUS_NONE
	btn_uf.pressed.connect(func() -> void: building_manager.call("start_placement", BLD_UF_RES))
	btn_row.add_child(btn_uf)

	var btn_recon := Button.new()
	btn_recon.text = "🛸 إنتاج Recon (60 🔩)"
	btn_recon.focus_mode = Control.FOCUS_NONE
	btn_recon.pressed.connect(func() -> void: building_manager.call("produce_unit", UNIT_RECON_RES, SPRITE_RECON))
	btn_row.add_child(btn_recon)

	# شاشة إتمام المهمة وإشارة THE PRIME CODE
	_victory_panel = PanelContainer.new()
	_victory_panel.name = "PrimeCodeVictoryPanel"
	_victory_panel.visible = false
	_victory_panel.set_anchors_preset(Control.PRESET_CENTER)
	_victory_panel.offset_left = -280.0
	_victory_panel.offset_top = -145.0
	_victory_panel.offset_right = 280.0
	_victory_panel.offset_bottom = 145.0
	_victory_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_victory_panel)

	var v_box := VBoxContainer.new()
	v_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v_box.add_theme_constant_override("separation", 10)
	_victory_panel.add_child(v_box)

	if ResourceLoader.exists(ICON_PRIME_CHIP):
		var icon_rect := TextureRect.new()
		icon_rect.texture = load(ICON_PRIME_CHIP) as Texture2D
		icon_rect.custom_minimum_size = Vector2(56.0, 56.0)
		icon_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v_box.add_child(icon_rect)

	var vt := Label.new()
	vt.text = "✅ MISSION COMPLETE — LOST SIGNAL"
	vt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vt.add_theme_font_size_override("font_size", 18)
	vt.add_theme_color_override("font_color", Color("#00FFA3"))
	v_box.add_child(vt)

	var vd := Label.new()
	vd.text = "تمت استعادة شبكة اتصالات DEUS وإنقاذ الوحدات المفقودة (ENG-12 و Shield Drone).\nتم فك تردد الإشارة الغامضة: [ THE PRIME CODE ]\nالمرحلة التالية: تأسيس الاقتصاد والتعدين والبنك والأبحاث والعلاقات الخارجية."
	vd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vd.add_theme_font_size_override("font_size", 13)
	v_box.add_child(vd)

	var next_s3_btn := Button.new()
	next_s3_btn.name = "VictoryNextStage03Button"
	next_s3_btn.text = "▶ الانتقال إلى المرحلة 3: التعدين والبنك والأبحاث والخارجية"
	next_s3_btn.focus_mode = Control.FOCUS_NONE
	next_s3_btn.custom_minimum_size = Vector2(340.0, 38.0)
	next_s3_btn.pressed.connect(func() -> void:
		var tree: SceneTree = get_tree()
		if tree != null and ResourceLoader.exists("res://scenes/battlefield/deus_mining_diplomacy_hub.tscn"):
			tree.change_scene_to_file("res://scenes/battlefield/deus_mining_diplomacy_hub.tscn")
	)
	v_box.add_child(next_s3_btn)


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


func _on_resources_changed(e_used: int, e_cap: int, alloys_val: int, data_val: int, core_val: int) -> void:
	if _res_label != null:
		_res_label.text = "⚡ ENERGY: %d / %d   |   🔩 ALLOYS: %d   |   💾 DATA: %d   |   💠 CORE: %d" % [e_used, e_cap, alloys_val, data_val, core_val]


func _on_status_message(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg
