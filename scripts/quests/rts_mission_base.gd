class_name RTSMissionBase
extends Node2D

# cspell:disable
## الطبقة الأساسية المشتركة لمراحل الحملة الإيزومترية في DEUS EX CODE.
## تجمع تهيئة العالم، الضباب، الكاميرا، الاقتصاد، البناء، التحديد، البطل، الرادار، الصوت،
## وشريط الأهداف وشاشة النصر، وتترك للمهمة الفرعية تعريف بياناتها وأهدافها وسيناريوها فقط.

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
const HERO_BRIDGE_SCRIPT := preload("res://scripts/managers/rts_hero_stage_bridge.gd")
const REACTIVE_BG_SCRIPT := preload("res://scripts/managers/rts_reactive_backdrop.gd")
const AUDIO_DECK_SCRIPT := preload("res://scripts/managers/rts_audio_deck.gd")
const PROTOCOL_SCRIPT := preload("res://scripts/managers/rts_faction_protocol.gd")
const CYBER_WARFARE_SCRIPT := preload("res://scripts/managers/rts_cyber_warfare.gd")
const OFFSCREEN_SCRIPT := preload("res://scripts/managers/rts_offscreen_indicators.gd")
const PAUSE_MENU_SCRIPT := preload("res://ui/hud/rts_pause_menu.gd")
const SQUAD_BAR_SCRIPT := preload("res://ui/hud/rts_squad_command_bar.gd")
const DEBRIEF_SCRIPT := preload("res://ui/hud/rts_mission_debrief.gd")
const ECONOMY_BASE_SCRIPT := preload("res://scripts/managers/rts_economy_base.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const LANG := preload("res://scripts/core/rts_language.gd")
const CLASSIC_FRAME := preload("res://ui/hud/rts_classic_hud_frame.gd")
const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")
const MOBILE_OVERLAY_SCRIPT := preload("res://ui/hud/rts_mobile_touch_overlay.gd")

const BLD_CC_RES := preload("res://data/buildings/deus_command_center.tres")
const BLD_PP_RES := preload("res://data/buildings/deus_power_plant.tres")
const BLD_UF_RES := preload("res://data/buildings/deus_unit_factory.tres")

const UNIT_RECON_RES := preload("res://data/units/deus_recon_drone.tres")
const UNIT_BOT_RES := preload("res://data/units/deus_combat_bot.tres")
const UNIT_TANK_RES := preload("res://data/units/deus_medium_tank.tres")
const UNIT_ARES_RES := preload("res://data/units/ares_assault_bot.tres")
const UNIT_ORACLE_TROOPER_RES := preload("res://data/units/oracle_trooper.tres")
const UNIT_ORACLE_CHAMPION_RES := preload("res://data/units/oracle_champion.tres")
const UNIT_ORACLE_VEHICLE_RES := preload("res://data/units/oracle_vehicle.tres")

const SPRITE_RECON: String = "res://assets/processed/deus/units/deus_recon_drone.png"
const SPRITE_BOT: String = "res://assets/processed/deus/units/deus_combat_bot.png"
const SPRITE_TANK: String = "res://assets/processed/deus/vehicles/deus_medium_tank.png"
const SPRITE_ARES_BOT: String = "res://assets/processed/ares/units/ares_assault_bot.png"
const SPRITE_ARES_MECH: String = "res://assets/processed/ares/units/ares_heavy_mech.png"
const SPRITE_ARES_TANK: String = "res://assets/processed/ares/vehicles/ares_assault_tank.png"
const SPRITE_ORACLE_TROOPER: String = "res://assets/processed/oracle/units/oracle_trooper.png"
const SPRITE_ORACLE_CHAMPION: String = "res://assets/processed/oracle/units/oracle_champion.png"
const SPRITE_ORACLE_VEHICLE: String = "res://assets/processed/oracle/vehicles/oracle_vehicle.png"

const VOICE_ONLINE_PATH: String = "res://assets/sounds/voices/voice_online.wav"
const VOICE_SOLVED_PATH: String = "res://assets/sounds/voices/voice_challenge_solved.wav"
const VOICE_COMPLETE_PATH: String = "res://assets/sounds/voices/voice_stage_complete.wav"

var iso_map: Node2D = null
var rts_camera: Camera2D = null
var economy: Node = null
var buildings_layer: Node2D = null
var units_layer: Node2D = null
var fog_of_war: Node2D = null
var building_manager: Node2D = null
var selection_manager: Node2D = null
var radar_widget: Control = null
var offscreen_indicators: Control = null
var pause_menu: CanvasLayer = null
var squad_bar: PanelContainer = null
var mission_debrief: Node = null
var audio_deck: Node = null
var mobile_touch_overlay: CanvasLayer = null

var signal_jammer: CharacterBody2D = null
var hq_node: Node2D = null
var economy_base: Node2D = null
var protocol_node: Node2D = null
var cyber_warfare: Node2D = null

var is_mission_complete: bool = false
var objectives: Array[Dictionary] = []

var _voice_player: AudioStreamPlayer = null
var _hud_layer: CanvasLayer = null
var _res_label: Label = null
var _status_label: Label = null
var _obj_panel: PanelContainer = null
var _obj_labels: Array[Label] = []
var _victory_panel: PanelContainer = null
var _fog_timer: float = 0.0
var _mission_cfg: Dictionary = {}


# === خطافات تخصيص المهمة (تتجاوزها المهام الفرعية) ===

func _get_mission_data() -> Resource:
	return null


func _get_mission_config() -> Dictionary:
	return {}


func _build_objective_specs() -> Array[Dictionary]:
	return []


func _spawn_mission_entities() -> void:
	pass


func _register_offscreen_markers() -> void:
	pass


func _append_extra_vision_sources(_sources: Array[Dictionary]) -> void:
	pass


func _get_fog_tracked_enemies() -> Array[Node2D]:
	return []


func _on_mission_tick(_delta: float, _deus_active: Array[Node2D]) -> void:
	pass


func _check_mission_victory() -> void:
	pass


func _setup_extra_world_layers() -> void:
	pass


func _setup_extra_world_systems() -> void:
	pass


func _mount_radar_widget(hud_root: Control, top_hbox: HBoxContainer, _style: StyleBoxFlat) -> void:
	radar_widget = RADAR_SCRIPT.mount_collapsible_radar(
		hud_root, top_hbox, iso_map, units_layer, buildings_layer, rts_camera, selection_manager, fog_of_war, "top_right", 48.0, false
	)


# === دورة الحياة المشتركة ===

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_TAB:
			if _obj_panel != null:
				_obj_panel.visible = not _obj_panel.visible


func _ready() -> void:
	_mission_cfg = _get_mission_config()
	objectives = _build_objective_specs()
	_setup_audio()
	_setup_world_systems()
	_spawn_mission_entities()
	_build_mission_hud()
	_update_fog_and_visibility()
	_refresh_objectives_ui()


func _exit_tree() -> void:
	if _voice_player != null and is_instance_valid(_voice_player):
		if _voice_player.is_inside_tree():
			_voice_player.stop()
		_voice_player.stream = null
		if _voice_player.get_parent() == self:
			remove_child(_voice_player)
		_voice_player.free()
	_voice_player = null


func _process(delta: float) -> void:
	if fog_of_war != null:
		_fog_timer += delta
		if _fog_timer >= 0.15:
			_fog_timer = 0.0
			_update_fog_and_visibility()

	var deus_active: Array[Node2D] = _get_active_deus_units()
	_on_mission_tick(delta, deus_active)
	_check_mission_victory()


# === الصوت ===

func _setup_audio() -> void:
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "MissionVoicePlayer"
	_voice_player.volume_db = -6.0
	add_child(_voice_player)


func _play_voice(res_path: String) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _voice_player == null or not ResourceLoader.exists(res_path):
		return
	var st: AudioStream = load(res_path) as AudioStream
	if st != null:
		_voice_player.stream = st
		_voice_player.play()


# === العالم والوحدات والضباب ===

func _get_commander_rpg_modifiers() -> Dictionary:
	if is_inside_tree() and get_tree() != null and get_tree().root != null:
		var cs: Node = get_tree().root.get_node_or_null("CampaignState")
		if cs != null and cs.has_method("get_commander_modifiers"):
			return cs.call("get_commander_modifiers") as Dictionary
	return {
		"unit_sync_mult": 1.0,
		"unit_disruption_mult": 1.0,
		"start_resource_mult": 1.0,
		"repair_efficiency_mult": 1.0,
		"data_income_mult": 1.0,
		"cyber_cooldown_mult": 1.0,
		"cyber_cost_mult": 1.0,
		"hero_sync_mult": 1.0,
		"hero_speed_mult": 1.0,
		"xp_mult": 1.0,
		"diplomacy_bonus": 0,
	}


func _setup_world_systems() -> void:
	var data: Resource = _get_mission_data()
	var rpg_mods: Dictionary = _get_commander_rpg_modifiers()
	var res_mult: float = float(rpg_mods.get("start_resource_mult", 1.0))
	var data_mult: float = float(rpg_mods.get("data_income_mult", 1.0))
	iso_map = ISO_MAP_SCRIPT.new() as Node2D
	iso_map.name = "RTSIsoMap"
	var plate_path: String = str(_mission_cfg.get("arena_plate_path", ""))
	if not plate_path.is_empty():
		iso_map.set("arena_plate_path", plate_path)
	if _mission_cfg.has("arena_plate_is_diamond"):
		iso_map.set("arena_plate_is_diamond", bool(_mission_cfg["arena_plate_is_diamond"]))
	if _mission_cfg.has("arena_rim_color"):
		iso_map.set("arena_rim_color", _mission_cfg["arena_rim_color"])
	if _mission_cfg.has("biome_id"):
		iso_map.set("biome_id", str(_mission_cfg["biome_id"]))
	add_child(iso_map)

	economy = ECONOMY_SCRIPT.new()
	economy.name = "RTSEconomyManager"
	add_child(economy)
	var start_e: int = int(data.get("starting_energy")) if data != null else int(_mission_cfg.get("starting_energy", 0))
	var start_a_raw: int = int(data.get("starting_alloys")) if data != null else int(_mission_cfg.get("starting_alloys", 480))
	var start_a: int = int(round(float(start_a_raw) * res_mult))
	var start_d: int = int(round(float(int(_mission_cfg.get("starting_data", 50))) * res_mult))
	economy.call("setup_initial", start_e, start_a, true, start_d)
	economy.call("set_data_income", float(_mission_cfg.get("data_income_per_sec", 1.5)) * data_mult)
	economy.connect("resources_changed", _on_resources_changed)

	_setup_extra_world_layers()

	buildings_layer = Node2D.new()
	buildings_layer.name = "BuildingsLayer"
	buildings_layer.y_sort_enabled = true
	add_child(buildings_layer)

	units_layer = Node2D.new()
	units_layer.name = "UnitsLayer"
	units_layer.y_sort_enabled = true
	add_child(units_layer)

	if bool(_mission_cfg.get("enable_fog", true)):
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
	if _mission_cfg.has("building_visual_faction_id"):
		building_manager.set("visual_faction_id", str(_mission_cfg["building_visual_faction_id"]))
	building_manager.connect("building_placed", _on_building_placed)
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
	var focus_pos: Vector2 = iso_map.call("cell_to_world", data.get("deus_hq_cell")) if data != null else iso_map.call("get_deus_hq_world_pos")
	rts_camera.call("configure_bounds", bounds, focus_pos)
	_setup_extra_world_systems()


func _spawn_starter_deus_squad(hq_cell: Vector2i, name_suffix: String) -> Array[CharacterBody2D]:
	hq_node = building_manager.call("place_building", BLD_CC_RES, hq_cell, false) as Node2D
	var recon: CharacterBody2D = _spawn_combat_unit(UNIT_RECON_RES, "deus", SPRITE_RECON, hq_cell + Vector2i(2, 2), "DEUS_Recon_" + name_suffix)
	var bot1: CharacterBody2D = _spawn_combat_unit(UNIT_BOT_RES, "deus", SPRITE_BOT, hq_cell + Vector2i(1, 3), "DEUS_Bot_" + name_suffix + "01")
	var tank1: CharacterBody2D = _spawn_combat_unit(UNIT_TANK_RES, "deus", SPRITE_TANK, hq_cell + Vector2i(3, 1), "DEUS_Tank_" + name_suffix + "01")
	var starter: Array[Node2D] = [recon, bot1, tank1]
	selection_manager.call("select_units", starter)
	selection_manager.call("assign_control_group", 1)
	return [recon, bot1, tank1]


func _spawn_combat_unit(
	u_res: Resource,
	f_id: String,
	s_path: String,
	cell: Vector2i,
	node_name: String,
	c_scale: float = 0.0,
	off_y: float = -10.0,
	faces_right: bool = true,
	visual_faction_id: String = ""
) -> CharacterBody2D:
	var u: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	u.name = node_name
	u.set("unit_data", u_res)
	u.set("faction_id", f_id)
	if not visual_faction_id.is_empty():
		u.set("visual_faction_id", visual_faction_id)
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
	if f_id == "deus":
		var rpg_mods: Dictionary = _get_commander_rpg_modifiers()
		var sync_mult: float = float(rpg_mods.get("unit_sync_mult", 1.0))
		if sync_mult > 1.001:
			var cur_max: float = float(u.get("max_sync"))
			u.set("max_sync", cur_max * sync_mult)
			u.set("sync_level", cur_max * sync_mult)
	return u


func _get_active_deus_units() -> Array[Node2D]:
	var active: Array[Node2D] = []
	if units_layer == null:
		return active
	for child: Node in units_layer.get_children():
		if child is Node2D and is_instance_valid(child) and str(child.get("faction_id")) == "deus":
			var sb_v: Variant = child.get("is_in_standby")
			if sb_v is bool and not bool(sb_v):
				active.append(child as Node2D)
	return active


func _update_fog_and_visibility() -> void:
	if fog_of_war == null or iso_map == null:
		return
	var data: Resource = _get_mission_data()
	var hq_cell: Vector2i = data.get("deus_hq_cell") as Vector2i if data != null else Vector2i(3, 4)
	var sources: Array[Dictionary] = [{"cell": hq_cell, "radius": 5}]

	for child: Node in units_layer.get_children():
		if not (child is Node2D) or not is_instance_valid(child):
			continue
		var u := child as Node2D
		var sb_u: Variant = u.get("is_in_standby")
		if str(u.get("faction_id")) == "deus" and sb_u is bool and not bool(sb_u):
			var uc: Vector2i = iso_map.call("world_to_cell", u.global_position)
			var is_recon: bool = str(u.call("get_unit_class")) == "recon" if u.has_method("get_unit_class") else false
			sources.append({"cell": uc, "radius": 6 if is_recon else 4})

	_append_extra_vision_sources(sources)
	if cyber_warfare != null and cyber_warfare.has_method("get_active_scan_sources"):
		for scan_src: Variant in (cyber_warfare.call("get_active_scan_sources") as Array):
			if scan_src is Dictionary:
				sources.append(scan_src as Dictionary)
	fog_of_war.call("refresh_visibility", sources)

	for e: Node2D in _get_fog_tracked_enemies():
		if is_instance_valid(e):
			e.visible = bool(fog_of_war.call("is_world_visible", e.global_position)) or bool(e.get("is_in_standby"))
	if signal_jammer != null and is_instance_valid(signal_jammer):
		var j_vis: bool = bool(fog_of_war.call("is_world_visible", signal_jammer.global_position))
		signal_jammer.visible = j_vis or bool(signal_jammer.get("is_in_standby"))
		if j_vis:
			signal_jammer.call("mark_discovered")


# === واجهة المرحلة والأنظمة الملحقة ===

func _create_hud_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	return CLASSIC_FRAME.make_classic_panel_style(border_col, clampf(bg_col.a, 0.86, 0.96), false)


func _mount_shared_hud_systems(
	top_hbox: HBoxContainer,
	hud_root: Control,
	hero_cell: Vector2i,
	bg_id: String,
	protocol_faction: String,
	audio_track: int = 0,
	build_hero_toggle_btn: bool = true,
	mount_hero_in_top_hbox: bool = false
) -> Node2D:
	CLASSIC_FRAME.mount_outer_frame(hud_root, _mission_cfg.get("panel_border_color", Color("#C8A45D")) as Color)
	var hero_bridge: Node = HERO_BRIDGE_SCRIPT.new()
	hero_bridge.name = "RTSHeroStageBridge"
	add_child(hero_bridge)
	var hero_ref: Node2D = hero_bridge.call("mount", iso_map, units_layer, rts_camera, hero_cell, top_hbox if mount_hero_in_top_hbox else null)
	if build_hero_toggle_btn and not mount_hero_in_top_hbox and hero_bridge.has_method("build_toggle_button"):
		hero_bridge.call("build_toggle_button", top_hbox)

	var bg_layer: CanvasLayer = REACTIVE_BG_SCRIPT.new() as CanvasLayer
	bg_layer.name = "RTSReactiveBackdrop"
	bg_layer.set("default_bg_id", bg_id)
	add_child(bg_layer)
	bg_layer.call("bind_targets", rts_camera, hero_ref)

	protocol_node = PROTOCOL_SCRIPT.new() as Node2D
	protocol_node.name = "RTSFactionProtocol"
	add_child(protocol_node)
	protocol_node.call("configure", protocol_faction, units_layer, buildings_layer, fog_of_war, rts_camera)
	protocol_node.call("mount_ui", top_hbox, hud_root)

	cyber_warfare = CYBER_WARFARE_SCRIPT.new() as Node2D
	cyber_warfare.name = "RTSCyberWarfare"
	cyber_warfare.connect("status_message", _on_status_message)
	add_child(cyber_warfare)
	cyber_warfare.call("configure", {
		"player_faction": "deus",
		"economy": economy,
		"iso_map": iso_map,
		"units_layer": units_layer,
		"buildings_layer": buildings_layer,
		"fog_of_war": fog_of_war,
		"camera": rts_camera,
	})
	var rpg_mods: Dictionary = _get_commander_rpg_modifiers()
	cyber_warfare.call("set_rpg_modifiers", float(rpg_mods.get("cyber_cooldown_mult", 1.0)), float(rpg_mods.get("cyber_cost_mult", 1.0)))
	cyber_warfare.call("mount_ui", hud_root, -82.0)

	audio_deck = AUDIO_DECK_SCRIPT.new()
	audio_deck.name = "RTSAudioDeck"
	add_child(audio_deck)
	audio_deck.call("mount_ui", top_hbox, hud_root)
	audio_deck.call("bind_stage_signals", building_manager, selection_manager, null, hero_ref)
	if audio_track >= 0:
		audio_deck.call("set_track", audio_track)

	offscreen_indicators = OFFSCREEN_SCRIPT.new() as Control
	offscreen_indicators.name = "RTSOffscreenIndicators"
	hud_root.add_child(offscreen_indicators)
	offscreen_indicators.call("configure", rts_camera, units_layer, buildings_layer, "deus")
	_register_offscreen_markers()

	PLATFORM.apply_window_ui_scale(get_tree())
	if mobile_touch_overlay != null and is_instance_valid(mobile_touch_overlay):
		mobile_touch_overlay.call("mount", {
			"camera": rts_camera,
			"selection_manager": selection_manager,
			"building_manager": building_manager,
			"hero_node": hero_ref,
		})
	else:
		mobile_touch_overlay = MOBILE_OVERLAY_SCRIPT.new() as CanvasLayer
		add_child(mobile_touch_overlay)
		mobile_touch_overlay.call("mount", {
			"camera": rts_camera,
			"selection_manager": selection_manager,
			"building_manager": building_manager,
			"hero_node": hero_ref,
		})
	call_deferred("_apply_mobile_hud_polish", hud_root, top_hbox.get_parent() as Control)
	return hero_ref


func _apply_mobile_hud_polish(hud_root: Control, top_bar: Control) -> void:
	if not is_inside_tree():
		return
	PLATFORM.apply_hud_mobile_readability(hud_root, top_bar)


func _build_mission_hud() -> void:
	var data: Resource = _get_mission_data()
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = str(_mission_cfg.get("hud_name", "MissionHUD"))
	_hud_layer.layer = 16
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	var style := _create_hud_style(
		_mission_cfg.get("panel_bg_color", Color(0.05, 0.04, 0.14, 0.76)) as Color,
		_mission_cfg.get("panel_border_color", Color(0.70, 0.53, 1.0, 0.7)) as Color
	)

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
	toggle_obj_btn.text = LANG.pick("📋 Objectives [Tab]", "📋 الأهداف [Tab]")
	toggle_obj_btn.focus_mode = Control.FOCUS_NONE
	toggle_obj_btn.pressed.connect(func() -> void:
		if _obj_panel != null:
			_obj_panel.visible = not _obj_panel.visible
	)
	top_hbox.add_child(toggle_obj_btn)

	var title_color: Color = _mission_cfg.get("title_color", Color("#C4B5FD")) as Color
	var title_lbl := Label.new()
	if data != null:
		title_lbl.text = "%s — %s" % [str(data.get("chapter_title_ar")), str(data.get("mission_title_ar"))]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", title_color)
	top_hbox.add_child(title_lbl)

	_res_label = Label.new()
	_res_label.text = str(_mission_cfg.get("initial_res_text", "⚡ ENERGY: 0 / 120   |   🔩 ALLOYS: 480"))
	_res_label.add_theme_font_size_override("font_size", 12)
	top_hbox.add_child(_res_label)

	var prev_scene: String = str(_mission_cfg.get("prev_scene", ""))
	if not prev_scene.is_empty():
		var back_btn := Button.new()
		back_btn.name = str(_mission_cfg.get("back_btn_name", "BackStageButton"))
		back_btn.text = str(_mission_cfg.get("back_btn_text", "◀ السابق"))
		back_btn.focus_mode = Control.FOCUS_NONE
		back_btn.pressed.connect(func() -> void: _go_scene(prev_scene))
		top_hbox.add_child(back_btn)

	var next_scene: String = str(_mission_cfg.get("next_scene", ""))
	if not next_scene.is_empty():
		var next_btn := Button.new()
		next_btn.name = str(_mission_cfg.get("next_btn_name", "NextStageButton"))
		next_btn.text = str(_mission_cfg.get("next_btn_text", "التالي ▶"))
		next_btn.focus_mode = Control.FOCUS_NONE
		next_btn.pressed.connect(func() -> void: _go_scene(next_scene))
		top_hbox.add_child(next_btn)
	FLOW.make_map_button(top_hbox)

	var hero_cell: Vector2i = _mission_cfg.get("hero_spawn_cell", Vector2i(4, 5)) as Vector2i
	_mount_shared_hud_systems(
		top_hbox,
		root,
		hero_cell,
		str(_mission_cfg.get("default_bg_id", "oracle_signal_sanctum")),
		str(_mission_cfg.get("protocol_faction", "oracle")),
		int(_mission_cfg.get("audio_track", 1)),
		bool(_mission_cfg.get("build_hero_toggle_btn", true)),
		false
	)

	if bool(_mission_cfg.get("mount_economy_base", true)):
		economy_base = ECONOMY_BASE_SCRIPT.new() as Node2D
		economy_base.name = "RTSEconomyBase"
		add_child(economy_base)
		economy_base.connect("status_message", _on_status_message)
		economy_base.call("mount", {
			"iso_map": iso_map,
			"economy": economy,
			"building_manager": building_manager,
			"buildings_layer": buildings_layer,
			"units_layer": units_layer,
			"hud_root": root,
			"top_hbox": top_hbox,
			"hq_node": hq_node,
			"start_credits": int(_mission_cfg.get("start_credits", 800)),
		})

	var obj_size: Vector2 = _mission_cfg.get("obj_panel_size", Vector2(290.0, 170.0)) as Vector2
	_obj_panel = PanelContainer.new()
	_obj_panel.name = "ObjectivesPanel"
	_obj_panel.visible = false
	_obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_obj_panel.offset_left = 10.0
	_obj_panel.offset_top = 48.0
	_obj_panel.offset_right = 10.0 + obj_size.x
	_obj_panel.offset_bottom = 48.0 + obj_size.y
	_obj_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_obj_panel)

	var obj_vbox := VBoxContainer.new()
	obj_vbox.add_theme_constant_override("separation", 3)
	_obj_panel.add_child(obj_vbox)

	var ot := Label.new()
	ot.text = str(_mission_cfg.get("objectives_header", "الأهداف (Tab للإخفاء)"))
	ot.add_theme_font_size_override("font_size", 11)
	ot.add_theme_color_override("font_color", title_color)
	obj_vbox.add_child(ot)

	var obj_count: int = int(_mission_cfg.get("objectives_count_override", objectives.size()))
	_obj_labels.clear()
	for _i: int in range(obj_count):
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 10)
		obj_vbox.add_child(lbl)
		_obj_labels.append(lbl)

	_mount_radar_widget(root, top_hbox, style)

	squad_bar = SQUAD_BAR_SCRIPT.new() as PanelContainer
	root.add_child(squad_bar)
	squad_bar.call("bind_selection_manager", selection_manager, -8.0)

	pause_menu = PAUSE_MENU_SCRIPT.new() as CanvasLayer
	add_child(pause_menu)
	pause_menu.call("mount", top_hbox, building_manager, str(_mission_cfg.get("pause_title", "")))

	mission_debrief = DEBRIEF_SCRIPT.new()
	mission_debrief.name = "RTSMissionDebrief"
	add_child(mission_debrief)
	mission_debrief.call("configure", str(_mission_cfg.get("stage_id", "")), units_layer, float(_mission_cfg.get("debrief_par_time", 320.0)))

	var bottom := PanelContainer.new()
	bottom.name = "MissionCommandDrawer"
	bottom.visible = false
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.offset_left = -320.0
	bottom.offset_top = -114.0
	bottom.offset_right = 320.0
	bottom.offset_bottom = -50.0
	bottom.add_theme_stylebox_override("panel", style)
	root.add_child(bottom)

	var toggle_cmd_btn := Button.new()
	toggle_cmd_btn.name = "ToggleCommandDrawerButton"
	toggle_cmd_btn.text = LANG.pick("🏗️ Build & Orders ▴", "🏗️ أوامر وبناء ▴")
	toggle_cmd_btn.focus_mode = Control.FOCUS_NONE
	toggle_cmd_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toggle_cmd_btn.offset_left = -245.0
	toggle_cmd_btn.offset_right = -88.0
	toggle_cmd_btn.offset_top = -38.0
	toggle_cmd_btn.offset_bottom = -8.0
	toggle_cmd_btn.add_theme_font_size_override("font_size", 11)
	toggle_cmd_btn.pressed.connect(func() -> void:
		bottom.visible = not bottom.visible
		toggle_cmd_btn.text = LANG.pick(
			"🏗️ Build & Orders ▾" if bottom.visible else "🏗️ Build & Orders ▴",
			"🏗️ أوامر وبناء ▾" if bottom.visible else "🏗️ أوامر وبناء ▴"
		)
	)
	root.add_child(toggle_cmd_btn)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 5)
	bottom.add_child(b_vbox)

	_status_label = Label.new()
	if data != null:
		_status_label.text = str(data.get("briefing_ar"))
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color("#FDE047"))
	b_vbox.add_child(_status_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	b_vbox.add_child(btn_row)

	var btn_pp := Button.new()
	btn_pp.text = LANG.pick("⚡ Power Plant (120 🔩)", "⚡ محطة طاقة (120 🔩)")
	btn_pp.focus_mode = Control.FOCUS_NONE
	btn_pp.pressed.connect(func() -> void: building_manager.call("start_placement", BLD_PP_RES))
	btn_row.add_child(btn_pp)

	var btn_uf := Button.new()
	btn_uf.text = LANG.pick("🏭 Unit Factory (180 🔩)", "🏭 مصنع وحدات (180 🔩)")
	btn_uf.focus_mode = Control.FOCUS_NONE
	btn_uf.pressed.connect(func() -> void: building_manager.call("start_placement", BLD_UF_RES))
	btn_row.add_child(btn_uf)

	var quick_res: Resource = _mission_cfg.get("quick_unit_res", UNIT_RECON_RES) as Resource
	var quick_sprite: String = str(_mission_cfg.get("quick_unit_sprite", SPRITE_RECON))
	var btn_quick := Button.new()
	btn_quick.text = str(_mission_cfg.get("quick_unit_btn_text", "🛸 إنتاج Recon (60 🔩)"))
	btn_quick.focus_mode = Control.FOCUS_NONE
	btn_quick.pressed.connect(func() -> void: building_manager.call("produce_unit", quick_res, quick_sprite))
	btn_row.add_child(btn_quick)

	var vic_half: Vector2 = _mission_cfg.get("victory_half_size", Vector2(290.0, 150.0)) as Vector2
	_victory_panel = PanelContainer.new()
	_victory_panel.name = str(_mission_cfg.get("victory_panel_name", "MissionVictoryPanel"))
	_victory_panel.visible = false
	_victory_panel.set_anchors_preset(Control.PRESET_CENTER)
	_victory_panel.offset_left = -vic_half.x
	_victory_panel.offset_top = -vic_half.y
	_victory_panel.offset_right = vic_half.x
	_victory_panel.offset_bottom = vic_half.y
	_victory_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_victory_panel)

	var v_box := VBoxContainer.new()
	v_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v_box.add_theme_constant_override("separation", 10)
	_victory_panel.add_child(v_box)

	var vic_icon_path: String = str(_mission_cfg.get("victory_icon_path", ""))
	if not vic_icon_path.is_empty() and ResourceLoader.exists(vic_icon_path):
		var icon_rect := TextureRect.new()
		icon_rect.texture = load(vic_icon_path) as Texture2D
		icon_rect.custom_minimum_size = Vector2(56.0, 56.0)
		icon_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v_box.add_child(icon_rect)

	var vt := Label.new()
	vt.text = str(_mission_cfg.get("victory_title", "✅ MISSION COMPLETE"))
	vt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vt.add_theme_font_size_override("font_size", 18)
	vt.add_theme_color_override("font_color", Color("#00FFA3"))
	v_box.add_child(vt)

	var vd := Label.new()
	vd.text = str(_mission_cfg.get("victory_desc", ""))
	vd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vd.add_theme_font_size_override("font_size", 13)
	v_box.add_child(vd)

	if not next_scene.is_empty():
		var next_vic_btn := Button.new()
		next_vic_btn.name = str(_mission_cfg.get("victory_next_btn_name", "VictoryNextButton"))
		next_vic_btn.text = str(_mission_cfg.get("victory_next_btn_text", "▶ المرحلة التالية"))
		next_vic_btn.focus_mode = Control.FOCUS_NONE
		next_vic_btn.custom_minimum_size = Vector2(float(_mission_cfg.get("victory_btn_width", 360.0)), 38.0)
		next_vic_btn.pressed.connect(func() -> void: _go_scene(next_scene))
		v_box.add_child(next_vic_btn)

	CLASSIC_FRAME.style_hud_buttons(root, _mission_cfg.get("panel_border_color", Color("#C8A45D")) as Color)


