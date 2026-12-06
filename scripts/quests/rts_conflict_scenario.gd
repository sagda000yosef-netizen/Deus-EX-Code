class_name RTSConflictScenario
extends Node2D

## مشغّل السيناريوهات الثلاثة للصراعات بين الفصائل الخمسة (2 في كل سيناريو × 2 ساحة لكل سيناريو).
## يدعم:
## - التبديل الفوري بين أي فصيلين من الخمسة (DEUS, ARES, GAIA, ORACLE, PROMETHEUS)
## - التبديل المباشر بين الساحة 1 والساحة 2 داخل كل سيناريو
## - التزامن sync_level و STANDBY (5ث)، فصل KineticUnit / AvatarBrain، العمق المنظوري، والبطل RTSHeroCommander.

signal scenario_won(scenario_id: String, arena_id: String, player_faction: String, rival_faction: String)
signal factions_changed(player_faction: String, rival_faction: String)
signal arena_switched(arena_id: String)

const REGISTRY := preload("res://scripts/core/rts_conflict_registry.gd")
const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")
const SCENARIO_MAP_SCRIPT := preload("res://scripts/managers/rts_scenario_iso_map.gd")
const MECHANICS_SCRIPT := preload("res://scripts/quests/rts_arena_mechanics.gd")
const RTS_CAMERA_SCRIPT := preload("res://scripts/managers/rts_camera.gd")
const SELECTION_MGR_SCRIPT := preload("res://scripts/managers/rts_selection_manager.gd")
const ECONOMY_SCRIPT := preload("res://scripts/economy/rts_economy_manager.gd")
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
const CYBER_WARFARE_SCRIPT := preload("res://scripts/managers/rts_cyber_warfare.gd")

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
var _objective_nodes: Array[Dictionary] = [] # {cell, world, progress, captured, color}
var _objective_visuals: Node2D = null
var _rival_wave_timer: float = 16.0
var _rival_protocol_timer: float = 18.0
var _alloy_tick_timer: float = 1.0
var _match_won: bool = false
var _is_rebuilding: bool = false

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
		if not sprite_path.is_empty() and ResourceLoader.exists(sprite_path):
			var tex: Texture2D = load(sprite_path) as Texture2D
			if tex != null:
				_sprite = Sprite2D.new()
				_sprite.texture = tex
				_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				_sprite.position = Vector2(0.0, -30.0)
				_sprite.modulate = sprite_tint
				DEPTH_PERSP.apply_to_visual(_sprite, sprite_scale_base, global_position.y)
				add_child(_sprite)
		queue_redraw()

	func _process(delta: float) -> void:
		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta)
			if _sprite != null:
				_sprite.modulate = Color(1.0, 0.45, 0.45) if _hit_flash > 0.0 else (Color(0.55, 0.62, 0.72, 0.72) if is_in_standby else sprite_tint)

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

	iso_map = SCENARIO_MAP_SCRIPT.new() as Node2D
	iso_map.name = "RTSScenarioIsoMap"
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

	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = DeusUiKit.C_PANEL_BG
	bar_style.border_color = DeusUiKit.C_ACCENT
	bar_style.set_border_width_all(1)
	bar_style.set_corner_radius_all(8)
	bar_style.content_margin_left = 10.0
	bar_style.content_margin_right = 10.0
	bar_style.content_margin_top = 6.0
	bar_style.content_margin_bottom = 6.0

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
	_top_hbox.add_theme_constant_override("separation", 6)
	top_bar.add_child(_top_hbox)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeusUiKit.style_label(_title_lbl, 12, DeusUiKit.C_ACCENT)
	_top_hbox.add_child(_title_lbl)

	_res_lbl = Label.new()
	DeusUiKit.style_label(_res_lbl, 12, DeusUiKit.C_TEXT, false)
	_top_hbox.add_child(_res_lbl)

	# لوحة تبديل الساحة والفصائل المنسدلة (تبدأ مطوية لتجنب حجب ساحة اللعب)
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

	# أزرار الساحة 1 / الساحة 2
	for idx: int in range(2):
		var a_btn := Button.new()
		a_btn.name = "ArenaBtn_%d" % idx
		a_btn.text = "الساحة %d" % (idx + 1)
		a_btn.focus_mode = Control.FOCUS_NONE
		DeusUiKit.style_button(a_btn, 11)
		a_btn.pressed.connect(func() -> void: switch_arena(idx))
		ctrl_h.add_child(a_btn)
		_arena_btns.append(a_btn)

	# تبديل الفصيلين (من الـ 5)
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

	var ctrl_toggle_btn := Button.new()
	ctrl_toggle_btn.name = "ToggleScenarioControlsButton"
	ctrl_toggle_btn.text = "⚙️ الفصائل والساحة ▾"
	ctrl_toggle_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(ctrl_toggle_btn, 11)
	_top_hbox.add_child(ctrl_toggle_btn)

	var info_toggle_btn := Button.new()
	info_toggle_btn.name = "ToggleArenaInfoButton"
	info_toggle_btn.text = "ℹ️ الساحة ▾"
	info_toggle_btn.focus_mode = Control.FOCUS_NONE
	DeusUiKit.style_button(info_toggle_btn, 11)
	_top_hbox.add_child(info_toggle_btn)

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
	pause_menu.call("mount", _top_hbox, null, "صراع الفصائل")

	mission_debrief = DEBRIEF_SCRIPT.new()
	mission_debrief.name = "RTSMissionDebrief"
	add_child(mission_debrief)

	# شريط معلومات الساحة والميكانيكية والأهداف (يبدأ مطويًا ويفتح عبر زر ℹ️ الساحة)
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

	ctrl_toggle_btn.pressed.connect(func() -> void:
		var next_v: bool = not controls_drawer.visible
		controls_drawer.visible = next_v
		if next_v:
			info_bar.visible = false
			info_toggle_btn.text = "ℹ️ الساحة ▾"
		ctrl_toggle_btn.text = "⚙️ الفصائل والساحة ▴" if next_v else "⚙️ الفصائل والساحة ▾"
	)
	info_toggle_btn.pressed.connect(func() -> void:
		var next_v: bool = not info_bar.visible
		info_bar.visible = next_v
		if next_v:
			controls_drawer.visible = false
			ctrl_toggle_btn.text = "⚙️ الفصائل والساحة ▾"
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

	# الشريط السفلي: الإنتاج + التحديد + الإشعارات (يبدأ مطويًا ويفتح عبر زر منسدل)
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

	var prod_toggle_btn := Button.new()
	prod_toggle_btn.name = "ToggleProductionBarButton"
	prod_toggle_btn.text = "🏭 إنتاج الوحدات ▴"
	prod_toggle_btn.focus_mode = Control.FOCUS_NONE
	prod_toggle_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prod_toggle_btn.offset_left = -245.0
	prod_toggle_btn.offset_right = -88.0
	prod_toggle_btn.offset_top = -38.0
	prod_toggle_btn.offset_bottom = -8.0
	DeusUiKit.style_button(prod_toggle_btn, 11)
	prod_toggle_btn.pressed.connect(func() -> void:
		bot_bar.visible = not bot_bar.visible
		prod_toggle_btn.text = "🏭 إنتاج الوحدات ▾" if bot_bar.visible else "🏭 إنتاج الوحدات ▴"
	)
	_hud_root.add_child(prod_toggle_btn)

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
	_status_lbl.text = "سيطر على العقد الـ 3 أو أخضِع مقر المنافس لوضع STANDBY!"
	DeusUiKit.style_label(_status_lbl, 12, DeusUiKit.C_TEXT_DIM)
	row1.add_child(_status_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = "كليك يسار/سحب: تحديد | كليك يمين: مشي (مزدوج: جري سريع) | [R]: تبديل مشي/جري | [E]: البطل (WASD + Alt/R جري + Space قفز + Shift/Ctrl)"
	DeusUiKit.style_label(hint_lbl, 11, DeusUiKit.C_TEXT_DIM)
	bot_v.add_child(hint_lbl)

	_build_victory_panel()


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
	ttl.text = "✅ حُسمت السيطرة التكتيكية على الساحة!"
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
	rot_btn.text = "🎲 إعادة بفصيلين جديدين"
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
	_rival_wave_timer = 16.0 * DIFFICULTY.get_ai_protocol_cooldown_mult()
	_rival_protocol_timer = 18.0 * DIFFICULTY.get_ai_protocol_cooldown_mult()
	if _victory_panel != null:
		_victory_panel.visible = false

	if selection_manager != null:
		selection_manager.selected_units.clear()
		selection_manager.control_groups.clear()

	_clear_layer_immediately(units_layer)
	_clear_layer_immediately(buildings_layer)
	_player_hq = null
	_rival_hq = null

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

	if reactive_bg != null:
		reactive_bg.apply_background_by_id(str(arena_dict.get("bg_id", "cyber_oracle_sanctum")))

	var s_res: Dictionary = REGISTRY.get_starting_resources()
	economy.setup_initial(int(s_res.get("energy", 80)), int(s_res.get("alloys", 320)), true, int(s_res.get("data", 50)))
	economy.call("set_data_income", 1.5)
	arena_mechanics.setup(iso_map, units_layer, economy, arena_id, p_col, r_col)
	if faction_protocol != null:
		faction_protocol.call("configure", player_faction_id, units_layer, buildings_layer, null, rts_camera)
	if cyber_warfare != null:
		cyber_warfare.call("configure", {
			"player_faction": "deus",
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

	# مقرا الفصيلين + منشآت القاعدة المرافقة لكل فصيل
	_player_hq = _spawn_hq(p_fac, "deus", p_col, p_hq_cell, "PlayerHQ")
	var r_hq_cell: Vector2i = anchors["rival_hq"] as Vector2i
	_rival_hq = _spawn_hq(r_fac, "ares", r_col, r_hq_cell, "RivalHQ")
	_rival_hq.connect("hq_standby_reached", _on_rival_hq_standby)
	_spawn_base_buildings(p_fac, "deus", p_col, p_hq_cell, "PlayerBase")
	_spawn_base_buildings(r_fac, "ares", r_col, r_hq_cell, "RivalBase")

	# العقد التكتيكية الثلاث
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
	if reactive_bg != null:
		reactive_bg.bind_targets(rts_camera, hero_node)
	if audio_deck != null:
		audio_deck.bind_stage_signals(null, selection_manager, null, hero_node)

	# فرق البداية للفصيلين
	var p_roster: Array = p_fac.get("roster", []) as Array
	var r_roster: Array = r_fac.get("roster", []) as Array
	var p_spawns: Array = anchors.get("player_spawns", []) as Array
	var r_spawns: Array = anchors.get("rival_spawns", []) as Array
	var starter: Array[Node2D] = []

	for i: int in range(mini(3, p_spawns.size())):
		var spec: Dictionary = p_roster[i % maxi(1, p_roster.size())] as Dictionary
		var u: CharacterBody2D = _spawn_faction_unit(player_faction_id, "deus", spec, p_spawns[i] as Vector2i, "Player_%d" % i)
		if u != null:
			starter.append(u)

	for j: int in range(mini(3, r_spawns.size())):
		var r_spec: Dictionary = r_roster[j % maxi(1, r_roster.size())] as Dictionary
		_spawn_faction_unit(rival_faction_id, "ares", r_spec, r_spawns[j] as Vector2i, "Rival_%d" % j)

	if not starter.is_empty():
		selection_manager.select_units(starter)
		selection_manager.assign_control_group(1)

	_refresh_hud_headers(sc, arena_dict, p_fac, r_fac)
	if offscreen_indicators != null:
		offscreen_indicators.call("configure", rts_camera, units_layer, buildings_layer, "deus")
		offscreen_indicators.call("clear_objective_markers")
		if _rival_hq != null:
			offscreen_indicators.call("set_objective_marker", "rival_hq", _rival_hq, "مقر الخصم", r_col, "🏛", 2)
		for idx_n: int in range(_objective_nodes.size()):
			var nd: Dictionary = _objective_nodes[idx_n]
			offscreen_indicators.call("set_objective_marker", "obj_node_%d" % idx_n, nd.get("world", Vector2.ZERO), "عقدة %d" % (idx_n + 1), Color("#FBBF24"), "◈", 1)
	if radar_widget != null:
		radar_widget.set("iso_map", iso_map)
		radar_widget.set("units_layer", units_layer)
		radar_widget.set("buildings_layer", buildings_layer)
		radar_widget.set("rts_camera", rts_camera)
	if mission_debrief != null:
		mission_debrief.call("configure", "conflict_" + active_scenario_id, units_layer, 300.0)
	if commander_ai != null:
		var obj_pts: Array[Vector2] = []
		for nd_obj: Dictionary in _objective_nodes:
			var wp_obj: Variant = nd_obj.get("world")
			if wp_obj is Vector2:
				obj_pts.append(wp_obj as Vector2)
		commander_ai.call("configure", {
			"faction_id": "ares",
			"doctrine_id": rival_faction_id,
			"ai_profile": REGISTRY.selected_ai_profile,
			"iso_map": iso_map,
			"units_layer": units_layer,
			"buildings_layer": buildings_layer,
			"hq_node": _rival_hq,
			"enemy_hq_node": _player_hq,
			"spawn_cells": r_spawns,
			"objective_positions": obj_pts,
			"roster": r_roster,
			"max_active_units": 6,
			"starting_alloys": 120.0,
			"alloy_income_per_sec": 9.0,
			"spawn_callable": func(spec_d: Dictionary, scell: Vector2i, uname: String) -> CharacterBody2D:
				return _spawn_faction_unit(rival_faction_id, "ares", spec_d, scell, uname),
		})
	_is_rebuilding = false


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


func _spawn_base_buildings(fac: Dictionary, logic_faction: String, accent: Color, hq_cell: Vector2i, prefix: String) -> void:
	var b_list: Array = fac.get("base_buildings", []) as Array
	if b_list.is_empty():
		return
	var tint: Color = Color.from_string(str(fac.get("hq_tint", "#FFFFFF")), Color.WHITE)
	var candidate_offsets: Array[Vector2i] = [
		Vector2i(-2, 0), Vector2i(0, -2), Vector2i(-2, -2),
		Vector2i(2, -1), Vector2i(-1, 2), Vector2i(2, 2),
	]
	var used_idx: int = 0
	for b_path_v: Variant in b_list:
		var b_path: String = str(b_path_v)
		if b_path.is_empty() or not ResourceLoader.exists(b_path):
			continue
		var target_cell: Vector2i = hq_cell
		while used_idx < candidate_offsets.size():
			var cand: Vector2i = hq_cell + candidate_offsets[used_idx]
			used_idx += 1
			if cand != hq_cell and iso_map.is_cell_walkable(cand):
				target_cell = cand
				break
		if target_cell == hq_cell:
			continue
		var b_node := FactionHQNode.new()
		b_node.name = "%s_%d" % [prefix, used_idx]
		b_node.faction_id = logic_faction
		b_node.visual_faction_id = str(fac.get("id", logic_faction))
		b_node.display_name_ar = str(fac.get("code", logic_faction.to_upper()))
		b_node.accent_color = accent
		b_node.sprite_path = b_path
		b_node.sprite_tint = tint
		b_node.sprite_scale_base = 0.17
		b_node.max_sync = 260.0
		b_node.sync_level = 260.0
		b_node.position = iso_map.cell_to_world(target_cell)
		buildings_layer.add_child(b_node)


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
	unit.native_faces_right = true
	unit.sprite_path = str(spec.get("sprite", ""))
	unit.custom_sprite_scale = float(spec.get("sprite_scale", 0.125))
	unit.sprite_offset_y = float(spec.get("offset_y", -20.0))
	unit.position = iso_map.cell_to_world(cell)

	var brain: Node = COMBAT_BRAIN_SCRIPT.new()
	brain.name = "RTSAvatarBrain"
	brain.set("target_buildings", logic_fid == "ares")
	unit.add_child(brain)
	units_layer.add_child(unit)

	# تطبيق الخصائص القتالية الدقيقة بعد _ready() حتى لا يعيد unit_data الكتابة فوقها
	unit.set("max_sync", float(spec.get("max_sync", 110.0)))
	unit.set("sync_level", float(spec.get("max_sync", 110.0)))
	unit.set("attack_range", float(spec.get("attack_range", 240.0)))
	unit.set("attack_disruption", float(spec.get("attack_disruption", 22.0)))
	unit.set("attack_cooldown", float(spec.get("attack_cooldown", 0.85)))

	if logic_fid == "ares":
		var anchors: Dictionary = iso_map.get_arena_anchors()
		var objs: Array = anchors.get("objective_cells", []) as Array
		if not objs.is_empty():
			var fac: Dictionary = REGISTRY.get_faction(rival_faction_id)
			var aggr: float = float(fac.get("aggression", 0.75))
			var guard_cell: Vector2i = objs[randi() % objs.size()] as Vector2i
			if aggr >= 0.85:
				guard_cell = anchors["player_hq"] as Vector2i
			brain.call("issue_move_order", iso_map.cell_to_world(guard_cell))
	return unit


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
	var u: CharacterBody2D = _spawn_faction_unit(player_faction_id, "deus", spec, spawn_cell, "Prod_%d_%d" % [slot_idx, Time.get_ticks_msec()])
	if audio_deck != null:
		audio_deck.play_sfx_at("unit_ready", u.global_position)
	_on_mechanic_alert("✅ تم نشر %s (%s)." % [str(spec.get("label_ar", "")), str(p_fac.get("code", ""))])


func _process(delta: float) -> void:
	if _match_won or _is_rebuilding or iso_map == null:
		return

	# دخل مستمر بسيط للموارد
	_alloy_tick_timer -= delta
	if _alloy_tick_timer <= 0.0:
		_alloy_tick_timer = 1.0
		economy.add_salvage_resources(6, 0)

	# موجات الخصم يديرها RTSCommanderAI عند تفعيله؛ وإلا الموعد التنازلي الاحتياطي
	if commander_ai == null:
		_rival_wave_timer -= delta
		if _rival_wave_timer <= 0.0:
			_rival_wave_timer = 20.0 * DIFFICULTY.get_ai_protocol_cooldown_mult()
			_spawn_rival_wave()

	_rival_protocol_timer -= delta
	if _rival_protocol_timer <= 0.0:
		_rival_protocol_timer = 22.0 * DIFFICULTY.get_ai_protocol_cooldown_mult()
		_trigger_rival_faction_protocol()

	_update_objectives(delta)
	_refresh_live_labels()


func _spawn_rival_wave() -> void:
	var r_units: Array[Node] = get_tree().get_nodes_in_group("faction_ares")
	var active_count: int = 0
	for n: Node in r_units:
		if n is CharacterBody2D and not bool(n.get("is_in_standby")):
			active_count += 1
	if active_count >= 5:
		return
	var r_fac: Dictionary = REGISTRY.get_faction(rival_faction_id)
	var roster: Array = r_fac.get("roster", []) as Array
	if roster.is_empty():
		return
	var anchors: Dictionary = iso_map.get_arena_anchors()
	var r_spawns: Array = anchors.get("rival_spawns", []) as Array
	if r_spawns.is_empty():
		return
	var spec: Dictionary = roster[randi() % roster.size()] as Dictionary
	var scell: Vector2i = r_spawns[randi() % r_spawns.size()] as Vector2i
	_spawn_faction_unit(rival_faction_id, "ares", spec, scell, "Wave_%d" % Time.get_ticks_msec())


func _update_objectives(delta: float) -> void:
	var p_units: Array[Node2D] = []
	var r_units: Array[Node2D] = []
	for ch: Node in units_layer.get_children():
		if not (ch is Node2D) or not is_instance_valid(ch):
			continue
		# تحويل آمن: get() قد يعيد Variant غير قابل لـ bool() مباشرة على كائنات بلا الخاصية
		var standby_v: Variant = ch.get("is_in_standby")
		if standby_v == null or not (standby_v is bool):
			continue
		if bool(standby_v):
			continue
		if str(ch.get("faction_id")) == "deus":
			p_units.append(ch as Node2D)
		elif str(ch.get("faction_id")) == "ares":
			r_units.append(ch as Node2D)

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
			if pu.global_position.distance_to(wp) <= 78.0:
				p_near = true
				break
		for ru: Node2D in r_units:
			if ru.global_position.distance_to(wp) <= 78.0:
				r_near = true
				break
		if p_near and not r_near:
			var prog: float = minf(1.0, float(item.get("progress", 0.0)) + delta * 0.28)
			item["progress"] = prog
			if prog >= 1.0:
				item["captured"] = true
				captured_total += 1
				if offscreen_indicators != null:
					offscreen_indicators.call("remove_objective_marker", "obj_node_%d" % item_idx)
				economy.add_salvage_resources(45, 10)
				_on_mechanic_alert("💠 تم تأمين العقدة التكتيكية (%d/3)!" % captured_total)

	if captured_total >= _objective_nodes.size() and not _objective_nodes.is_empty():
		_trigger_victory("السيطرة الكاملة على العقد الثلاث للساحة!")


func _on_rival_hq_standby(_hq: Node2D) -> void:
	if not _match_won:
		_trigger_victory("تحييد مقر %s وإدخاله وضع المعايرة STANDBY!" % rival_faction_id.to_upper())


func _trigger_rival_faction_protocol() -> int:
	if units_layer == null:
		return 0
	var buffed: int = 0
	for ch: Node in units_layer.get_children():
		if not (ch is Node2D) or not is_instance_valid(ch):
			continue
		var fv: Variant = ch.get("faction_id")
		if fv == null or str(fv) != "ares":
			continue
		var sb_v: Variant = ch.get("is_in_standby")
		if sb_v is bool and bool(sb_v):
			continue
		buffed += 1
		if ch.has_method("repair_sync"):
			ch.call("repair_sync", 22.0 if rival_faction_id == "gaia" else 12.0)
	if buffed > 0:
		_on_mechanic_alert("⚠️ الخصم (%s) فعّل بروتوكوله التكتيكي على %d وحدات!" % [rival_faction_id.to_upper(), buffed])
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
		_victory_desc_lbl.text = "%s\n\n%s ⚔️ %s — %s" % [
			reason_ar,
			player_faction_id.to_upper(),
			rival_faction_id.to_upper(),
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


func _refresh_hud_headers(sc: Dictionary, arena_dict: Dictionary, p_fac: Dictionary, r_fac: Dictionary) -> void:
	_sync_option_buttons()
	if _title_lbl != null:
		_title_lbl.text = "%s | %s (%s ⚔️ %s)" % [
			str(sc.get("title_ar", "")),
			str(arena_dict.get("title_ar", "")),
			str(p_fac.get("code", "")),
			str(r_fac.get("code", "")),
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
		_objectives_lbl.text = "💠 العقد: %d/%d" % [cap, _objective_nodes.size()]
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
	var h: Node2D = hero_bridge.get("hero_node") as Node2D if hero_bridge != null else null
	if h != null and is_instance_valid(h) and bool(h.get("direct_control_active")) and h.has_method("toggle_run_mode"):
		var now_run: bool = bool(h.call("toggle_run_mode"))
		_on_mechanic_alert("🏃 وضع البطل: %s" % ("جري سريع (RUN)" if now_run else "مشي تكتيكي (WALK)"))
		return
	if selection_manager != null and selection_manager.has_method("toggle_run_mode"):
		var units_run: bool = bool(selection_manager.call("toggle_run_mode"))
		_on_mechanic_alert("🏃 وضع الوحدات المحددة: %s" % ("جري سريع (RUN)" if units_run else "مشي تكتيكي (WALK)"))


func _on_mechanic_alert(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
