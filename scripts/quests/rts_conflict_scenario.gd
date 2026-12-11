class_name RTSConflictScenario
extends Node2D

## مشغّل المسرح الخماسي الذكي (76x76 Pentagon Grand Theater):
## - يستضيف الفصائل الخمسة معًا (DEUS, ARES, GAIA, ORACLE, PROMETHEUS) على 5 هضاب سيادية 16x13.
## - بناء كامل لمنشآت الفصيل الـ 8 للاعب + قائمة النقر المزدوج (RTSBuildingContextMenu) + بناء ذكي للذكاء الاصطناعي.
## - دبلوماسية حية وأزمات متغيرة بين الفصائل الـ 5 (RTSTheaterDiplomacy & RTSMultiFactionDirector).
## - 4 مسارات نصر غير عنيفة (هيمنة التزامن / نواة Prime Nexus / التحالف الأعظم / التفوق العلمي والاقتصادي).

signal scenario_won(scenario_id: String, arena_id: String, player_faction: String, rival_faction: String)
signal factions_changed(player_faction: String, rival_faction: String)
signal arena_switched(arena_id: String)

const REGISTRY := preload("res://scripts/core/rts_conflict_registry.gd")
const FACTION_CATALOG := preload("res://scripts/core/rts_faction_catalog.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")
const THEATER_DIPLO_SCRIPT := preload("res://scripts/core/rts_theater_diplomacy.gd")
const SCENARIO_MAP_SCRIPT := preload("res://scripts/managers/rts_scenario_iso_map.gd")
const MECHANICS_SCRIPT := preload("res://scripts/quests/rts_arena_mechanics.gd")
const RTS_CAMERA_SCRIPT := preload("res://scripts/managers/rts_camera.gd")
const SELECTION_MGR_SCRIPT := preload("res://scripts/managers/rts_selection_manager.gd")
const ECONOMY_SCRIPT := preload("res://scripts/economy/rts_economy_manager.gd")
const BUILDING_MGR_SCRIPT := preload("res://scripts/managers/rts_building_manager.gd")
const CONTEXT_MENU_SCRIPT := preload("res://ui/hud/rts_building_context_menu.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")
const HERO_BRIDGE_SCRIPT := preload("res://scripts/managers/rts_hero_stage_bridge.gd")
const REACTIVE_BG_SCRIPT := preload("res://scripts/managers/rts_reactive_backdrop.gd")
const AUDIO_DECK_SCRIPT := preload("res://scripts/managers/rts_audio_deck.gd")
const PROTOCOL_SCRIPT := preload("res://scripts/managers/rts_faction_protocol.gd")
const OFFSCREEN_SCRIPT := preload("res://scripts/managers/rts_offscreen_indicators.gd")
const PAUSE_MENU_SCRIPT := preload("res://ui/hud/rts_pause_menu.gd")
const SQUAD_BAR_SCRIPT := preload("res://ui/hud/rts_squad_command_bar.gd")
const RADAR_SCRIPT := preload("res://scripts/managers/rts_radar_system.gd")
const DEBRIEF_SCRIPT := preload("res://ui/hud/rts_mission_debrief.gd")
const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const PROGRESSION := preload("res://ui/hud/deus_progression_panel.gd")
const COMMANDER_AI_SCRIPT := preload("res://scripts/ai/rts_commander_ai.gd")
const MULTI_DIRECTOR_SCRIPT := preload("res://scripts/ai/rts_multi_faction_director.gd")
const CYBER_WARFARE_SCRIPT := preload("res://scripts/managers/rts_cyber_warfare.gd")
const CLASSIC_FRAME := preload("res://ui/hud/rts_classic_hud_frame.gd")
const MAINT_DRONE_SCRIPT := preload("res://scripts/units/rts_maintenance_drone.gd")
const MEDEVAC_HELI_SCRIPT := preload("res://scripts/units/rts_medevac_helicopter.gd")

const CONSTRUCTIBLE_KEYS: Array[String] = [
	"power_plant",
	"unit_factory",
	"mining_cave",
	"research_center",
	"diplomatic_tower",
	"bank",
	"financial_market",
]

const BUILDING_LABELS_AR: Dictionary = {
	"power_plant": "⚡ محطة الطاقة",
	"unit_factory": "⚔️ مصنع الوحدات",
	"mining_cave": "⛏️ كهف التعدين",
	"research_center": "🔬 مركز الأبحاث",
	"diplomatic_tower": "🏛️ برج الخارجية",
	"bank": "🏦 البنك المركزي",
	"financial_market": "📈 السوق المالي",
}

@export var default_scenario_id: String = "prophecy_vs_forest"
@export var default_arena_index: int = 0

var active_scenario_id: String = "prophecy_vs_forest"
var active_arena_index: int = 0
var player_faction_id: String = "gaia"
var rival_faction_id: String = "oracle"

var iso_map: Node2D = null
var rts_camera: Camera2D = null
var economy: Node = null
var buildings_layer: Node2D = null
var units_layer: Node2D = null
var selection_manager: Node2D = null
var building_manager: Node2D = null
var building_context_menu: Control = null
var theater_diplomacy: Node = null
var multi_faction_director: Node = null
var arena_mechanics: Node2D = null
var hero_bridge: Node = null
var reactive_bg: CanvasLayer = null
var audio_deck: Node = null
var faction_protocol: Node2D = null
var offscreen_indicators: Control = null
var pause_menu: CanvasLayer = null
var squad_bar: PanelContainer = null
var radar_widget: Control = null
var mission_debrief: Node = null
var commander_ai: Node = null
var cyber_warfare: Node2D = null

var _player_hq: Node2D = null
var _rival_hq: Node2D = null
var _ai_hq_nodes: Dictionary = {} # fid -> Node2D
var _ai_sector_map: Dictionary = {} # fid -> sector Dictionary
var _player_built_keys: Dictionary = {} # bkey -> true
var _objective_nodes: Array[Dictionary] = [] # {cell, world, progress, captured}
var _objective_visuals: Node2D = null
var _rival_protocol_timer: float = 18.0
var _alloy_tick_timer: float = 1.0
var _objectives_tick_timer: float = 0.0
var _ui_refresh_timer: float = 0.0
var _match_won: bool = false
var _is_rebuilding: bool = false
var _active_flashpoint: Dictionary = {}

# HUD
var _hud_layer: CanvasLayer = null
var _hud_root: Control = null
var _top_hbox: HBoxContainer = null
var _title_lbl: Label = null
var _res_lbl: Label = null
var _arena_btns: Array[Button] = []
var _player_opt: OptionButton = null
var _rival_opt: OptionButton = null
var _mech_status_lbl: Label = null
var _objectives_lbl: Label = null
var _rival_hq_lbl: Label = null
var _status_lbl: Label = null
var _selection_lbl: Label = null
var _produce_btns: Array[Button] = []
var _build_dock_panel: PanelContainer = null
var _build_dock_grid: HFlowContainer = null
var _build_dock_toggle: Button = null
var _bottom_build_btn: Button = null
var _build_dock_dirty: bool = true
var _pentagon_panel: PanelContainer = null
var _pentagon_toggle: Button = null
var _bottom_pentagon_btn: Button = null
var _prod_toggle_btn: Button = null
var _controls_toggle_btn: Button = null
var _info_toggle_btn: Button = null
var _controls_drawer: PanelContainer = null
var _info_bar: PanelContainer = null
var _bot_bar: PanelContainer = null
var _placement_banner: PanelContainer = null
var _placement_banner_lbl: Label = null
var _is_placing_building: bool = false
var _toast_timer: float = 0.0
var _diplo_rows_box: VBoxContainer = null
var _victory_paths_lbl: Label = null
var _flashpoint_box: PanelContainer = null
var _flashpoint_lbl: Label = null
var _victory_panel: PanelContainer = null
var _victory_desc_lbl: Label = null
var _next_arena_btn: Button = null


class FactionHQNode:
	extends Node2D

	signal sync_changed(hq: Node2D, cur_sync: float, max_s: float)
	signal hq_standby_reached(hq: Node2D)

	var faction_id: String = "deus"
	var visual_faction_id: String = "deus"
	var display_name_ar: String = "المقر"
	var accent_color: Color = Color("#00D4FF")
	var sprite_path: String = ""
	var sprite_tint: Color = Color.WHITE
	var max_sync: float = 420.0
	var sync_level: float = 420.0
	var sprite_scale_base: float = 0.22
	var is_in_standby: bool = false
	var _sprite: Sprite2D = null
	var _hit_flash: float = 0.0

	func _ready() -> void:
		add_to_group("faction_" + faction_id)
		add_to_group("rts_buildings")
		if not sprite_path.is_empty() and ResourceLoader.exists(sprite_path):
			var tex: Texture2D = load(sprite_path) as Texture2D
			if tex != null:
				_sprite = Sprite2D.new()
				_sprite.texture = tex
				_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				_sprite.position = Vector2(0.0, -30.0)
				_sprite.modulate = sprite_tint
				var role: String = "building_hq" if max_sync > 300.0 else "building_standard"
				var norm_s: float = DEPTH_PERSP.compute_role_scale(tex, role)
				DEPTH_PERSP.apply_to_visual_in_stage(_sprite, norm_s, global_position.y, self)
				add_child(_sprite)
		queue_redraw()

	func _process(delta: float) -> void:
		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta)
			if _sprite != null:
				_sprite.modulate = Color(1.0, 0.45, 0.45) if _hit_flash > 0.0 else (Color(0.55, 0.62, 0.72, 0.72) if is_in_standby else sprite_tint)

	func get_building_id() -> String:
		return "%s_hq" % faction_id

	func get_display_name_ar() -> String:
		return display_name_ar

	func apply_sync_disruption(amount: float) -> void:
		if is_in_standby or amount <= 0.0:
			return
		sync_level = maxf(0.0, sync_level - amount)
		_hit_flash = 0.18
		sync_changed.emit(self, sync_level, max_sync)
		if sync_level <= 0.0:
			is_in_standby = true
			hq_standby_reached.emit(self)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0.0, 12.0), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 48.0, 0.0, TAU, 36, Color(accent_color.r, accent_color.g, accent_color.b, 0.68), 2.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if _sprite == null:
			draw_rect(Rect2(-24.0, -34.0, 48.0, 34.0), accent_color.darkened(0.35), true)
			draw_rect(Rect2(-24.0, -34.0, 48.0, 34.0), accent_color, false, 2.0)
		var bar_w: float = 68.0
		var bar_y: float = -66.0
		var ratio: float = clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w, 6.0), Color(0.04, 0.08, 0.16, 0.90), true)
		var col: Color = Color("#F59E0B") if is_in_standby else accent_color
		draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * ratio, 6.0), col, true)


class ObjectiveNodesDrawer:
	extends Node2D

	var nodes_ref: Array[Dictionary] = []
	var player_col: Color = Color("#00FFA3")
	var phase: float = 0.0

	func _process(delta: float) -> void:
		phase = fmod(phase + delta * 3.0, TAU)
		queue_redraw()

	func _draw() -> void:
		for item: Dictionary in nodes_ref:
			var wp: Vector2 = item.get("world", Vector2.ZERO) as Vector2
			var prog: float = float(item.get("progress", 0.0))
			var cap: bool = bool(item.get("captured", false))
			var col: Color = player_col if cap else Color("#FBBF24")
			draw_set_transform(wp, 0.0, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 54.0, Color(col.r, col.g, col.b, 0.14 if not cap else 0.24))
			draw_arc(Vector2.ZERO, 56.0, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.55), 2.2)
			draw_arc(Vector2.ZERO, 42.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(prog, 0.0, 1.0), 32, col, 3.6)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var bob: float = sin(phase) * 3.0
			draw_circle(wp + Vector2(0.0, -22.0 + bob), 7.5, col)
			draw_circle(wp + Vector2(0.0, -22.0 + bob), 3.2, Color.WHITE)


func _ready() -> void:
	_resolve_initial_selection()
	_setup_core_systems()
	_build_hud()
	_rebuild_match()


func _resolve_initial_selection() -> void:
	var sc_id: String = REGISTRY.selected_scenario_id if REGISTRY.has_pending_launch else default_scenario_id
	var sc: Dictionary = REGISTRY.get_scenario(sc_id)
	active_scenario_id = str(sc.get("id", default_scenario_id))

	if REGISTRY.has_pending_launch:
		active_arena_index = REGISTRY.selected_arena_index
		var cfg: Dictionary = REGISTRY.configure_match(
			active_scenario_id,
			active_arena_index,
			REGISTRY.selected_player_faction,
			REGISTRY.selected_rival_faction
		)
		player_faction_id = str(cfg["player_faction"])
		rival_faction_id = str(cfg["rival_faction"])
		REGISTRY.has_pending_launch = false
	else:
		active_arena_index = default_arena_index
		var cfg_def: Dictionary = REGISTRY.configure_match(
			active_scenario_id,
			active_arena_index,
			str(sc.get("default_player", "gaia")),
			str(sc.get("default_rival", "oracle"))
		)
		player_faction_id = str(cfg_def["player_faction"])
		rival_faction_id = str(cfg_def["rival_faction"])
		REGISTRY.has_pending_launch = false


func _setup_core_systems() -> void:
	reactive_bg = REACTIVE_BG_SCRIPT.new() as CanvasLayer
	reactive_bg.name = "RTSReactiveBackdrop"
	add_child(reactive_bg)

	theater_diplomacy = THEATER_DIPLO_SCRIPT.new()
	theater_diplomacy.name = "RTSTheaterDiplomacy"
	theater_diplomacy.connect("relation_changed", _on_diplomacy_changed)
	add_child(theater_diplomacy)

	iso_map = SCENARIO_MAP_SCRIPT.new() as Node2D
	iso_map.name = "RTSScenarioIsoMap"
	iso_map.set("defer_initial_build", true)
	add_child(iso_map)

	economy = ECONOMY_SCRIPT.new()
	economy.name = "RTSEconomyManager"
	add_child(economy)
	economy.connect("resources_changed", _on_resources_changed)

	buildings_layer = Node2D.new()
	buildings_layer.name = "BuildingsLayer"
	buildings_layer.y_sort_enabled = true
	add_child(buildings_layer)

	_objective_visuals = ObjectiveNodesDrawer.new()
	_objective_visuals.name = "ObjectiveNodesDrawer"
	_objective_visuals.z_index = 3
	add_child(_objective_visuals)

	units_layer = Node2D.new()
	units_layer.name = "UnitsLayer"
	units_layer.y_sort_enabled = true
	add_child(units_layer)

	building_manager = BUILDING_MGR_SCRIPT.new() as Node2D
	building_manager.name = "RTSBuildingManager"
	building_manager.set("iso_map", iso_map)
	building_manager.set("economy", economy)
	building_manager.set("buildings_layer", buildings_layer)
	building_manager.set("units_layer", units_layer)
	building_manager.connect("building_placed", _on_player_building_placed)
	building_manager.connect("placement_mode_changed", _on_placement_mode_changed)
	building_manager.connect("status_message", _on_mechanic_alert)
	add_child(building_manager)

	arena_mechanics = MECHANICS_SCRIPT.new() as Node2D
	arena_mechanics.name = "RTSArenaMechanics"
	arena_mechanics.connect("mechanic_alert", _on_mechanic_alert)
	add_child(arena_mechanics)

	selection_manager = SELECTION_MGR_SCRIPT.new() as Node2D
	selection_manager.name = "RTSSelectionManager"
	selection_manager.set("iso_map", iso_map)
	selection_manager.set("units_container", units_layer)
	selection_manager.connect("selection_updated", _on_selection_updated)
	add_child(selection_manager)

	rts_camera = RTS_CAMERA_SCRIPT.new() as Camera2D
	rts_camera.name = "RTSCamera"
	add_child(rts_camera)

	hero_bridge = HERO_BRIDGE_SCRIPT.new()
	hero_bridge.name = "RTSHeroStageBridge"
	add_child(hero_bridge)

	audio_deck = AUDIO_DECK_SCRIPT.new()
	audio_deck.name = "RTSAudioDeck"
	add_child(audio_deck)

	faction_protocol = PROTOCOL_SCRIPT.new() as Node2D
	faction_protocol.name = "RTSFactionProtocol"
	add_child(faction_protocol)

	commander_ai = COMMANDER_AI_SCRIPT.new()
	commander_ai.name = "RTSCommanderAI"
	commander_ai.connect("tactical_alert", _on_mechanic_alert)
	add_child(commander_ai)

	multi_faction_director = MULTI_DIRECTOR_SCRIPT.new()
	multi_faction_director.name = "RTSMultiFactionDirector"
	multi_faction_director.connect("facility_constructed", _on_ai_facility_constructed)
	multi_faction_director.connect("flashpoint_triggered", _on_flashpoint_triggered)
	add_child(multi_faction_director)

	cyber_warfare = CYBER_WARFARE_SCRIPT.new() as Node2D
	cyber_warfare.name = "RTSCyberWarfare"
	cyber_warfare.connect("status_message", _on_mechanic_alert)
	add_child(cyber_warfare)


func _exit_tree() -> void:
	if audio_deck != null and is_instance_valid(audio_deck) and audio_deck.has_method("_exit_tree"):
		audio_deck._exit_tree()


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "ScenarioHudLayer"
	_hud_layer.layer = 15
	add_child(_hud_layer)

	_hud_root = Control.new()
	_hud_root.name = "HUDRoot"
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_hud_root)
	CLASSIC_FRAME.mount_outer_frame(_hud_root, Color("#C8A45D"))

	var bar_style := CLASSIC_FRAME.make_classic_panel_style(Color("#C8A45D"), 0.92, false)

	# قائمة النقر المزدوج الديناميكية للمنشآت (معمّمة للفصائل الخمسة)
	building_context_menu = CONTEXT_MENU_SCRIPT.new() as Control
	building_context_menu.name = "RTSBuildingContextMenu"
	building_context_menu.connect("produce_unit_requested", _on_context_produce_unit_requested)
	building_context_menu.connect("open_diplomacy_requested", func() -> void:
		if _pentagon_panel != null:
			_pentagon_panel.visible = true
			_refresh_pentagon_panel()
	)
	_hud_root.add_child(building_context_menu)

	# الشريط العلوي
	var top_bar := PanelContainer.new()
	top_bar.name = "TopScenarioBar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 10.0
	top_bar.offset_top = 8.0
	top_bar.offset_right = -10.0
	top_bar.offset_bottom = 54.0
	top_bar.add_theme_stylebox_override("panel", bar_style)
	_hud_root.add_child(top_bar)

	_top_hbox = HBoxContainer.new()
	_top_hbox.add_theme_constant_override("separation", 5)
	top_bar.add_child(_top_hbox)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.custom_minimum_size = Vector2(120.0, 0.0)
	_title_lbl.clip_text = true
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	DeusUiKit.style_label(_title_lbl, 11, DeusUiKit.C_ACCENT)
	_top_hbox.add_child(_title_lbl)

	_res_lbl = Label.new()
	DeusUiKit.style_label(_res_lbl, 11, DeusUiKit.C_TEXT, false)
	_top_hbox.add_child(_res_lbl)

	# درج تبديل الساحة والفصائل المنسدل (مطوي افتراضيًا)
	var controls_drawer := PanelContainer.new()
	controls_drawer.name = "ScenarioControlsDrawer"
	controls_drawer.visible = false
	controls_drawer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	controls_drawer.offset_left = 10.0
	controls_drawer.offset_top = 56.0
	controls_drawer.offset_right = 760.0
	controls_drawer.offset_bottom = 102.0
	controls_drawer.add_theme_stylebox_override("panel", bar_style)
	_hud_root.add_child(controls_drawer)

	var ctrl_h := HBoxContainer.new()
	ctrl_h.add_theme_constant_override("separation", 6)
	controls_drawer.add_child(ctrl_h)

	for idx: int in range(2):
		var a_btn := Button.new()
		a_btn.name = "ArenaBtn_%d" % idx
		a_btn.text = "الساحة %d" % (idx + 1)
		a_btn.focus_mode = Control.FOCUS_NONE
		DeusUiKit.style_button(a_btn, 11)
		a_btn.pressed.connect(func() -> void: switch_arena(idx))
		ctrl_h.add_child(a_btn)
		_arena_btns.append(a_btn)

	_player_opt = OptionButton.new()
	_player_opt.name = "PlayerFactionOption"
	_player_opt.focus_mode = Control.FOCUS_NONE
	_player_opt.custom_minimum_size = Vector2(118.0, 28.0)
	ctrl_h.add_child(_player_opt)

	var swap_btn := Button.new()
	swap_btn.name = "SwapFactionsButton"
	swap_btn.text = "⇄"
	swap_btn.tooltip_text = "عكس الفصيلين"
	swap_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(swap_btn, 12)
	swap_btn.pressed.connect(swap_factions)
	ctrl_h.add_child(swap_btn)

	_rival_opt = OptionButton.new()
	_rival_opt.name = "RivalFactionOption"
	_rival_opt.focus_mode = Control.FOCUS_NONE
	_rival_opt.custom_minimum_size = Vector2(118.0, 28.0)
	ctrl_h.add_child(_rival_opt)

	_populate_faction_options()
	_player_opt.item_selected.connect(_on_player_faction_selected)
	_rival_opt.item_selected.connect(_on_rival_faction_selected)

	var rotate_btn := Button.new()
	rotate_btn.name = "RotatePairButton"
	rotate_btn.text = "🎲 زوج"
	rotate_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(rotate_btn, 11)
	rotate_btn.pressed.connect(rotate_factions)
	ctrl_h.add_child(rotate_btn)

	var hub_btn := Button.new()
	hub_btn.name = "ConflictHubButton"
	hub_btn.text = "⚔️ السيناريوهات"
	hub_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(hub_btn, 11)
	hub_btn.pressed.connect(func() -> void: FLOW.open_conflict_hub(get_tree()))
	ctrl_h.add_child(hub_btn)

	_controls_drawer = controls_drawer

	var ctrl_toggle_btn := Button.new()
	ctrl_toggle_btn.name = "ToggleScenarioControlsButton"
	ctrl_toggle_btn.text = "⚙️ الفصائل ▾"
	ctrl_toggle_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(ctrl_toggle_btn, 11)
	_top_hbox.add_child(ctrl_toggle_btn)
	_controls_toggle_btn = ctrl_toggle_btn

	_build_dock_toggle = Button.new()
	_build_dock_toggle.name = "ToggleBuildDockButton"
	_build_dock_toggle.text = "🏗️ بناء [B] ▾"
	_build_dock_toggle.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(_build_dock_toggle, 11)
	_top_hbox.add_child(_build_dock_toggle)

	_pentagon_toggle = Button.new()
	_pentagon_toggle.name = "TogglePentagonMatrixButton"
	_pentagon_toggle.text = "🌐 الـ 5 [V] ▾"
	_pentagon_toggle.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(_pentagon_toggle, 11)
	_top_hbox.add_child(_pentagon_toggle)

	var info_toggle_btn := Button.new()
	info_toggle_btn.name = "ToggleArenaInfoButton"
	info_toggle_btn.text = "ℹ️ الساحة ▾"
	info_toggle_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(info_toggle_btn, 11)
	_top_hbox.add_child(info_toggle_btn)
	_info_toggle_btn = info_toggle_btn

	hero_bridge.build_toggle_button(_top_hbox)
	FLOW.make_map_button(_top_hbox)
	if faction_protocol != null:
		faction_protocol.call("mount_ui", _top_hbox, _hud_root)
	audio_deck.mount_ui(_top_hbox, _hud_root)

	offscreen_indicators = OFFSCREEN_SCRIPT.new() as Control
	offscreen_indicators.name = "RTSOffscreenIndicators"
	_hud_root.add_child(offscreen_indicators)

	radar_widget = RADAR_SCRIPT.mount_collapsible_radar(_hud_root, _top_hbox, iso_map, units_layer, buildings_layer, rts_camera, selection_manager, null, "top_right", 58.0, false)

	squad_bar = SQUAD_BAR_SCRIPT.new() as PanelContainer
	_hud_root.add_child(squad_bar)
	squad_bar.call("bind_selection_manager", selection_manager, -8.0)

	pause_menu = PAUSE_MENU_SCRIPT.new() as CanvasLayer
	add_child(pause_menu)
	pause_menu.call("mount", _top_hbox, null, "المسرح الخماسي")

	mission_debrief = DEBRIEF_SCRIPT.new()
	mission_debrief.name = "RTSMissionDebrief"
	add_child(mission_debrief)

	# لوحة الإنشاءات والمنشآت الـ 7 القابلة للبناء (تبدأ مطوية)
	_build_dock_panel = PanelContainer.new()
	_build_dock_panel.name = "TheaterBuildDockPanel"
	_build_dock_panel.visible = false
	_build_dock_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_dock_panel.offset_left = -395.0
	_build_dock_panel.offset_right = 395.0
	_build_dock_panel.offset_top = -184.0
	_build_dock_panel.offset_bottom = -46.0
	_build_dock_panel.add_theme_stylebox_override("panel", bar_style)
	_hud_root.add_child(_build_dock_panel)

	var bd_v := VBoxContainer.new()
	bd_v.add_theme_constant_override("separation", 6)
	_build_dock_panel.add_child(bd_v)

	var bd_hdr_row := HBoxContainer.new()
	bd_hdr_row.add_theme_constant_override("separation", 8)
	bd_v.add_child(bd_hdr_row)

	var bd_hdr := Label.new()
	bd_hdr.text = "🏗️ إنشاء منشآت الفصيل (7 منشآت) — اختر منشأة ثم انقر على هضبتك للبناء"
	bd_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(bd_hdr, 11, DeusUiKit.C_OK)
	bd_hdr_row.add_child(bd_hdr)

	var bd_close := Button.new()
	bd_close.text = "✕"
	bd_close.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(bd_close, 11)
	bd_close.pressed.connect(func() -> void: _set_build_dock_visible(false))
	bd_hdr_row.add_child(bd_close)

	_build_dock_grid = HFlowContainer.new()
	_build_dock_grid.add_theme_constant_override("h_separation", 6)
	_build_dock_grid.add_theme_constant_override("v_separation", 6)
	bd_v.add_child(_build_dock_grid)

	# لوحة المسرح الخماسي والدبلوماسية ومسارات النصر الـ 4 (تبدأ مطوية)
	_pentagon_panel = PanelContainer.new()
	_pentagon_panel.name = "PentagonDiplomacyPanel"
	_pentagon_panel.visible = false
	_pentagon_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pentagon_panel.offset_left = -330.0
	_pentagon_panel.offset_right = 330.0
	_pentagon_panel.offset_top = -180.0
	_pentagon_panel.offset_bottom = 175.0
	_pentagon_panel.add_theme_stylebox_override("panel", bar_style)
	_hud_root.add_child(_pentagon_panel)

	var pent_v := VBoxContainer.new()
	pent_v.add_theme_constant_override("separation", 6)
	_pentagon_panel.add_child(pent_v)

	var pent_hdr_row := HBoxContainer.new()
	pent_v.add_child(pent_hdr_row)
	var pent_ttl := Label.new()
	pent_ttl.text = "🌐 مجلس الفصائل الخمسة ومسارات النصر الأربعة (المسرح الخماسي 76×76)"
	pent_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(pent_ttl, 13, DeusUiKit.C_ACCENT)
	pent_hdr_row.add_child(pent_ttl)
	var pent_close := Button.new()
	pent_close.text = "✕"
	pent_close.focus_mode = Control.FOCUS_NONE
	pent_close.pressed.connect(func() -> void: _set_pentagon_panel_visible(false))
	pent_hdr_row.add_child(pent_close)

	_diplo_rows_box = VBoxContainer.new()
	_diplo_rows_box.add_theme_constant_override("separation", 4)
	pent_v.add_child(_diplo_rows_box)

	pent_v.add_child(HSeparator.new())
	_victory_paths_lbl = Label.new()
	_victory_paths_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(_victory_paths_lbl, 11, DeusUiKit.C_WARN)
	pent_v.add_child(_victory_paths_lbl)

	# لوحة مبادرات الفصائل الحية (Flashpoint) — مطوية افتراضيًا وتفتح عند وصول عرض دبلوماسي
	_flashpoint_box = PanelContainer.new()
	_flashpoint_box.name = "FlashpointBannerPanel"
	_flashpoint_box.visible = false
	_flashpoint_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_flashpoint_box.offset_left = 10.0
	_flashpoint_box.offset_top = 108.0
	_flashpoint_box.offset_right = 470.0
	_flashpoint_box.offset_bottom = 186.0
	_flashpoint_box.add_theme_stylebox_override("panel", CLASSIC_FRAME.make_classic_panel_style(Color("#38BDF8"), 0.94, false))
	_hud_root.add_child(_flashpoint_box)

	var fp_v := VBoxContainer.new()
	fp_v.add_theme_constant_override("separation", 4)
	_flashpoint_box.add_child(fp_v)
	_flashpoint_lbl = Label.new()
	_flashpoint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DeusUiKit.style_label(_flashpoint_lbl, 11, DeusUiKit.C_TEXT)
	fp_v.add_child(_flashpoint_lbl)
	var fp_h := HBoxContainer.new()
	fp_h.add_theme_constant_override("separation", 8)
	fp_v.add_child(fp_h)
	var fp_acc := Button.new()
	fp_acc.text = "🤝 قبول المبادرة"
	fp_acc.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(fp_acc, 10)
	fp_acc.pressed.connect(_on_flashpoint_accepted)
	fp_h.add_child(fp_acc)
	var fp_dec := Button.new()
	fp_dec.text = "تجاهل"
	fp_dec.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(fp_dec, 10)
	fp_dec.pressed.connect(func() -> void: _flashpoint_box.visible = false)
	fp_h.add_child(fp_dec)

	# شريط معلومات الساحة (مطوي افتراضيًا)
	var info_bar := PanelContainer.new()
	info_bar.name = "ArenaInfoBar"
	info_bar.visible = false
	info_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	info_bar.offset_left = 10.0
	info_bar.offset_top = 56.0
	info_bar.offset_right = -10.0
	info_bar.offset_bottom = 92.0
	info_bar.add_theme_stylebox_override("panel", bar_style)
	_hud_root.add_child(info_bar)
	_info_bar = info_bar

	ctrl_toggle_btn.pressed.connect(func() -> void:
		var next_v: bool = not controls_drawer.visible
		controls_drawer.visible = next_v
		if next_v:
			info_bar.visible = false
			_set_build_dock_visible(false)
			if _info_toggle_btn != null:
				_info_toggle_btn.text = "ℹ️ الساحة ▾"
		ctrl_toggle_btn.text = "⚙️ الفصائل ▴" if next_v else "⚙️ الفصائل ▾"
	)
	_build_dock_toggle.pressed.connect(_toggle_build_dock)
	_pentagon_toggle.pressed.connect(_toggle_pentagon_panel)
	info_toggle_btn.pressed.connect(func() -> void:
		var next_v: bool = not info_bar.visible
		info_bar.visible = next_v
		if next_v:
			controls_drawer.visible = false
			_set_build_dock_visible(false)
			ctrl_toggle_btn.text = "⚙️ الفصائل ▾"
		info_toggle_btn.text = "ℹ️ الساحة ▴" if next_v else "ℹ️ الساحة ▾"
	)

	var info_h := HBoxContainer.new()
	info_h.add_theme_constant_override("separation", 14)
	info_bar.add_child(info_h)

	_mech_status_lbl = Label.new()
	_mech_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(_mech_status_lbl, 12, DeusUiKit.C_OK)
	info_h.add_child(_mech_status_lbl)

	_objectives_lbl = Label.new()
	DeusUiKit.style_label(_objectives_lbl, 12, DeusUiKit.C_WARN)
	info_h.add_child(_objectives_lbl)

	_rival_hq_lbl = Label.new()
	DeusUiKit.style_label(_rival_hq_lbl, 12, DeusUiKit.C_DANGER)
	info_h.add_child(_rival_hq_lbl)

	# شريط التنبيهات وتلميح البناء الفوري (مطوي افتراضيًا)
	_placement_banner = PanelContainer.new()
	_placement_banner.name = "PlacementHintBanner"
	_placement_banner.visible = false
	_placement_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placement_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_placement_banner.offset_left = -380.0
	_placement_banner.offset_right = 380.0
	_placement_banner.offset_top = -88.0
	_placement_banner.offset_bottom = -46.0
	_placement_banner.add_theme_stylebox_override("panel", CLASSIC_FRAME.make_classic_panel_style(Color("#C8A45D"), 0.94, false))
	_hud_root.add_child(_placement_banner)

	_placement_banner_lbl = Label.new()
	_placement_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placement_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_placement_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeusUiKit.style_label(_placement_banner_lbl, 11, DeusUiKit.C_ACCENT)
	_placement_banner.add_child(_placement_banner_lbl)

	# الشريط السفلي (مطوي افتراضيًا)
	var bot_bar := PanelContainer.new()
	bot_bar.name = "BottomCommandBar"
	bot_bar.visible = false
	bot_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bot_bar.offset_left = -360.0
	bot_bar.offset_top = -124.0
	bot_bar.offset_right = 360.0
	bot_bar.offset_bottom = -52.0
	bot_bar.add_theme_stylebox_override("panel", bar_style)
	_hud_root.add_child(bot_bar)
	_bot_bar = bot_bar

	var bot_toggles := HBoxContainer.new()
	bot_toggles.name = "BottomActionToggles"
	bot_toggles.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_toggles.add_theme_constant_override("separation", 8)
	bot_toggles.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bot_toggles.offset_left = -290.0
	bot_toggles.offset_right = 290.0
	bot_toggles.offset_top = -38.0
	bot_toggles.offset_bottom = -8.0
	_hud_root.add_child(bot_toggles)

	_bottom_build_btn = Button.new()
	_bottom_build_btn.name = "BottomBuildDockButton"
	_bottom_build_btn.text = "🏗️ الإنشاءات [B] ▴"
	_bottom_build_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(_bottom_build_btn, 11)
	_bottom_build_btn.pressed.connect(_toggle_build_dock)
	bot_toggles.add_child(_bottom_build_btn)

	var prod_toggle_btn := Button.new()
	prod_toggle_btn.name = "ToggleProductionBarButton"
	prod_toggle_btn.text = "🏭 إنتاج الوحدات ▴"
	prod_toggle_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(prod_toggle_btn, 11)
	prod_toggle_btn.pressed.connect(func() -> void:
		var next_v: bool = not bot_bar.visible
		bot_bar.visible = next_v
		if next_v:
			_set_build_dock_visible(false)
		prod_toggle_btn.text = "🏭 إنتاج الوحدات ▾" if next_v else "🏭 إنتاج الوحدات ▴"
	)
	bot_toggles.add_child(prod_toggle_btn)
	_prod_toggle_btn = prod_toggle_btn

	_bottom_pentagon_btn = Button.new()
	_bottom_pentagon_btn.name = "BottomPentagonButton"
	_bottom_pentagon_btn.text = "🌐 الفصائل والنصر [V] ▴"
	_bottom_pentagon_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(_bottom_pentagon_btn, 11)
	_bottom_pentagon_btn.pressed.connect(_toggle_pentagon_panel)
	bot_toggles.add_child(_bottom_pentagon_btn)

	var bot_v := VBoxContainer.new()
	bot_v.add_theme_constant_override("separation", 4)
	bot_bar.add_child(bot_v)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	bot_v.add_child(row1)

	for slot_idx: int in range(5):
		var p_btn := Button.new()
		p_btn.name = "ProduceBtn_%d" % slot_idx
		p_btn.focus_mode = Control.FOCUS_NONE
		p_btn.custom_minimum_size = Vector2(126.0, 28.0)
		DeusUiKit.style_button(p_btn, 10)
		p_btn.pressed.connect(func() -> void: _produce_unit(slot_idx))
		row1.add_child(p_btn)
		_produce_btns.append(p_btn)

	_selection_lbl = Label.new()
	_selection_lbl.text = "المحدد: 0"
	_selection_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(_selection_lbl, 12, DeusUiKit.C_OK)
	row1.add_child(_selection_lbl)

	var gait_btn := Button.new()
	gait_btn.name = "ToggleRunButton"
	gait_btn.text = "🏃 [R] مشي / جري"
	gait_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(gait_btn, 11)
	gait_btn.pressed.connect(_on_toggle_run_pressed)
	row1.add_child(gait_btn)

	_status_lbl = Label.new()
	_status_lbl.text = "المسرح الخماسي نشط — ابنِ قاعدتك، تحالف مع الفصائل، أو احسم عبر Prime Nexus!"
	DeusUiKit.style_label(_status_lbl, 12, DeusUiKit.C_TEXT_DIM)
	row1.add_child(_status_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = "[B] البناء | [V] الفصائل الخمسة والنصر | [M] الخريطة | [E] البطل القائد | نقر مزدوج على أي منشأة: قائمة الإنتاج"
	DeusUiKit.style_label(hint_lbl, 11, DeusUiKit.C_TEXT_DIM)
	bot_v.add_child(hint_lbl)

	_build_victory_panel()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_B and _build_dock_panel != null:
				_toggle_build_dock()
			elif k.keycode == KEY_V and _pentagon_panel != null:
				_toggle_pentagon_panel()


func _set_build_dock_visible(show_dock: bool) -> void:
	if _build_dock_panel == null:
		return
	_build_dock_panel.visible = show_dock
	if show_dock:
		if _controls_drawer != null:
			_controls_drawer.visible = false
		if _controls_toggle_btn != null:
			_controls_toggle_btn.text = "⚙️ الفصائل ▾"
		if _info_bar != null:
			_info_bar.visible = false
		if _info_toggle_btn != null:
			_info_toggle_btn.text = "ℹ️ الساحة ▾"
		if _bot_bar != null:
			_bot_bar.visible = false
		if _prod_toggle_btn != null:
			_prod_toggle_btn.text = "🏭 إنتاج الوحدات ▴"
		if _build_dock_dirty:
			_refresh_build_dock()
	if _build_dock_toggle != null:
		_build_dock_toggle.text = "🏗️ بناء [B] ▴" if show_dock else "🏗️ بناء [B] ▾"
	if _bottom_build_btn != null:
		_bottom_build_btn.text = "🏗️ الإنشاءات [B] ▾" if show_dock else "🏗️ الإنشاءات [B] ▴"


func _toggle_build_dock() -> void:
	if _build_dock_panel == null:
		return
	_set_build_dock_visible(not _build_dock_panel.visible)


func _set_pentagon_panel_visible(show_panel: bool) -> void:
	if _pentagon_panel == null:
		return
	_pentagon_panel.visible = show_panel
	if show_panel:
		_refresh_pentagon_panel()
	if _pentagon_toggle != null:
		_pentagon_toggle.text = "🌐 الـ 5 [V] ▴" if show_panel else "🌐 الـ 5 [V] ▾"
	if _bottom_pentagon_btn != null:
		_bottom_pentagon_btn.text = "🌐 الفصائل والنصر [V] ▾" if show_panel else "🌐 الفصائل والنصر [V] ▴"


func _toggle_pentagon_panel() -> void:
	if _pentagon_panel == null:
		return
	_set_pentagon_panel_visible(not _pentagon_panel.visible)


func _build_victory_panel() -> void:
	_victory_panel = PanelContainer.new()
	_victory_panel.name = "VictoryPanel"
	_victory_panel.visible = false
	_victory_panel.set_anchors_preset(Control.PRESET_CENTER)
	_victory_panel.offset_left = -260.0
	_victory_panel.offset_top = -135.0
	_victory_panel.offset_right = 260.0
	_victory_panel.offset_bottom = 135.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.07, 0.14, 0.97)
	st.border_color = DeusUiKit.C_OK
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 20.0
	st.content_margin_right = 20.0
	st.content_margin_top = 18.0
	st.content_margin_bottom = 18.0
	_victory_panel.add_theme_stylebox_override("panel", st)
	_hud_root.add_child(_victory_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_victory_panel.add_child(v)

	var ttl := Label.new()
	ttl.text = "✅ حُسمت السيطرة التكتيكية على المسرح الخماسي!"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(ttl, 18, DeusUiKit.C_OK)
	v.add_child(ttl)

	_victory_desc_lbl = Label.new()
	_victory_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_victory_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DeusUiKit.style_label(_victory_desc_lbl, 13, DeusUiKit.C_TEXT)
	v.add_child(_victory_desc_lbl)

	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)

	_next_arena_btn = Button.new()
	_next_arena_btn.text = "▶ الانتقال للساحة المقابلة"
	_next_arena_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(_next_arena_btn, 12)
	_next_arena_btn.pressed.connect(func() -> void: switch_arena(1 - active_arena_index))
	h.add_child(_next_arena_btn)

	var rot_btn := Button.new()
	rot_btn.text = "🎲 إعادة بتوزيع فصائل جديد"
	rot_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(rot_btn, 12)
	rot_btn.pressed.connect(rotate_factions)
	h.add_child(rot_btn)

	var hub_btn := Button.new()
	hub_btn.text = "⚔️ مركز السيناريوهات"
	hub_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(hub_btn, 12)
	hub_btn.pressed.connect(func() -> void: FLOW.open_conflict_hub(get_tree()))
	h.add_child(hub_btn)

	if cyber_warfare != null:
		cyber_warfare.call("mount_ui", _hud_root, -118.0)

	CLASSIC_FRAME.style_hud_buttons(_hud_root, Color("#C8A45D"))


func _populate_faction_options() -> void:
	if _player_opt == null or _rival_opt == null:
		return
	_player_opt.clear()
	_rival_opt.clear()
	var factions: Array[Dictionary] = REGISTRY.get_all_factions()
	for i: int in range(factions.size()):
		var f: Dictionary = factions[i]
		var code: String = str(f.get("code", "DEUS"))
		_player_opt.add_item("لاعب: " + code, i)
		_rival_opt.add_item("منافس: " + code, i)


func _sync_option_buttons() -> void:
	var ids: Array[String] = REGISTRY.get_faction_ids()
	var p_idx: int = maxi(0, ids.find(player_faction_id))
	var r_idx: int = maxi(0, ids.find(rival_faction_id))
	if _player_opt != null:
		_player_opt.selected = p_idx
	if _rival_opt != null:
		_rival_opt.selected = r_idx


func _on_player_faction_selected(idx: int) -> void:
	var ids: Array[String] = REGISTRY.get_faction_ids()
	if idx < 0 or idx >= ids.size():
		return
	set_factions(ids[idx], rival_faction_id)


func _on_rival_faction_selected(idx: int) -> void:
	var ids: Array[String] = REGISTRY.get_faction_ids()
	if idx < 0 or idx >= ids.size():
		return
	set_factions(player_faction_id, ids[idx])


func set_factions(new_player: String, new_rival: String) -> void:
	var cfg: Dictionary = REGISTRY.configure_match(active_scenario_id, active_arena_index, new_player, new_rival)
	REGISTRY.has_pending_launch = false
	player_faction_id = str(cfg["player_faction"])
	rival_faction_id = str(cfg["rival_faction"])
	_rebuild_match()
	factions_changed.emit(player_faction_id, rival_faction_id)


func swap_factions() -> void:
	set_factions(rival_faction_id, player_faction_id)


func rotate_factions() -> void:
	var pair: Dictionary = REGISTRY.rotate_next_pair(player_faction_id, rival_faction_id)
	set_factions(str(pair["player_faction"]), str(pair["rival_faction"]))


func switch_arena(new_arena_idx: int) -> void:
	var sc: Dictionary = REGISTRY.get_scenario(active_scenario_id)
	var arenas: Array = sc.get("arenas", []) as Array
	if arenas.is_empty():
		return
	active_arena_index = clampi(new_arena_idx, 0, arenas.size() - 1)
	_rebuild_match()
	var arena_dict: Dictionary = arenas[active_arena_index] as Dictionary
	arena_switched.emit(str(arena_dict.get("id", "")))


func _clear_layer_immediately(layer: Node) -> void:
	if layer == null:
		return
	var children: Array[Node] = layer.get_children()
	for ch: Node in children:
		layer.remove_child(ch)
		ch.queue_free()


func _rebuild_match() -> void:
	if _is_rebuilding:
		return
	_is_rebuilding = true
	_match_won = false
	_rival_protocol_timer = 18.0 * DIFFICULTY.get_ai_protocol_cooldown_mult()
	if _victory_panel != null:
		_victory_panel.visible = false
	if _flashpoint_box != null:
		_flashpoint_box.visible = false

	if selection_manager != null:
		selection_manager.set("player_faction_id", player_faction_id)
		selection_manager.selected_units.clear()
		selection_manager.control_groups.clear()

	if building_manager != null:
		building_manager.call("cancel_placement")
		(building_manager.get("_occupied_cells") as Dictionary).clear()
		(building_manager.get("_building_infos") as Dictionary).clear()
		(building_manager.get("_placed_buildings") as Array).clear()
		building_manager.set("player_faction_id", player_faction_id)
		building_manager.set("visual_faction_id", player_faction_id)

	_clear_layer_immediately(units_layer)
	_clear_layer_immediately(buildings_layer)
	_player_hq = null
	_rival_hq = null
	_ai_hq_nodes.clear()
	_ai_sector_map.clear()
	_player_built_keys.clear()

	var sc: Dictionary = REGISTRY.get_scenario(active_scenario_id)
	var arenas: Array = sc.get("arenas", []) as Array
	var arena_dict: Dictionary = (arenas[clampi(active_arena_index, 0, maxi(0, arenas.size() - 1))] as Dictionary) if not arenas.is_empty() else {}
	var arena_id: String = str(arena_dict.get("id", "bio_dome_sanctuary"))

	var p_fac: Dictionary = REGISTRY.get_faction(player_faction_id)
	var r_fac: Dictionary = REGISTRY.get_faction(rival_faction_id)
	var p_col := Color.from_string(str(p_fac.get("accent_color", "#00FFA3")), Color("#00FFA3"))
	var r_col := Color.from_string(str(r_fac.get("accent_color", "#38BDF8")), Color("#38BDF8"))

	iso_map.configure_arena(arena_id, p_col, r_col)
	var anchors: Dictionary = iso_map.get_arena_anchors()
	var sectors: Array = anchors.get("pentagon_sectors", []) as Array

	if theater_diplomacy != null:
		theater_diplomacy.call("reset_pentagon_defaults", active_scenario_id, player_faction_id, rival_faction_id)

	if reactive_bg != null:
		reactive_bg.apply_background_by_id(str(arena_dict.get("bg_id", "cyber_oracle_sanctum")))

	var s_res: Dictionary = REGISTRY.get_starting_resources()
	economy.setup_initial(int(s_res.get("energy", 120)), int(s_res.get("alloys", 360)), true, int(s_res.get("data", 50)))
	economy.call("set_data_income", 2.0)

	arena_mechanics.set("player_faction_id", player_faction_id)
	arena_mechanics.set("primary_rival_id", rival_faction_id)
	arena_mechanics.setup(iso_map, units_layer, economy, arena_id, p_col, r_col)

	if faction_protocol != null:
		faction_protocol.call("configure", player_faction_id, units_layer, buildings_layer, null, rts_camera)
	if cyber_warfare != null:
		cyber_warfare.call("configure", {
			"player_faction": player_faction_id,
			"economy": economy,
			"iso_map": iso_map,
			"units_layer": units_layer,
			"buildings_layer": buildings_layer,
			"fog_of_war": null,
			"camera": rts_camera,
		})

	var bounds: Rect2 = iso_map.get_map_world_bounds()
	var p_hq_cell: Vector2i = anchors["player_hq"] as Vector2i
	rts_camera.configure_bounds(bounds, iso_map.cell_to_world(p_hq_cell))

	# 1) بناء قطاع اللاعب (القطاع 0): HQ عبر building_manager + محطة طاقة مبدئية + دعم إيزومتري + وحدات بداية
	var s0: Dictionary = sectors[0] as Dictionary if not sectors.is_empty() else {"hq_cell": p_hq_cell, "power_cell": Vector2i(6, 9)}
	var p_hq_res: Resource = FACTION_CATALOG.load_building_data(player_faction_id, "hq")
	if p_hq_res != null and building_manager != null:
		_player_hq = building_manager.call("place_building", p_hq_res, s0["hq_cell"] as Vector2i, false) as Node2D
	if _player_hq == null:
		_player_hq = _spawn_hq(p_fac, player_faction_id, p_col, p_hq_cell, "PlayerHQ")
	var p_pow_res: Resource = FACTION_CATALOG.load_building_data(player_faction_id, "power_plant")
	if p_pow_res != null and building_manager != null:
		building_manager.call("place_building", p_pow_res, s0.get("power_cell", Vector2i(6, 9)) as Vector2i, false)
	_player_built_keys["hq"] = true
	_player_built_keys["power_plant"] = true
	_spawn_player_support_units(s0["hq_cell"] as Vector2i)

	# 2) توزيع الفصائل الأربعة الأخرى على القطاعات 1..4 في آنٍ واحد
	var other_factions: Array[String] = []
	for fid_all: String in REGISTRY.get_faction_ids():
		if fid_all != player_faction_id and fid_all != rival_faction_id:
			other_factions.append(fid_all)
	var sector_order: Array[Dictionary] = [
		{"fid": rival_faction_id, "sector": sectors[2] as Dictionary, "is_primary": true},
	]
	var minor_sector_indices: Array[int] = [1, 3, 4]
	for idx_m: int in range(mini(other_factions.size(), minor_sector_indices.size())):
		sector_order.append({
			"fid": other_factions[idx_m],
			"sector": sectors[minor_sector_indices[idx_m]] as Dictionary,
			"is_primary": false,
		})

	multi_faction_director.call("configure", {
		"iso_map": iso_map,
		"buildings_layer": buildings_layer,
		"units_layer": units_layer,
		"diplomacy": theater_diplomacy,
		"player_faction_id": player_faction_id,
		"primary_rival_id": rival_faction_id,
		"scenario_id": active_scenario_id,
		"max_units_per_faction": 5,
		"enabled": true,
	})

	var is_blitz: bool = (REGISTRY.selected_resource_preset == "blitz")
	for entry: Dictionary in sector_order:
		var ai_fid: String = str(entry["fid"])
		var sec: Dictionary = entry["sector"] as Dictionary
		var ai_fac: Dictionary = REGISTRY.get_faction(ai_fid)
		var ai_col := Color.from_string(str(ai_fac.get("accent_color", "#FB923C")), Color("#FB923C"))
		var ai_hq_name: String = "RivalHQ" if bool(entry["is_primary"]) else ("%sHQ" % ai_fid.to_upper())
		var ai_hq: FactionHQNode = _spawn_hq(ai_fac, ai_fid, ai_col, sec["hq_cell"] as Vector2i, ai_hq_name)
		ai_hq.connect("hq_standby_reached", _on_any_ai_hq_standby.bind(ai_fid))
		_ai_hq_nodes[ai_fid] = ai_hq
		_ai_sector_map[ai_fid] = sec
		if bool(entry["is_primary"]):
			_rival_hq = ai_hq
		multi_faction_director.call("register_ai_faction", ai_fid, sec, ai_hq, float(s_res.get("alloys", 320)), is_blitz)

	# العقد التكتيكية (Prime Nexus + المحاور الوسطى)
	_objective_nodes.clear()
	var obj_cells: Array = anchors.get("objective_cells", []) as Array
	for oc: Variant in obj_cells:
		if oc is Vector2i:
			var c := oc as Vector2i
			_objective_nodes.append({
				"cell": c,
				"world": iso_map.cell_to_world(c),
				"progress": 0.0,
				"captured": false,
			})
	_objective_visuals.nodes_ref = _objective_nodes
	_objective_visuals.player_col = p_col

	# البطل القائد RTSHeroCommander
	var hero_node: CharacterBody2D = hero_bridge.mount(iso_map, units_layer, rts_camera, anchors["hero_spawn"] as Vector2i, null)
	if hero_node != null:
		hero_node.set("faction_id", player_faction_id)
	if reactive_bg != null:
		reactive_bg.bind_targets(rts_camera, hero_node)
	if audio_deck != null:
		audio_deck.bind_stage_signals(null, selection_manager, null, hero_node)

	# وحدات البداية للاعب
	var p_roster: Array = p_fac.get("roster", []) as Array
	var p_spawns: Array = anchors.get("player_spawns", []) as Array
	var starter: Array[Node2D] = []
	for i: int in range(mini(4, p_spawns.size())):
		var spec: Dictionary = p_roster[i % maxi(1, p_roster.size())] as Dictionary
		var u: CharacterBody2D = _spawn_faction_unit(player_faction_id, player_faction_id, spec, p_spawns[i] as Vector2i, "Player_%d" % i)
		if u != null:
			starter.append(u)
	if not starter.is_empty():
		selection_manager.select_units(starter)
		selection_manager.assign_control_group(1)

	_refresh_hud_headers(sc, arena_dict, p_fac, r_fac)
	_build_dock_dirty = true
	if _build_dock_panel != null and _build_dock_panel.visible:
		_refresh_build_dock()
	_refresh_pentagon_panel()

	if offscreen_indicators != null:
		offscreen_indicators.call("configure", rts_camera, units_layer, buildings_layer, player_faction_id)
		offscreen_indicators.call("clear_objective_markers")
		if _rival_hq != null:
			offscreen_indicators.call("set_objective_marker", "rival_hq", _rival_hq, "مقر " + rival_faction_id.to_upper(), r_col, "🏛", 2)
		offscreen_indicators.call("set_objective_marker", "prime_nexus", iso_map.cell_to_world(iso_map.call("get_prime_nexus_cell")), "Prime Nexus", Color("#FFD740"), "◈", 2)

	if radar_widget != null:
		radar_widget.set("iso_map", iso_map)
		radar_widget.set("units_layer", units_layer)
		radar_widget.set("buildings_layer", buildings_layer)
		radar_widget.set("rts_camera", rts_camera)
		radar_widget.set("player_faction_id", player_faction_id)
		var markers: Array[Dictionary] = [
			{"cell": Vector2i(38, 38), "color": Color("#FFD740"), "kind": "nexus"},
		]
		for rc: Variant in (iso_map.call("get_relay_cells") as Array):
			if rc is Vector2i:
				markers.append({"cell": rc as Vector2i, "color": Color("#38BDF8"), "kind": "relay"})
		radar_widget.set("strategic_markers", markers)

	if mission_debrief != null:
		mission_debrief.call("configure", "conflict_" + active_scenario_id, units_layer, 360.0)

	if commander_ai != null:
		commander_ai.call("configure", {
			"faction_id": rival_faction_id,
			"doctrine_id": rival_faction_id,
			"ai_profile": REGISTRY.selected_ai_profile,
			"iso_map": iso_map,
			"units_layer": units_layer,
			"buildings_layer": buildings_layer,
			"hq_node": _rival_hq,
			"enemy_hq_node": _player_hq,
			"max_active_units": 0,
			"enabled": false,
		})
	_toast_timer = 0.0
	if _placement_banner != null and not _is_placing_building:
		_placement_banner.visible = false
	_is_rebuilding = false


func _spawn_player_support_units(hq_cell: Vector2i) -> void:
	if units_layer == null or iso_map == null:
		return
	var hq_w: Vector2 = iso_map.cell_to_world(hq_cell)
	var maint_path: String = "res://assets/processed/%s/units/%s_maintenance_drone.png" % [player_faction_id, player_faction_id]
	var heli_path: String = "res://assets/processed/%s/vehicles/%s_medevac_helicopter.png" % [player_faction_id, player_faction_id]
	if ResourceLoader.exists(maint_path):
		var md: Node2D = MAINT_DRONE_SCRIPT.new() as Node2D
		md.name = "Player_MaintenanceDrone"
		md.set("hq_node", _player_hq)
		md.set("faction_id", player_faction_id)
		md.set("front_texture_path", maint_path)
		md.set("back_texture_path", maint_path.replace(".png", "_back.png"))
		md.position = hq_w + Vector2(-42.0, 24.0)
		units_layer.add_child(md)
	if ResourceLoader.exists(heli_path):
		var heli: Node2D = MEDEVAC_HELI_SCRIPT.new() as Node2D
		heli.name = "Player_MedevacHelicopter"
		heli.set("hq_node", _player_hq)
		heli.set("faction_id", player_faction_id)
		heli.set("front_texture_path", heli_path)
		heli.set("back_texture_path", heli_path.replace(".png", "_back.png"))
		heli.set("research_building_id", "%s_research_center" % player_faction_id)
		heli.position = hq_w + Vector2(46.0, -34.0)
		units_layer.add_child(heli)


func _spawn_hq(fac: Dictionary, logic_faction: String, accent: Color, cell: Vector2i, node_name: String) -> FactionHQNode:
	var hq := FactionHQNode.new()
	hq.name = node_name
	hq.faction_id = logic_faction
	hq.visual_faction_id = str(fac.get("id", logic_faction))
	hq.display_name_ar = str(fac.get("name_ar", "المقر"))
	hq.accent_color = accent
	hq.sprite_path = str(fac.get("hq_sprite", ""))
	hq.sprite_tint = Color.from_string(str(fac.get("hq_tint", "#FFFFFF")), Color.WHITE)
	hq.position = iso_map.cell_to_world(cell)
	buildings_layer.add_child(hq)
	return hq


func _spawn_faction_unit(visual_fid: String, logic_fid: String, spec: Dictionary, cell: Vector2i, node_name: String) -> CharacterBody2D:
	var udata := RTSUnitData.new()
	udata.unit_id = "%s_%s" % [visual_fid, str(spec.get("slot", "trooper"))]
	udata.display_name_ar = str(spec.get("label_ar", "وحدة"))
	udata.faction_id = logic_fid
	udata.unit_class = str(spec.get("unit_class", "infantry_robot"))
	udata.move_speed = float(spec.get("move_speed", 175.0))
	udata.max_sync = float(spec.get("max_sync", 110.0))

	var unit: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	unit.name = node_name
	unit.unit_data = udata
	unit.faction_id = logic_fid
	unit.visual_faction_id = visual_fid
	unit.player_controlled_faction = player_faction_id
	unit.native_faces_right = true
	unit.sprite_path = str(spec.get("sprite", ""))
	unit.custom_sprite_scale = float(spec.get("sprite_scale", 0.125))
	unit.sprite_offset_y = float(spec.get("offset_y", -20.0))
	unit.position = iso_map.cell_to_world(cell)

	var brain: Node = COMBAT_BRAIN_SCRIPT.new()
	brain.name = "RTSAvatarBrain"
	brain.set("target_buildings", logic_fid != player_faction_id)
	unit.add_child(brain)
	units_layer.add_child(unit)

	unit.set("max_sync", float(spec.get("max_sync", 110.0)))
	unit.set("sync_level", float(spec.get("max_sync", 110.0)))
	unit.set("attack_range", float(spec.get("attack_range", 240.0)))
	unit.set("attack_disruption", float(spec.get("attack_disruption", 22.0)))
	unit.set("attack_cooldown", float(spec.get("attack_cooldown", 0.85)))
	return unit


func _on_player_building_placed(building: Node2D, building_id: String, _cell: Vector2i) -> void:
	if building != null and is_instance_valid(building) and building.has_signal("building_double_clicked"):
		if not building.is_connected("building_double_clicked", _on_building_double_clicked):
			building.connect("building_double_clicked", _on_building_double_clicked)
	for bk: String in FACTION_CATALOG.get_all_building_keys():
		if building_id.ends_with("_" + bk) or (bk == "hq" and building_id == "deus_command_center"):
			_player_built_keys[bk] = true
			break
	if building_id.ends_with("_research_center") and economy != null:
		economy.call("set_data_income", float(economy.get("data_income_per_sec")) + 2.5)
	_build_dock_dirty = true
	if _build_dock_panel != null and _build_dock_panel.visible:
		_refresh_build_dock()
	_refresh_pentagon_panel()


func _on_building_double_clicked(building: Node2D) -> void:
	if building_context_menu != null and building != null and is_instance_valid(building):
		building_context_menu.call("open_for_building", building)


func _on_context_produce_unit_requested(unit_id: String) -> void:
	var target_spec: Dictionary = {}
	for sp: Dictionary in FACTION_CATALOG.get_unit_specs(player_faction_id):
		var r_path: String = str(sp.get("res_path", ""))
		var u_res: Resource = load(r_path) as Resource if not r_path.is_empty() and ResourceLoader.exists(r_path) else null
		var res_uid: String = str(u_res.get("unit_id")) if u_res != null else ("%s_%s" % [player_faction_id, str(sp.get("slot", ""))])
		if res_uid == unit_id or (unit_id == "deus_civilian_engineer" and str(sp.get("slot", "")) == "maintenance_drone") or (unit_id == "deus_civilian_drone" and str(sp.get("slot", "")) == "medevac_helicopter"):
			target_spec = sp
			break
	if target_spec.is_empty():
		return
	var r_path2: String = str(target_spec.get("res_path", ""))
	var res2: Resource = load(r_path2) as Resource if ResourceLoader.exists(r_path2) else null
	if res2 == null:
		return
	var cost_v: Variant = res2.get("alloy_cost")
	var cost: int = int(cost_v) if cost_v != null else 75
	var disp_name_v: Variant = res2.get("display_name_ar")
	var disp_name: String = str(disp_name_v) if disp_name_v != null else str(target_spec.get("slot", "وحدة"))
	if not economy.spend_alloys(cost):
		_on_mechanic_alert("🔩 يلزم %d ALLOYS لإنتاج %s." % [cost, disp_name])
		return
	var anchors: Dictionary = iso_map.get_arena_anchors()
	var hq_cell: Vector2i = anchors["player_hq"] as Vector2i
	var scell: Vector2i = hq_cell + Vector2i(1 + (randi() % 2), -1 + (randi() % 3))
	if not iso_map.is_cell_walkable(scell):
		scell = anchors["hero_spawn"] as Vector2i
	var slot_key: String = str(target_spec.get("slot", "trooper"))
	var p_fac_d: Dictionary = REGISTRY.get_faction(player_faction_id)
	var roster_match: Dictionary = {}
	for r_v: Variant in (p_fac_d.get("roster", []) as Array):
		if r_v is Dictionary and str((r_v as Dictionary).get("slot", "")) == slot_key:
			roster_match = r_v as Dictionary
			break
	var u_cls_v: Variant = res2.get("unit_class")
	var max_sync_v: Variant = res2.get("max_sync")
	var move_spd_v: Variant = res2.get("move_speed")
	var atk_rng_v: Variant = res2.get("attack_range")
	var atk_dis_v: Variant = res2.get("attack_disruption")
	var atk_cd_v: Variant = res2.get("attack_cooldown")
	var spec_dict: Dictionary = {
		"slot": slot_key,
		"label_ar": disp_name,
		"unit_class": str(u_cls_v) if u_cls_v != null else "infantry_robot",
		"sprite": str(target_spec.get("sprite_path", "")),
		"max_sync": float(max_sync_v) if max_sync_v != null else float(roster_match.get("max_sync", 110.0)),
		"attack_range": float(atk_rng_v) if atk_rng_v != null else float(roster_match.get("attack_range", 230.0)),
		"attack_disruption": float(atk_dis_v) if atk_dis_v != null else float(roster_match.get("attack_disruption", 20.0)),
		"attack_cooldown": float(atk_cd_v) if atk_cd_v != null else float(roster_match.get("attack_cooldown", 0.88)),
		"move_speed": float(move_spd_v) if move_spd_v != null else float(roster_match.get("move_speed", 175.0)),
		"sprite_scale": float(target_spec.get("scale", 0.125)),
		"offset_y": float(target_spec.get("offset_y", -20.0)),
	}
	var u: CharacterBody2D = _spawn_faction_unit(player_faction_id, player_faction_id, spec_dict, scell, "Ctx_%d" % Time.get_ticks_msec())
	if audio_deck != null and u != null:
		audio_deck.play_sfx_at("unit_ready", u.global_position)
	_on_mechanic_alert("✅ تم نشر %s من منشأة %s." % [disp_name, player_faction_id.to_upper()])


func _produce_unit(slot_idx: int) -> void:
	if _match_won or iso_map == null or economy == null:
		return
	var p_fac: Dictionary = REGISTRY.get_faction(player_faction_id)
	var roster: Array = p_fac.get("roster", []) as Array
	if slot_idx < 0 or slot_idx >= roster.size():
		return
	var spec: Dictionary = roster[slot_idx] as Dictionary
	var cost: int = int(spec.get("cost_alloys", 60))
	if PROGRESSION.is_perk_unlocked("unit_cost_10"):
		cost = maxi(1, int(round(float(cost) * 0.90)))
	if not economy.spend_alloys(cost):
		_on_mechanic_alert("🔩 يلزم %d ALLOYS لإنتاج %s." % [cost, str(spec.get("label_ar", "الوحدة"))])
		return
	var anchors: Dictionary = iso_map.get_arena_anchors()
	var hq_cell: Vector2i = anchors["player_hq"] as Vector2i
	var spawn_cell: Vector2i = hq_cell + Vector2i(1 + (randi() % 2), -1 + (randi() % 3))
	if not iso_map.is_cell_walkable(spawn_cell):
		spawn_cell = anchors["hero_spawn"] as Vector2i
	var u: CharacterBody2D = _spawn_faction_unit(player_faction_id, player_faction_id, spec, spawn_cell, "Prod_%d_%d" % [slot_idx, Time.get_ticks_msec()])
	if audio_deck != null:
		audio_deck.play_sfx_at("unit_ready", u.global_position)
	_on_mechanic_alert("✅ تم نشر %s (%s)." % [str(spec.get("label_ar", "")), str(p_fac.get("code", ""))])


func _process(delta: float) -> void:
	if _match_won or _is_rebuilding or iso_map == null:
		return

	_alloy_tick_timer -= delta
	if _alloy_tick_timer <= 0.0:
		_alloy_tick_timer = 1.0
		var bonus: int = 8 + (_count_player_built_facilities() * 2)
		economy.add_salvage_resources(bonus, 0)

	_rival_protocol_timer -= delta
	if _rival_protocol_timer <= 0.0:
		_rival_protocol_timer = 22.0 * DIFFICULTY.get_ai_protocol_cooldown_mult()
		_trigger_rival_faction_protocol()

	_objectives_tick_timer += delta
	if _objectives_tick_timer >= 0.15:
		var obj_dt: float = _objectives_tick_timer
		_objectives_tick_timer = 0.0
		_update_objectives(obj_dt)
		_evaluate_smart_victory_paths()
		_refresh_live_labels()

	_ui_refresh_timer -= delta
	if _ui_refresh_timer <= 0.0:
		_ui_refresh_timer = 0.8
		if _pentagon_panel != null and _pentagon_panel.visible:
			_refresh_pentagon_panel()

	if not _is_placing_building and _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _placement_banner != null:
			_placement_banner.visible = false


func _update_objectives(delta: float) -> void:
	var p_units: Array[Node2D] = []
	var hostile_units: Array[Node2D] = []
	for ch: Node in units_layer.get_children():
		if not (ch is Node2D) or not is_instance_valid(ch):
			continue
		var standby_v: Variant = ch.get("is_in_standby")
		if standby_v == null or not (standby_v is bool) or bool(standby_v):
			continue
		var f_id: String = str(ch.get("faction_id"))
		if f_id == player_faction_id or (theater_diplomacy != null and bool(theater_diplomacy.call("are_allied", player_faction_id, f_id))):
			p_units.append(ch as Node2D)
		elif theater_diplomacy == null or bool(theater_diplomacy.call("are_hostile", player_faction_id, f_id)):
			hostile_units.append(ch as Node2D)

	var captured_total: int = 0
	for item_idx: int in range(_objective_nodes.size()):
		var item: Dictionary = _objective_nodes[item_idx]
		if bool(item.get("captured", false)):
			captured_total += 1
			continue
		var wp: Vector2 = item.get("world", Vector2.ZERO) as Vector2
		var p_near: bool = false
		var r_near: bool = false
		for pu: Node2D in p_units:
			if pu.global_position.distance_to(wp) <= 84.0:
				p_near = true
				break
		for ru: Node2D in hostile_units:
			if ru.global_position.distance_to(wp) <= 84.0:
				r_near = true
				break
		if p_near and not r_near:
			var prog: float = minf(1.0, float(item.get("progress", 0.0)) + delta * 0.28)
			item["progress"] = prog
			if prog >= 1.0:
				item["captured"] = true
				captured_total += 1
				economy.add_salvage_resources(55, 15)
				_on_mechanic_alert("💠 تم تأمين محور استراتيجي في المسرح الخماسي (%d/%d)!" % [captured_total, _objective_nodes.size()])


func _count_player_built_facilities() -> int:
	return _player_built_keys.size()


func evaluate_victory_paths() -> String:
	# 1) مسار Prime Nexus Convergence
	var cap: int = 0
	for item: Dictionary in _objective_nodes:
		if bool(item.get("captured", false)):
			cap += 1
	if not _objective_nodes.is_empty() and cap >= _objective_nodes.size():
		return "نصر تفرّد النواة المركزية (Prime Nexus Convergence) — تأمين جميع المحاور!"

	# 2) مسار هيمنة التزامن: تحييد جميع المقرات المعادية حاليًا إلى STANDBY
	var hostile_hq_count: int = 0
	var active_hostile_hqs: int = 0
	for fid: String in _ai_hq_nodes.keys():
		var hq_v: Variant = _ai_hq_nodes[fid]
		if not is_instance_valid(hq_v) or not (hq_v is Node2D):
			continue
		var hq_n: Node2D = hq_v as Node2D
		var is_host: bool = true
		if theater_diplomacy != null:
			is_host = bool(theater_diplomacy.call("are_hostile", player_faction_id, fid))
		if is_host:
			hostile_hq_count += 1
			if not bool(hq_n.get("is_in_standby")):
				active_hostile_hqs += 1
	if hostile_hq_count > 0 and active_hostile_hqs == 0:
		return "نصر هيمنة التزامن — تحييد كافة المقرات المعادية إلى وضع STANDBY!"

	# 3) مسار التحالف الدبلوماسي الأعظم
	if bool(_player_built_keys.get("diplomatic_tower", false)) and theater_diplomacy != null:
		if int(theater_diplomacy.call("count_allies_for", player_faction_id)) >= 3:
			return "نصر التحالف الدبلوماسي الأعظم — بناء برج الخارجية وتوحيد 3 فصائل حليفة!"

	# 4) مسار التفوق العلمي والاقتصادي
	if _count_player_built_facilities() >= 6 and economy != null:
		if int(economy.get("alloys")) >= 1200 and int(economy.get("data_res")) >= 200:
			return "نصر التفوق العلمي والاقتصادي — إعمار 6+ منشآت وبلوغ ذروة السبائك والبيانات!"

	return ""


func _evaluate_smart_victory_paths() -> void:
	if _match_won:
		return
	var reason: String = evaluate_victory_paths()
	if not reason.is_empty():
		_trigger_victory(reason)


func _on_any_ai_hq_standby(_hq: Node2D, fid: String) -> void:
	_on_mechanic_alert("⚡ مقر %s دخل وضع STANDBY!" % fid.to_upper())
	_evaluate_smart_victory_paths()


func _trigger_rival_faction_protocol() -> int:
	if units_layer == null:
		return 0
	var tree: SceneTree = get_tree()
	var buffed: int = 0
	for ch: Node in units_layer.get_children():
		if not (ch is Node2D) or not is_instance_valid(ch):
			continue
		var fv: Variant = ch.get("faction_id")
		if fv == null:
			continue
		var fid: String = str(fv)
		if fid == player_faction_id or not THEATER_DIPLO_SCRIPT.are_factions_hostile_in_tree(tree, player_faction_id, fid):
			continue
		var sb_v: Variant = ch.get("is_in_standby")
		if sb_v is bool and bool(sb_v):
			continue
		buffed += 1
		if ch.has_method("restore_sync"):
			ch.call("restore_sync", 18.0 if fid == "gaia" else 12.0)
		elif ch.has_method("repair_sync"):
			ch.call("repair_sync", 18.0 if fid == "gaia" else 12.0)
	if buffed > 0:
		_on_mechanic_alert("⚠️ تحالف الخصوم في المسرح الخماسي فعّل بروتوكوله على %d وحدات!" % buffed)
		if audio_deck != null and audio_deck.has_method("play_sfx"):
			audio_deck.call("play_sfx", "protocol_oracle")
	return buffed


func _trigger_victory(reason_ar: String) -> void:
	if _match_won:
		return
	_match_won = true
	if mission_debrief != null:
		mission_debrief.call("attach_to_victory_panel", _victory_panel)
	var sc: Dictionary = REGISTRY.get_scenario(active_scenario_id)
	var arenas: Array = sc.get("arenas", []) as Array
	var arena_dict: Dictionary = arenas[active_arena_index] as Dictionary if active_arena_index < arenas.size() else {}
	var arena_id: String = str(arena_dict.get("id", ""))
	if _victory_desc_lbl != null:
		_victory_desc_lbl.text = "%s\n\n%s 🌐 المسرح الخماسي (5 فصائل) — %s" % [
			reason_ar,
			player_faction_id.to_upper(),
			str(arena_dict.get("title_ar", "")),
		]
	if _next_arena_btn != null:
		_next_arena_btn.text = "▶ الانتقال إلى الساحة %d" % (2 if active_arena_index == 0 else 1)
	if _victory_panel != null:
		_victory_panel.visible = true
	if is_inside_tree() and get_tree() != null and get_tree().root != null:
		var cs: Node = get_tree().root.get_node_or_null("CampaignState")
		if cs != null and cs.has_method("record_skirmish_win"):
			cs.call("record_skirmish_win", player_faction_id, rival_faction_id)
	scenario_won.emit(active_scenario_id, arena_id, player_faction_id, rival_faction_id)


func _refresh_build_dock() -> void:
	if _build_dock_grid == null:
		return
	_build_dock_dirty = false
	for ch: Node in _build_dock_grid.get_children():
		ch.queue_free()
	for bkey: String in CONSTRUCTIBLE_KEYS:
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
		var built: bool = bool(_player_built_keys.get(bkey, false))
		btn.pressed.connect(func() -> void:
			if building_manager != null:
				building_manager.call("start_placement", b_res)
				_set_build_dock_visible(false)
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
		lbl.text = "%s%s\n%d 🔩 %s" % ["✅ " if built else "", str(BUILDING_LABELS_AR.get(bkey, bkey)), b_cost, e_txt]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 9)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(lbl)
		_build_dock_grid.add_child(btn)
	CLASSIC_FRAME.style_hud_buttons(_build_dock_grid, Color("#C8A45D"))


func _refresh_pentagon_panel() -> void:
	if _diplo_rows_box == null or theater_diplomacy == null:
		return
	for ch: Node in _diplo_rows_box.get_children():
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
		_diplo_rows_box.add_child(row)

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
			var hq_v: Variant = _ai_hq_nodes.get(fid)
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
				_refresh_pentagon_panel()
			else:
				_on_mechanic_alert("🔩 يلزم 40 سبيكة لإرسال معونة دبلوماسية.")
		)
		row.add_child(aid_btn)

		var pact_btn := Button.new()
		pact_btn.text = "🤝 تحالف" if st_id != "allied" else "⚔️ خصومة"
		pact_btn.focus_mode = Control.FOCUS_NONE
		DeusUiKit.style_button(pact_btn, 10)
		pact_btn.pressed.connect(func() -> void:
			if st_id == "allied":
				theater_diplomacy.call("declare_rivalry", player_faction_id, fid)
			elif bool(_player_built_keys.get("diplomatic_tower", false)):
				theater_diplomacy.call("form_alliance", player_faction_id, fid)
			else:
				theater_diplomacy.call("form_ceasefire", player_faction_id, fid)
				_on_mechanic_alert("🏛️ تم توقيع هدنة! التحالف الكامل يتطلب بناء برج الخارجية.")
			_refresh_pentagon_panel()
		)
		row.add_child(pact_btn)

	if _victory_paths_lbl != null:
		var cap_n: int = 0
		for item: Dictionary in _objective_nodes:
			if bool(item.get("captured", false)):
				cap_n += 1
		var allies_n: int = int(theater_diplomacy.call("count_allies_for", player_faction_id))
		var b_cnt: int = _count_player_built_facilities()
		var al_v: int = int(economy.get("alloys")) if economy != null else 0
		var dt_v: int = int(economy.get("data_res")) if economy != null else 0
		_victory_paths_lbl.text = "مسارات النصر الأربعة:\n1) المحاور و Prime Nexus: %d/%d  |  2) تحالف الفصائل (مع برج الخارجية): %d/3 حلفاء\n3) التفوق العلمي/الاقتصادي: %d/6 منشآت (%d/1200 🔩 | %d/200 💾)  |  4) هيمنة التزامن: تحييد المقرات المعادية" % [
			cap_n, _objective_nodes.size(), allies_n, b_cnt, al_v, dt_v
		]


func _on_diplomacy_changed(_a: String, _b: String, _st: String, _val: int) -> void:
	_evaluate_smart_victory_paths()


func _on_ai_facility_constructed(fid: String, bkey: String, _b_node: Node2D) -> void:
	_on_mechanic_alert("🏗️ %s أنشأ %s في هضبته السيادية." % [fid.to_upper(), str(BUILDING_LABELS_AR.get(bkey, bkey))])


func _on_flashpoint_triggered(payload: Dictionary) -> void:
	_active_flashpoint = payload
	if _flashpoint_lbl != null:
		_flashpoint_lbl.text = "%s\n%s" % [str(payload.get("title_ar", "")), str(payload.get("body_ar", ""))]
	if _flashpoint_box != null:
		_flashpoint_box.visible = true


func _on_flashpoint_accepted() -> void:
	if _active_flashpoint.is_empty():
		return
	var fid: String = str(_active_flashpoint.get("faction_id", ""))
	var delta_s: int = int(_active_flashpoint.get("standing_delta", 35))
	if theater_diplomacy != null and not fid.is_empty():
		theater_diplomacy.call("adjust_standing", player_faction_id, fid, delta_s)
	if economy != null:
		economy.call("add_salvage_resources", int(_active_flashpoint.get("bonus_alloys", 0)), int(_active_flashpoint.get("bonus_data", 0)))
	if _flashpoint_box != null:
		_flashpoint_box.visible = false
	_refresh_pentagon_panel()
	_on_mechanic_alert("🤝 تم تفعيل المبادرة الدبلوماسية مع %s (+%d علاقة)!" % [fid.to_upper(), delta_s])


func _refresh_hud_headers(sc: Dictionary, arena_dict: Dictionary, p_fac: Dictionary, _r_fac: Dictionary) -> void:
	_sync_option_buttons()
	if _title_lbl != null:
		_title_lbl.text = "%s | %s (%s × 5 فصائل)" % [
			str(sc.get("title_ar", "")),
			str(arena_dict.get("title_ar", "")),
			str(p_fac.get("code", "")),
		]
	for idx: int in range(_arena_btns.size()):
		var btn: Button = _arena_btns[idx]
		var active: bool = idx == active_arena_index
		btn.modulate = Color("#00FFA3") if active else Color.WHITE
	var roster: Array = p_fac.get("roster", []) as Array
	for slot_idx: int in range(_produce_btns.size()):
		var pbtn: Button = _produce_btns[slot_idx]
		if slot_idx < roster.size():
			var spec: Dictionary = roster[slot_idx] as Dictionary
			pbtn.visible = true
			pbtn.text = "+ %s (%d 🔩)" % [
				str(spec.get("label_ar", "وحدة")),
				int(spec.get("cost_alloys", 60)),
			]
		else:
			pbtn.visible = false
	_on_mechanic_alert(str(arena_dict.get("mechanic_summary_ar", "")))


func _refresh_live_labels() -> void:
	if _mech_status_lbl != null and arena_mechanics != null:
		_mech_status_lbl.text = arena_mechanics.get_mechanic_status_ar()
	if _objectives_lbl != null:
		var cap: int = 0
		for item: Dictionary in _objective_nodes:
			if bool(item.get("captured", false)):
				cap += 1
		_objectives_lbl.text = "💠 المحاور: %d/%d | منشآتك: %d/8" % [cap, _objective_nodes.size(), _count_player_built_facilities()]
	if _rival_hq_lbl != null and _rival_hq != null and is_instance_valid(_rival_hq):
		var pct: int = roundi(clampf(float(_rival_hq.get("sync_level")) / maxf(float(_rival_hq.get("max_sync")), 1.0), 0.0, 1.0) * 100.0)
		_rival_hq_lbl.text = "🏛️ مقر %s: %d%%" % [rival_faction_id.to_upper(), pct]


func _on_resources_changed(_e_used: int, _e_cap: int, alloys_val: int, data_val: int, _core: int) -> void:
	if _res_lbl != null:
		_res_lbl.text = "🔩 %d | 💾 %d" % [alloys_val, data_val]


func _on_selection_updated(units: Array[Node2D]) -> void:
	if _selection_lbl != null:
		_selection_lbl.text = "المحدد: %d" % units.size()


func _on_toggle_run_pressed() -> void:
	var h_v: Variant = hero_bridge.get("hero_node") if hero_bridge != null else null
	if is_instance_valid(h_v) and h_v is Node2D:
		var h: Node2D = h_v as Node2D
		if bool(h.get("direct_control_active")) and h.has_method("toggle_run_mode"):
			var now_run: bool = bool(h.call("toggle_run_mode"))
			_on_mechanic_alert("🏃 وضع البطل: %s" % ("جري سريع (RUN)" if now_run else "مشي تكتيكي (WALK)"))
			return
	if selection_manager != null and selection_manager.has_method("toggle_run_mode"):
		var units_run: bool = bool(selection_manager.call("toggle_run_mode"))
		_on_mechanic_alert("🏃 وضع الوحدات المحددة: %s" % ("جري سريع (RUN)" if units_run else "مشي تكتيكي (WALK)"))


func _on_placement_mode_changed(active: bool, b_name_ar: String) -> void:
	_is_placing_building = active
	if _placement_banner == null or _placement_banner_lbl == null:
		return
	if active:
		_toast_timer = 0.0
		_placement_banner_lbl.text = "🏗️ وضع البناء: %s — انقر بالزر الأيسر على خلية خضراء للبناء | كليك يمين أو ESC للإلغاء" % b_name_ar
		_placement_banner.visible = true
	else:
		_placement_banner.visible = false


func _on_mechanic_alert(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
	if not _is_rebuilding and not _is_placing_building and _placement_banner != null and _placement_banner_lbl != null and not msg.is_empty():
		_placement_banner_lbl.text = msg
		_placement_banner.visible = true
		_toast_timer = 3.5