# === الأهداف وإكمال المرحلة ===

func _mark_objective(key: String) -> void:
	for i: int in range(objectives.size()):
		if str(objectives[i].get("key", "")) == key and not bool(objectives[i].get("done", false)):
			objectives[i]["done"] = true
			objective_completed.emit(i + 1)
			return


func _mark_objective_label(key: String, new_label: String) -> void:
	for i: int in range(objectives.size()):
		if str(objectives[i].get("key", "")) == key and not bool(objectives[i].get("done", false)):
			objectives[i]["label"] = new_label
			return


func _all_objectives_done() -> bool:
	for o: Dictionary in objectives:
		if not bool(o.get("done", false)):
			return false
	return true


func _complete_mission(stage_id: String, unlock_factions: Array[String], status_msg: String = "", play_voice: bool = true) -> void:
	is_mission_complete = true
	if play_voice:
		_play_voice(VOICE_COMPLETE_PATH)
	if mission_debrief != null:
		mission_debrief.call("attach_to_victory_panel", _victory_panel)
	if _victory_panel != null:
		_victory_panel.visible = true
	var cs: Node = null
	if is_inside_tree() and get_tree() != null and get_tree().root != null:
		cs = get_tree().root.get_node_or_null("CampaignState")
	if cs != null:
		if cs.has_method("unlock_faction"):
			for f_id: String in unlock_factions:
				cs.call("unlock_faction", f_id)
		if cs.has_method("complete_stage"):
			cs.call("complete_stage", stage_id)
	if not status_msg.is_empty():
		_on_status_message(status_msg)
	mission_completed.emit()


func _go_scene(path: String) -> void:
	var tree: SceneTree = get_tree()
	if tree != null and ResourceLoader.exists(path):
		tree.change_scene_to_file(path)


func _on_building_placed(building: Node2D, building_id: String, _cell: Vector2i) -> void:
	if economy_base != null:
		economy_base.call("register_placed_building", building, building_id)


func _refresh_objectives_ui() -> void:
	for i: int in range(mini(_obj_labels.size(), objectives.size())):
		var done: bool = bool(objectives[i].get("done", false))
		_obj_labels[i].text = "%s %s" % ["✅" if done else "⬜", str(objectives[i].get("label", ""))]
		_obj_labels[i].add_theme_color_override("font_color", Color("#00FFA3") if done else Color("#F8FAFC"))


func _on_resources_changed(e_used: int, e_cap: int, alloys_val: int, data_val: int, core_val: int) -> void:
	if _res_label != null:
		_res_label.text = "⚡ ENERGY: %d / %d   |   🔩 ALLOYS: %d   |   💾 DATA: %d   |   💠 CORE: %d" % [e_used, e_cap, alloys_val, data_val, core_val]


func _on_status_message(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg
