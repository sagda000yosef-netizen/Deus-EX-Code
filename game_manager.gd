extends Node2D

const UNIT_COST := 100
const LOCAL_SAVE_BACKUP_PATH := "user://local_save_backup.json"
const VEHICLE_TYPES := ["Ambulance", "Police", "Civilian Sedan", "Taxi"]
const ARCHETYPE_KEYS := ["architect", "ghost", "dynamo", "spider", "scorpion"]
const ARCHETYPE_LABELS_AR := [
	"المعماري (The Architect)",
	"الطيف الشبكي (The Ghost)",
	"الدينامو الحركي (The Dynamo)",
	"العنكبوت التكتيكي (The Spider)",
	"العقرب الحارس (The Scorpion)",
]
const ARCHETYPE_LABELS_EN := [
	"The Architect",
	"The Ghost",
	"The Dynamo",
	"The Tactical Spider",
	"The Guardian Scorpion",
]
const ARCHETYPES_JSON_PATH := "res://ai_agents/archetypes/archetypes.json"
const PRISM_MIRROR_SCRIPT := preload("res://arenas/objects/prism_mirror.gd")
const ENERGY_PAD_SCRIPT := preload("res://arenas/objects/energy_pad.gd")
const DATA_NODE_SCRIPT := preload("res://arenas/objects/data_node.gd")
const MATCH_MANAGER_SCRIPT := preload("res://core/match_manager.gd")
const SCOREBOARD_HUD_SCRIPT := preload("res://ui/hud/olympic_scoreboard_hud.gd")
const TACTICAL_DOCK_SCRIPT := preload("res://ui/tactical_dock/tactical_tuning_dock.gd")
const ANALYTICS_LAB_SCRIPT := preload("res://ui/analytics_lab/post_match_analytics_lab.gd")
const SYNTH_AUDIO_SCRIPT := preload("res://core/synth_audio_manager.gd")
const FLOATING_TELEMETRY_SCRIPT := preload("res://ui/hud/floating_telemetry_manager.gd")
const OPERATOR_BOOTH_SCRIPT := preload("res://arenas/objects/operator_command_booth.gd")
const BOTTOM_UPLINK_DECK_SCRIPT := preload("res://ui/hud/bottom_uplink_deck.gd")
const TENNIS_COURT_SCRIPT := preload("res://arenas/stage2_tennis/tennis_court_drawer.gd")
const TENNIS_BALL_SCRIPT := preload("res://arenas/stage2_tennis/cyber_tennis_ball.gd")
const TENNIS_MIRROR_SCRIPT := preload("res://arenas/stage2_tennis/tennis_speed_mirror.gd")
const STADIUM_ENV_SCRIPT := preload("res://arenas/stadium_environment_builder.gd")
const MATCH_SUMMARY_SCENE := preload("res://ui/match_summary/match_summary_popup.tscn")

const MATCH_TARGET_SCORE: int = 100
const MATCH_WIN_XP: int = 120
const STANDBY_KNOCKDOWN_POINTS: int = 25
const TAG_COOLDOWN_SECONDS: float = 3.0
const TEAM1_RING_ENTRY: Vector2 = Vector2(-320.0, 620.0)
const TEAM2_RING_ENTRY: Vector2 = Vector2(320.0, 620.0)
const STAGE_ONE_COURT_BOUNDS: Rect2 = Rect2(-460.0, 410.0, 920.0, 420.0)
const TEAM1_BENCH_SLOTS: Array[Vector2] = [
	Vector2(-910.0, 500.0),
	Vector2(-910.0, 620.0),
	Vector2(-910.0, 740.0),
]
const TEAM2_BENCH_SLOTS: Array[Vector2] = [
	Vector2(910.0, 500.0),
	Vector2(910.0, 620.0),
	Vector2(910.0, 740.0),
]

@export var starting_resources := 500
@export var player_team_id := 0
@export var unit_scene: PackedScene
@export var building_scenes: Array[PackedScene] = []
@export var test_vehicle_scene: PackedScene
@export var test_vehicle_type := "Ambulance"
@export var building_spawn_positions: Array[Vector2] = [
	Vector2(-396.0, 545.0),
	Vector2(396.0, 545.0),
	Vector2(-132.0, 809.0),
]
@export var test_vehicle_position := Vector2(-360.0, 620.0)
@export var prism_spawn_positions: Array[Vector2] = [
	Vector2(0.0, 745.0),
]

var resources: int
var resource_label: Label
var language_button: Button
var archetype_option: OptionButton
var train_button: Button
var upload_agent_button: Button
var tag_switch_button: Button
var next_match_button: Button
var match_info_label: Label
var cloud_status_label: Label
var cloud_login_button: Button
var cloud_save_button: Button
var cloud_load_button: Button
var telemetry_label: Label
var logic_header_label: Label
var logic_hint_label: Label
var barracks: Node2D
var selected_vehicle_type := "Ambulance"
var selected_archetype_key := "architect"
var active_avatar_profile: AvatarProfile
var team_data_points: Dictionary = {0: 0, 1: 0}
var match_round: int = 1
var player_xp: int = 0
var player_level: int = 1
var qualified_for_next_match: bool = false
var _match_over: bool = false
var _last_winning_team: int = 0
var _tag_cooldowns: Dictionary = {0: 0.0, 1: 0.0}
var _last_telemetry_event := ""
var _trained_unit_count := 0
var _pending_cloud_action := ""
var _logic_sliders: Dictionary = {}
var _logic_value_labels: Dictionary = {}
var _logic_name_labels: Dictionary = {}
var _syncing_sliders := false
var _match_manager: MatchManager
var _scoreboard_hud: OlympicScoreboardHUD
var _tactical_dock: TacticalTuningDock
var _analytics_lab: PostMatchAnalyticsLab
var _synth_audio: SynthAudioManager
var _floating_telemetry: FloatingTelemetryManager
var _laptop_console: CanvasLayer
var uplink_deck: BottomUplinkDeck
var player_bot: KineticBot
var upgrade_dock: CanvasLayer
var _left_booth: Node2D
var _right_booth: Node2D
var _stadium_env: Node2D
var active_stage: int = 1
var _stage1_objects: Array[Node] = []
var _stage2_objects: Array[Node] = []


func _ready() -> void:
	add_to_group("game_manager")
	resources = starting_resources
	var loader: Node = get_node_or_null("/root/DataLoader")
	if loader != null and loader.has_method("get_active_player_config"):
		var active_cfg: Variant = loader.call("get_active_player_config", selected_archetype_key)
		if active_cfg is Dictionary and not (active_cfg as Dictionary).is_empty():
			var cfg_dict: Dictionary = active_cfg as Dictionary
			selected_archetype_key = str(cfg_dict.get("id", selected_archetype_key)).to_lower()
			active_avatar_profile = AvatarProfile.from_dict(cfg_dict)
	if active_avatar_profile == null:
		active_avatar_profile = AvatarProfile.load_from_json(ARCHETYPES_JSON_PATH, selected_archetype_key)

	_ensure_navigation_region_polygon()
	_sanitize_stage_one_arena()
	_spawn_arena_objects()
	_spawn_prism_mirrors()
	_spawn_operator_booths()

	_setup_broadcast_match_systems()
	_update_hud()
	_setup_telemetry()
	_setup_firebase()
	_connect_input_hub()
	call_deferred("_setup_tag_team_rosters")


func _exit_tree() -> void:
	_disconnect_input_hub()


func _setup_broadcast_match_systems() -> void:
	_scoreboard_hud = SCOREBOARD_HUD_SCRIPT.new()
	_scoreboard_hud.name = "OlympicScoreboardHUD"
	call_deferred("add_child", _scoreboard_hud)

	_match_manager = MATCH_MANAGER_SCRIPT.new()
	_match_manager.name = "MatchManager"
	call_deferred("add_child", _match_manager)

	_laptop_console = BOTTOM_UPLINK_DECK_SCRIPT.new() as CanvasLayer
	_laptop_console.name = "BottomUplinkDeck"
	uplink_deck = _laptop_console as BottomUplinkDeck
	call_deferred("add_child", _laptop_console)

	_tactical_dock = TACTICAL_DOCK_SCRIPT.new()
	_tactical_dock.name = "TacticalTuningDock"
	upgrade_dock = _tactical_dock
	call_deferred("add_child", _tactical_dock)

	if player_bot == null:
		player_bot = _get_active_fighter(player_team_id)

	if uplink_deck != null:
		# توجيه شريط التحكم دائماً عبر مدير المباراة لضمان التحديث التلقائي مع المقاتل النشط
		uplink_deck.throttle_changed.connect(_on_uplink_throttle_changed)
		uplink_deck.wireless_command_sent.connect(_on_uplink_wireless_command)
		# ربط زر "لابتوب السحابة" بفتح شاشة التعديل وتطوير الكود
		uplink_deck.open_upgrade_dock_requested.connect(_on_open_upgrade_dock_requested)

	_analytics_lab = ANALYTICS_LAB_SCRIPT.new()
	_analytics_lab.name = "PostMatchAnalyticsLab"
	call_deferred("add_child", _analytics_lab)

	var summary_layer: CanvasLayer = CanvasLayer.new()
	summary_layer.name = "MatchSummaryLayer"
	summary_layer.layer = 25
	summary_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var summary_popup: Control = MATCH_SUMMARY_SCENE.instantiate() as Control
	if summary_popup != null:
		summary_layer.add_child(summary_popup)
	call_deferred("add_child", summary_layer)

	_synth_audio = SYNTH_AUDIO_SCRIPT.new()
	_synth_audio.name = "SynthAudioManager"
	call_deferred("add_child", _synth_audio)

	_floating_telemetry = FLOATING_TELEMETRY_SCRIPT.new()
	_floating_telemetry.name = "FloatingTelemetryManager"
	var world_parent: Node = get_parent()
	if world_parent != null:
		world_parent.call_deferred("add_child", _floating_telemetry)
	else:
		call_deferred("add_child", _floating_telemetry)


func _on_uplink_throttle_changed(new_throttle: float) -> void:
	var active_bot: KineticBot = _get_active_fighter(player_team_id)
	if active_bot != null:
		player_bot = active_bot
		active_bot.set_throttle(new_throttle)
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("wireless_command_sent", player_team_id, "THROTTLE %.2fx" % new_throttle)


func _on_uplink_wireless_command(command_name: String) -> void:
	var active_bot: KineticBot = _get_active_fighter(player_team_id)
	if active_bot != null and not _match_over:
		player_bot = active_bot
		active_bot.execute_wireless_command(command_name)
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("wireless_command_sent", player_team_id, command_name.to_upper())


func _on_open_upgrade_dock_requested() -> void:
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("wireless_command_sent", player_team_id, "OPEN_LAB")
	if upgrade_dock != null:
		upgrade_dock.visible = true
		if upgrade_dock.has_method("open_dock"):
			upgrade_dock.call("open_dock")
		get_tree().paused = true


func _unhandled_input(event: InputEvent) -> void:
	var tree: SceneTree = get_tree()
	if _match_over or (tree != null and tree.paused):
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_execute_primary_player_action(get_global_mouse_position())


func _process(delta: float) -> void:
	for t_id: int in [0, 1]:
		var cd: float = float(_tag_cooldowns.get(t_id, 0.0))
		if cd > 0.0:
			_tag_cooldowns[t_id] = maxf(cd - delta, 0.0)

	var active_bot: KineticBot = _get_active_fighter(player_team_id)
	if active_bot != null:
		var hub: Node = get_node_or_null("/root/PlayerInputHub")
		var manual_on: bool = hub == null or bool(hub.get("manual_control_enabled"))
		if active_bot.direct_player_control != manual_on:
			_sync_player_direct_control()
		var move_vec: Vector2 = hub.call("get_move_vector") as Vector2 if (hub != null and manual_on and not _match_over) else Vector2.ZERO
		active_bot.set_direct_movement_input(move_vec)


func _connect_input_hub() -> void:
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub == null:
		return
	if not hub.is_connected("manual_control_changed", _on_manual_control_changed):
		hub.connect("manual_control_changed", _on_manual_control_changed)
	if not hub.is_connected("primary_action_triggered", _on_hub_primary_action):
		hub.connect("primary_action_triggered", _on_hub_primary_action)
	if not hub.is_connected("quick_slot_triggered", _on_hub_quick_slot):
		hub.connect("quick_slot_triggered", _on_hub_quick_slot)
	if not hub.is_connected("throttle_step_triggered", _on_hub_throttle_step):
		hub.connect("throttle_step_triggered", _on_hub_throttle_step)


func _disconnect_input_hub() -> void:
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub == null:
		return
	if hub.is_connected("manual_control_changed", _on_manual_control_changed):
		hub.disconnect("manual_control_changed", _on_manual_control_changed)
	if hub.is_connected("primary_action_triggered", _on_hub_primary_action):
		hub.disconnect("primary_action_triggered", _on_hub_primary_action)
	if hub.is_connected("quick_slot_triggered", _on_hub_quick_slot):
		hub.disconnect("quick_slot_triggered", _on_hub_quick_slot)
	if hub.is_connected("throttle_step_triggered", _on_hub_throttle_step):
		hub.disconnect("throttle_step_triggered", _on_hub_throttle_step)


func _sync_player_direct_control() -> void:
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	var manual_on: bool = hub == null or bool(hub.get("manual_control_enabled"))
	for bot: KineticBot in _get_team_roster(player_team_id):
		bot.direct_player_control = manual_on
	for rival_bot: KineticBot in _get_team_roster(1 - player_team_id):
		rival_bot.direct_player_control = false
	player_bot = _get_active_fighter(player_team_id)


func _on_manual_control_changed(_enabled: bool) -> void:
	_sync_player_direct_control()


func _on_hub_primary_action() -> void:
	_execute_primary_player_action(null)


func _execute_primary_player_action(mouse_world_pos: Variant = null) -> void:
	if _match_over:
		return
	var active_bot: KineticBot = _get_active_fighter(player_team_id)
	if active_bot == null or active_bot.is_in_standby or active_bot.is_benched:
		return
	if active_stage == 2:
		var hub: Node = get_node_or_null("/root/PlayerInputHub")
		var aim_dir: Vector2 = active_bot.get_last_manual_aim()
		if mouse_world_pos is Vector2:
			var delta_p: Vector2 = (mouse_world_pos as Vector2) - active_bot.global_position
			if delta_p.length_squared() > 4.0:
				aim_dir = delta_p.normalized()
		elif hub != null and hub.has_method("get_aim_vector"):
			aim_dir = hub.call("get_aim_vector", aim_dir) as Vector2
		active_bot.trigger_manual_tennis_swing(aim_dir, false)
	else:
		_on_uplink_wireless_command("virtual_weapon_push")


func _on_hub_quick_slot(slot_idx: int) -> void:
	if _match_over:
		return
	var cmd_name: String = ""
	if active_stage == 2:
		match slot_idx:
			1:
				cmd_name = "tennis_smash"
			2:
				cmd_name = "tennis_cross"
			3:
				cmd_name = "tennis_mirror_aim"
			4:
				cmd_name = "virtual_weapon_push"
			5:
				cmd_name = "deploy_light_barrier"
			6:
				cmd_name = "trigger_logic_scramble"
	else:
		match slot_idx:
			1:
				cmd_name = "collect_data"
			2:
				cmd_name = "control_mirror"
			3:
				cmd_name = "recharge_sync"
			4:
				cmd_name = "virtual_weapon_push"
			5:
				cmd_name = "deploy_light_barrier"
			6:
				cmd_name = "trigger_logic_scramble"
	if not cmd_name.is_empty():
		_on_uplink_wireless_command(cmd_name)


func _on_hub_throttle_step(delta_step: float) -> void:
	if uplink_deck != null and uplink_deck.has_method("adjust_throttle_by"):
		uplink_deck.call("adjust_throttle_by", delta_step)


func _find_existing_barracks() -> void:
	barracks = null
	for building in get_tree().get_nodes_in_group("buildings"):
		if (
			is_instance_valid(building)
			and not building.is_queued_for_deletion()
			and building is Node2D
			and building.has_method("get_spawn_position")
			and int(building.get("team_id")) == player_team_id
		):
			barracks = building as Node2D
			return


func _spawn_test_buildings() -> void:
	var world := get_parent() as Node2D
	if world == null:
		push_error("GameManager must be a child of a Node2D world.")
		return

	for index in range(building_scenes.size()):
		var building_scene := building_scenes[index]
		if building_scene == null:
			push_error("Building scene at index %d is not assigned." % index)
			continue

		var building := building_scene.instantiate()
		if not building is StaticBody2D:
			push_error("Test building scenes must have a StaticBody2D root.")
			building.queue_free()
			continue

		var building_body := building as StaticBody2D
		building_body.add_to_group("buildings")
		building_body.add_to_group("navigation_obstacles")
		building_body.y_sort_enabled = true
		building_body.set("team_id", 2 if index == 1 else player_team_id)
		if building_spawn_positions.is_empty():
			push_error("Add at least one building spawn position.")
			building_body.queue_free()
			continue

		var spawn_position := building_spawn_positions[index % building_spawn_positions.size()]
		building_body.position = world.to_local(spawn_position)
		building_body.tree_exited.connect(_on_building_tree_exited)
		if (
			building_body.has_method("get_spawn_position")
			and int(building_body.get("team_id")) == player_team_id
			and barracks == null
		):
			barracks = building_body
		world.call_deferred("add_child", building_body)

	_refresh_navigation_after_spawns()


func _on_building_tree_exited() -> void:
	if not is_inside_tree():
		return
	_find_existing_barracks()
	_update_hud()
	_refresh_navigation_after_spawns()


func _ensure_navigation_region_polygon(arena_rect: Rect2 = Rect2(Vector2(60.0, 60.0), Vector2(1030.0, 520.0))) -> void:
	var world: Node = get_parent()
	if world == null:
		return

	var nav_regions: Array[Node] = world.find_children("*", "NavigationRegion2D", true, false)
	for node: Node in nav_regions:
		if not (node is NavigationRegion2D):
			continue
		var nav_region: NavigationRegion2D = node as NavigationRegion2D
		if nav_region.navigation_polygon == null or nav_region.navigation_polygon.get_outline_count() == 0:
			var poly: NavigationPolygon = NavigationPolygon.new()
			poly.agent_radius = 18.0
			poly.add_outline(
				PackedVector2Array([
					arena_rect.position,
					Vector2(arena_rect.end.x, arena_rect.position.y),
					arena_rect.end,
					Vector2(arena_rect.position.x, arena_rect.end.y),
				])
			)
			NavigationServer2D.bake_from_source_geometry_data(poly, NavigationMeshSourceGeometryData2D.new())
			nav_region.navigation_polygon = poly


func _sanitize_stage_one_arena() -> void:
	var world: Node2D = get_parent() as Node2D
	if world == null:
		return

	var legacy_names: Array[String] = [
		"CivilianCar1", "CivilianCar2", "Taxi1", "Taxi2", "Taxi3",
		"Cave", "ResourceNode", "selection_box"
	]
	for child: Node in world.get_children():
		if not is_instance_valid(child):
			continue
		var cname: String = str(child.name)
		if (
			legacy_names.has(cname)
			or cname.begins_with("CivilianCar")
			or cname.begins_with("Taxi")
			or child.get("auto_patrol") == true
			or child.is_in_group("buildings")
		):
			child.process_mode = Node.PROCESS_MODE_DISABLED
			if child is CanvasItem:
				(child as CanvasItem).visible = false
			if child is CollisionObject2D:
				(child as CollisionObject2D).collision_layer = 0
				(child as CollisionObject2D).collision_mask = 0
			for grp: StringName in child.get_groups():
				child.remove_from_group(grp)

	# Configure PlayerUnit (Team 0 - Horizon Cyan) and EnemyUnit (Team 1 - Solar Coral)
	var p_bot: KineticBot = world.get_node_or_null("PlayerUnit") as KineticBot
	if p_bot != null:
		player_bot = p_bot
		player_bot.team_id = 0
		player_bot.is_player_controlled_ai = true
		player_bot.navigation_bounds = STAGE_ONE_COURT_BOUNDS
		player_bot.set("archetype_id", selected_archetype_key)
		player_bot.avatar_id = selected_archetype_key
		player_bot.position = world.to_local(TEAM1_RING_ENTRY)
		if active_avatar_profile != null:
			var p_brain: Node = player_bot.get_node_or_null("AgentBrain")
			if p_brain != null:
				p_brain.set("archetype_key", selected_archetype_key)
				p_brain.call("set_avatar_profile", active_avatar_profile)
			else:
				player_bot.apply_avatar_profile(active_avatar_profile)

	var rival_bot: KineticBot = world.get_node_or_null("EnemyUnit") as KineticBot
	if rival_bot != null:
		rival_bot.team_id = 1
		rival_bot.is_player_controlled_ai = false
		rival_bot.navigation_bounds = STAGE_ONE_COURT_BOUNDS
		rival_bot.set("archetype_id", "dynamo")
		rival_bot.avatar_id = "dynamo"
		rival_bot.position = world.to_local(TEAM2_RING_ENTRY)
		var rival_profile: AvatarProfile = AvatarProfile.load_from_json(ARCHETYPES_JSON_PATH, "dynamo")
		if rival_profile != null:
			var r_brain: Node = rival_bot.get_node_or_null("AgentBrain")
			if r_brain != null:
				r_brain.set("archetype_key", "dynamo")
				r_brain.call("set_avatar_profile", rival_profile)
			else:
				rival_bot.apply_avatar_profile(rival_profile)

	_refresh_navigation_after_spawns()


func _spawn_arena_objects() -> void:
	var world: Node2D = get_parent() as Node2D
	if world == null:
		return

	# Clean Stage 1: 1 Center Energy Pad + 2 Data Nodes
	var center_pad: Area2D = ENERGY_PAD_SCRIPT.new()
	center_pad.name = "CenterEnergyPad"
	center_pad.position = world.to_local(Vector2(0.0, 620.0))
	world.call_deferred("add_child", center_pad)
	_stage1_objects.append(center_pad)

	var stage_data_positions: Array[Vector2] = [
		Vector2(-190.0, 500.0),
		Vector2(190.0, 500.0),
	]
	for i: int in range(stage_data_positions.size()):
		var gyro_node: Area2D = DATA_NODE_SCRIPT.new()
		gyro_node.name = "GyroDataNode%d" % (i + 1)
		gyro_node.position = world.to_local(stage_data_positions[i])
		world.call_deferred("add_child", gyro_node)
		_stage1_objects.append(gyro_node)


func _spawn_prism_mirrors() -> void:
	var world: Node2D = get_parent() as Node2D
	if world == null:
		return

	# Clean Stage 1: 1 Prism Mirror
	var prism: Area2D = PRISM_MIRROR_SCRIPT.new() as Area2D
	prism.name = "PrismMirror1"
	var mirror_pos: Vector2 = prism_spawn_positions[0] if not prism_spawn_positions.is_empty() else Vector2(0.0, 745.0)
	prism.position = world.to_local(mirror_pos)
	world.call_deferred("add_child", prism)
	_stage1_objects.append(prism)


func _spawn_operator_booths() -> void:
	var world: Node2D = get_parent() as Node2D
	if world == null:
		return

	_left_booth = OPERATOR_BOOTH_SCRIPT.new() as Node2D
	_left_booth.name = "PlayerOperatorBooth"
	_left_booth.set("team_id", 0)
	_left_booth.set("is_left_side", true)
	_left_booth.set("booth_label", "PLAYER • LAPTOP UPLINK")
	_left_booth.position = world.to_local(Vector2(-555.0, 620.0))
	world.call_deferred("add_child", _left_booth)

	_right_booth = OPERATOR_BOOTH_SCRIPT.new() as Node2D
	_right_booth.name = "RivalOperatorBooth"
	_right_booth.set("team_id", 1)
	_right_booth.set("is_left_side", false)
	_right_booth.set("booth_label", "RIVAL • AI OPERATOR")
	_right_booth.position = world.to_local(Vector2(555.0, 620.0))
	world.call_deferred("add_child", _right_booth)

	_stadium_env = STADIUM_ENV_SCRIPT.new() as Node2D
	_stadium_env.name = "StadiumEnvironmentBuilder"
	_stadium_env.position = world.to_local(Vector2(-576.0, 296.0))
	world.call_deferred("add_child", _stadium_env)


func toggle_arena_stage() -> int:
	if active_stage == 1:
		activate_stage_2_tennis()
	else:
		activate_stage_1()
	return active_stage


func _clear_stage_nodes(nodes_list: Array[Node]) -> void:
	for node: Node in nodes_list:
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			for grp: StringName in node.get_groups():
				node.remove_from_group(grp)
			node.queue_free()
	nodes_list.clear()


func activate_stage_2_tennis() -> void:
	var world: Node2D = get_parent() as Node2D
	if world == null:
		return

	active_stage = 2
	_match_over = false
	_clear_stage_nodes(_stage1_objects)
	_clear_stage_nodes(_stage2_objects)

	var terrain: Node = world.get_node_or_null("Terrain")
	if terrain is CanvasItem:
		(terrain as CanvasItem).visible = false

	# Ensure navigation covers Stage 2 Cyber-Tennis Court rect
	_ensure_navigation_region_polygon(Rect2(Vector2(60.0, 60.0), Vector2(1030.0, 520.0)))

	var court: Node2D = TENNIS_COURT_SCRIPT.new() as Node2D
	court.name = "TennisCourtDrawer"
	world.add_child(court)
	_stage2_objects.append(court)

	var ball: CharacterBody2D = TENNIS_BALL_SCRIPT.new() as CharacterBody2D
	ball.name = "CyberTennisBall"
	world.add_child(ball)
	_stage2_objects.append(ball)

	var mirror_positions: Array[Vector2] = [Vector2(576.0, 175.0), Vector2(576.0, 465.0)]
	for i: int in range(mirror_positions.size()):
		var t_mirror: Area2D = TENNIS_MIRROR_SCRIPT.new() as Area2D
		t_mirror.name = "TennisSpeedMirror%d" % (i + 1)
		t_mirror.position = world.to_local(mirror_positions[i])
		t_mirror.set("current_mode", i % 2)
		world.add_child(t_mirror)
		_stage2_objects.append(t_mirror)

	# Frame Camera2D dead-center on Tennis Court (576, 320) & external booths
	var cam: Camera2D = world.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.set("bounds", Rect2(Vector2(-260.0, -90.0), Vector2(1672.0, 820.0)))
		cam.position = Vector2(576.0, 320.0)
		cam.zoom = Vector2(0.84, 0.84)
		cam.set("target_zoom", Vector2(0.84, 0.84))

	# Position external Engineer Operator Booths outside Left & Right Baselines
	if is_instance_valid(_left_booth):
		_left_booth.position = world.to_local(Vector2(-12.0, 320.0))
	if is_instance_valid(_right_booth):
		_right_booth.position = world.to_local(Vector2(1164.0, 320.0))
	if is_instance_valid(_stadium_env):
		_stadium_env.position = world.to_local(Vector2.ZERO)

	# Configure Player (Team 0 Left Half) & Rival (Team 1 Right Half) for Cyber-Tennis
	var left_bounds: Rect2 = Rect2(Vector2(76.0, 76.0), Vector2(484.0, 488.0))
	var right_bounds: Rect2 = Rect2(Vector2(592.0, 76.0), Vector2(484.0, 488.0))
	for bot: KineticBot in _get_team_roster(0):
		bot.stop_movement()
		bot.global_position = Vector2(175.0, 320.0)
		bot.navigation_bounds = left_bounds
		bot.speed_multiplier = 2.6
		bot.is_in_standby = false
		bot.set_sync_level(bot.max_sync)
		bot.set_tennis_baton_enabled(true)
		var p_brain: Node = bot.get_node_or_null("AgentBrain")
		if p_brain != null:
			p_brain.set("brain_enabled", true)
			if p_brain.has_method("set_tennis_reflex_mode"):
				p_brain.call("set_tennis_reflex_mode", true)

	for bot: KineticBot in _get_team_roster(1):
		bot.stop_movement()
		bot.global_position = Vector2(977.0, 320.0)
		bot.navigation_bounds = right_bounds
		bot.speed_multiplier = 2.6
		bot.is_in_standby = false
		bot.set_sync_level(bot.max_sync)
		bot.set_tennis_baton_enabled(true)
		var r_brain: Node = bot.get_node_or_null("AgentBrain")
		if r_brain != null:
			r_brain.set("brain_enabled", true)
			if r_brain.has_method("set_tennis_reflex_mode"):
				r_brain.call("set_tennis_reflex_mode", true)

	team_data_points = {0: 0, 1: 0}
	if _match_manager != null:
		_match_manager.start_match()
	_sync_player_direct_control()

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("wireless_command_sent", 0, "STAGE 2: CYBER-TENNIS")
		bus.emit_signal("world_feedback_requested", Vector2(576.0, 220.0), "🎾 STAGE 2: CYBER-TENNIS!", Color("#CCFF00"), "match_whistle")


func activate_stage_1() -> void:
	var world: Node2D = get_parent() as Node2D
	if world == null:
		return

	active_stage = 1
	_match_over = false
	_clear_stage_nodes(_stage2_objects)
	_clear_stage_nodes(_stage1_objects)

	var terrain: Node = world.get_node_or_null("Terrain")
	if terrain is CanvasItem:
		(terrain as CanvasItem).visible = true

	var cam: Camera2D = world.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.set("bounds", Rect2(-1400.0, -100.0, 2800.0, 1500.0))
		cam.position = Vector2(0.0, 620.0)
		cam.zoom = Vector2(0.85, 0.85)
		cam.set("target_zoom", Vector2(0.85, 0.85))

	if is_instance_valid(_left_booth):
		_left_booth.position = world.to_local(Vector2(-555.0, 620.0))
	if is_instance_valid(_right_booth):
		_right_booth.position = world.to_local(Vector2(555.0, 620.0))
	if is_instance_valid(_stadium_env):
		_stadium_env.position = world.to_local(Vector2(-576.0, 296.0))

	for t_id: int in [0, 1]:
		var entry: Vector2 = TEAM1_RING_ENTRY if t_id == 0 else TEAM2_RING_ENTRY
		for bot: KineticBot in _get_team_roster(t_id):
			bot.stop_movement()
			bot.global_position = entry
			bot.navigation_bounds = STAGE_ONE_COURT_BOUNDS
			bot.speed_multiplier = 1.0
			bot.is_in_standby = false
			bot.set_sync_level(bot.max_sync)
			bot.set_tennis_baton_enabled(false)
			var brain: Node = bot.get_node_or_null("AgentBrain")
			if brain != null:
				brain.set("brain_enabled", true)
				if brain.has_method("set_tennis_reflex_mode"):
					brain.call("set_tennis_reflex_mode", false)

	_spawn_arena_objects()
	_spawn_prism_mirrors()
	team_data_points = {0: 0, 1: 0}
	if _match_manager != null:
		_match_manager.start_match()
	_sync_player_direct_control()
	_sync_player_direct_control()

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("wireless_command_sent", 0, "STAGE 1: CLEAN ARENA")


func _spawn_test_vehicle() -> void:
	if test_vehicle_scene == null:
		push_warning("Starter bot scene is not assigned.")
		return

	var bot := test_vehicle_scene.instantiate()
	if not bot is CharacterBody2D or not bot.has_method("move_to"):
		push_error("Starter bot scene must have a CharacterBody2D root with move_to().")
		bot.queue_free()
		return

	var bot_body := bot as CharacterBody2D
	bot_body.add_to_group("selectable")
	bot_body.set("team_id", player_team_id)
	bot_body.set("is_player_controlled_ai", true)
	bot_body.set("archetype_id", selected_archetype_key)
	bot_body.set("vehicle_type", test_vehicle_type)
	var chosen_profile := active_avatar_profile
	if chosen_profile != null:
		bot_body.set("unit_color", chosen_profile.get_primary_color(Color(0.0, 0.898, 1.0)))
		if bot_body.has_method("apply_avatar_profile"):
			bot_body.ready.connect(
				func() -> void:
					bot_body.call("apply_avatar_profile", chosen_profile),
				CONNECT_ONE_SHOT
			)
	var world := get_parent() as Node2D
	if world == null:
		push_error("GameManager must be a child of a Node2D world.")
		bot_body.free()
		return

	bot_body.position = world.to_local(test_vehicle_position)
	world.call_deferred("add_child", bot_body)


func _refresh_navigation_after_spawns() -> void:
	var world := get_parent()
	if world == null:
		return

	for navigation_region in world.find_children("*", "NavigationRegion2D", true, false):
		if navigation_region.has_method("_build_navigation_polygon"):
			navigation_region.call_deferred("_build_navigation_polygon")


func add_resources(amount: int) -> void:
	if amount <= 0:
		push_warning("يجب أن تكون كمية الموارد المضافة أكبر من صفر.")
		return

	resources += amount
	_update_hud()


func train_unit() -> void:
	if not is_instance_valid(barracks):
		_find_existing_barracks()
	if not is_instance_valid(barracks):
		push_warning("لا توجد ثكنة صديقة لإنتاج الوحدات.")
		_update_hud()
		return
	if resources < UNIT_COST:
		push_warning("الموارد غير كافية لإنتاج وحدة.")
		return
	if unit_scene == null:
		push_error("لم يتم تعيين مشهد الوحدة في مدير اللعبة.")
		return

	var unit := unit_scene.instantiate()
	if not unit is CharacterBody2D or not unit.has_method("move_to"):
		push_error("يجب أن يكون مشهد الإنتاج مبنيًا على سكريبت Unit.")
		unit.queue_free()
		return

	var spawned_unit := unit as CharacterBody2D
	spawned_unit.set("team_id", player_team_id)
	spawned_unit.set("is_player_controlled_ai", true)
	spawned_unit.set("archetype_id", selected_archetype_key)
	spawned_unit.set("avatar_id", selected_archetype_key)
	var chosen_profile := active_avatar_profile
	var profile_color := chosen_profile.get_primary_color(Color(0.0, 0.898, 1.0)) if chosen_profile != null else Color(0.0, 0.898, 1.0)
	spawned_unit.set("unit_color", profile_color)
	spawned_unit.set("vehicle_type", selected_vehicle_type)
	var has_active_fighter: bool = _get_active_fighter(player_team_id) != null
	var bench_slot: Vector2 = _get_bench_slot(player_team_id, _get_team_roster(player_team_id).size())
	spawned_unit.ready.connect(
		func() -> void:
			if chosen_profile != null and spawned_unit.has_method("apply_avatar_profile"):
				spawned_unit.call("apply_avatar_profile", chosen_profile)
			if has_active_fighter and spawned_unit.has_method("set_benched"):
				spawned_unit.call("set_benched", true, bench_slot),
		CONNECT_ONE_SHOT
	)
	var world := get_parent() as Node2D
	if world == null:
		push_error("GameManager must be a child of a Node2D world.")
		spawned_unit.free()
		return

	var spawn_pos: Vector2 = bench_slot if has_active_fighter else TEAM1_RING_ENTRY
	_trained_unit_count += 1
	spawned_unit.position = world.to_local(spawn_pos)
	world.call_deferred("add_child", spawned_unit)

	resources -= UNIT_COST
	_update_hud()
	_update_tag_hud_state()


func _create_hud() -> void:
	var canvas_layer := CanvasLayer.new()
	call_deferred("add_child", canvas_layer)

	language_button = Button.new()
	language_button.position = Vector2(20.0, 50.0)
	language_button.pressed.connect(_on_language_button_pressed)
	canvas_layer.call_deferred("add_child", language_button)

	resource_label = Label.new()
	resource_label.position = Vector2(20.0, 122.0)
	resource_label.add_theme_font_size_override("font_size", 18)
	canvas_layer.call_deferred("add_child", resource_label)

	archetype_option = OptionButton.new()
	archetype_option.position = Vector2(20.0, 152.0)
	for archetype_label in ARCHETYPE_LABELS_AR:
		archetype_option.add_item(archetype_label)
	archetype_option.item_selected.connect(_on_archetype_selected)
	canvas_layer.call_deferred("add_child", archetype_option)

	train_button = Button.new()
	train_button.position = Vector2(20.0, 186.0)
	train_button.pressed.connect(train_unit)
	canvas_layer.call_deferred("add_child", train_button)

	upload_agent_button = Button.new()
	upload_agent_button.position = Vector2(170.0, 186.0)
	upload_agent_button.pressed.connect(_on_upload_agent_pressed)
	canvas_layer.call_deferred("add_child", upload_agent_button)

	tag_switch_button = Button.new()
	tag_switch_button.position = Vector2(20.0, 222.0)
	tag_switch_button.pressed.connect(_on_tag_switch_pressed)
	canvas_layer.call_deferred("add_child", tag_switch_button)

	next_match_button = Button.new()
	next_match_button.position = Vector2(195.0, 222.0)
	next_match_button.disabled = true
	next_match_button.pressed.connect(start_next_match)
	canvas_layer.call_deferred("add_child", next_match_button)

	match_info_label = Label.new()
	match_info_label.position = Vector2(20.0, 260.0)
	match_info_label.add_theme_font_size_override("font_size", 14)
	match_info_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	canvas_layer.call_deferred("add_child", match_info_label)

	cloud_status_label = Label.new()
	cloud_status_label.position = Vector2(20.0, 288.0)
	cloud_status_label.add_theme_font_size_override("font_size", 14)
	cloud_status_label.text = "Firebase: جاري التهيئة..."
	canvas_layer.call_deferred("add_child", cloud_status_label)

	var cloud_buttons := HBoxContainer.new()
	cloud_buttons.position = Vector2(20.0, 314.0)
	cloud_buttons.add_theme_constant_override("separation", 8)
	canvas_layer.call_deferred("add_child", cloud_buttons)

	cloud_login_button = Button.new()
	cloud_login_button.pressed.connect(_on_cloud_login_pressed)
	cloud_buttons.add_child(cloud_login_button)

	cloud_save_button = Button.new()
	cloud_save_button.pressed.connect(save_game_to_cloud)
	cloud_buttons.add_child(cloud_save_button)

	cloud_load_button = Button.new()
	cloud_load_button.pressed.connect(load_game_from_cloud)
	cloud_buttons.add_child(cloud_load_button)

	telemetry_label = Label.new()
	telemetry_label.position = Vector2(20.0, 352.0)
	telemetry_label.add_theme_font_size_override("font_size", 14)
	telemetry_label.add_theme_color_override("font_color", Color(0.55, 0.94, 1.0))
	canvas_layer.call_deferred("add_child", telemetry_label)

	_create_logic_panel(canvas_layer)
	_apply_language()


func _create_logic_panel(canvas_layer: CanvasLayer) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -332.0
	panel.offset_top = 126.0
	panel.offset_right = -16.0
	panel.offset_bottom = 464.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.14, 0.88)
	style.border_color = Color(0.0, 0.88, 1.0, 0.75)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	canvas_layer.call_deferred("add_child", panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	logic_header_label = Label.new()
	logic_header_label.add_theme_font_size_override("font_size", 15)
	logic_header_label.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	vbox.add_child(logic_header_label)

	logic_hint_label = Label.new()
	logic_hint_label.add_theme_font_size_override("font_size", 11)
	logic_hint_label.add_theme_color_override("font_color", Color(0.75, 0.84, 0.95))
	vbox.add_child(logic_hint_label)

	var specs := [
		{"key": "capture_data_node", "label_ar": "جمع البيانات", "label_en": "Data Capture", "min": 0.0, "max": 1.0, "step": 0.05, "is_threshold": false},
		{"key": "control_prism_mirrors", "label_ar": "مرايا المنشور", "label_en": "Prism Mirrors", "min": 0.0, "max": 1.0, "step": 0.05, "is_threshold": false},
		{"key": "maintain_energy_balance", "label_ar": "توازن التزامن", "label_en": "Energy Balance", "min": 0.0, "max": 1.0, "step": 0.05, "is_threshold": false},
		{"key": "disrupt_opponent", "label_ar": "تشويش المنافس", "label_en": "Disrupt Rival", "min": 0.0, "max": 1.0, "step": 0.05, "is_threshold": false},
		{"key": "evade_crowded_zones", "label_ar": "المراوغة والأمان", "label_en": "Evade Hazard", "min": 0.0, "max": 1.0, "step": 0.05, "is_threshold": false},
		{"key": "critical_sync_retreat_pct", "label_ar": "عتبة الشحن %", "label_en": "Retreat Sync %", "min": 10.0, "max": 60.0, "step": 5.0, "is_threshold": true},
	]

	for spec in specs:
		var key := str(spec["key"])
		var is_threshold := bool(spec["is_threshold"])

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		vbox.add_child(row)

		var lbl := Label.new()
		lbl.set_meta("label_ar", str(spec["label_ar"]))
		lbl.set_meta("label_en", str(spec["label_en"]))
		lbl.custom_minimum_size = Vector2(118.0, 0.0)
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)
		_logic_name_labels[key] = lbl

		var slider := HSlider.new()
		slider.min_value = float(spec["min"])
		slider.max_value = float(spec["max"])
		slider.step = float(spec["step"])
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(118.0, 18.0)
		row.add_child(slider)

		var val_lbl := Label.new()
		val_lbl.custom_minimum_size = Vector2(42.0, 0.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(val_lbl)

		_logic_sliders[key] = slider
		_logic_value_labels[key] = val_lbl
		slider.value_changed.connect(
			func(new_val: float) -> void:
				_on_logic_slider_changed(key, new_val, is_threshold)
		)

	_sync_logic_sliders()


func _sync_logic_sliders() -> void:
	if active_avatar_profile == null:
		return
	_syncing_sliders = true
	for key in _logic_sliders.keys():
		var slider := _logic_sliders[key] as HSlider
		var val_lbl := _logic_value_labels[key] as Label
		var val := 0.0
		if key == "critical_sync_retreat_pct":
			val = active_avatar_profile.get_threshold(key, 30.0)
			if val_lbl != null:
				val_lbl.text = "%d%%" % roundi(val)
		else:
			val = active_avatar_profile.get_weight(key, 0.5)
			if val_lbl != null:
				val_lbl.text = "%.2f" % val
		if slider != null:
			slider.value = val
	_syncing_sliders = false


func _on_logic_slider_changed(key: String, new_val: float, is_threshold: bool) -> void:
	if _syncing_sliders or active_avatar_profile == null:
		return

	var val_lbl: Label = _logic_value_labels.get(key)
	if is_threshold:
		active_avatar_profile.tactical_thresholds[key] = new_val
		if val_lbl != null:
			val_lbl.text = "%d%%" % roundi(new_val)
	else:
		active_avatar_profile.priority_weights[key] = new_val
		if val_lbl != null:
			val_lbl.text = "%.2f" % new_val

	_broadcast_profile_to_team()
	_last_telemetry_event = "Logic updated: %s = %.2f" % [key, new_val]
	_refresh_telemetry_label()


func _broadcast_profile_to_team() -> void:
	if active_avatar_profile == null:
		return
	for bot in get_tree().get_nodes_in_group("kinetic_bots"):
		if not is_instance_valid(bot):
			continue
		if int(bot.get("team_id")) != player_team_id or bot.get("auto_patrol") == true or bot.get("is_benched") == true:
			continue
		if bot.has_method("apply_avatar_profile"):
			bot.call("apply_avatar_profile", active_avatar_profile)


func _on_archetype_selected(index: int) -> void:
	selected_archetype_key = ARCHETYPE_KEYS[index]
	active_avatar_profile = AvatarProfile.load_from_json(ARCHETYPES_JSON_PATH, selected_archetype_key)
	_sync_logic_sliders()
	_broadcast_profile_to_team()
	_last_telemetry_event = "Profile: %s" % active_avatar_profile.avatar_name
	_refresh_telemetry_label()


func _on_upload_agent_pressed() -> void:
	var firebase := _get_firebase()
	var bridge := get_node_or_null("/root/FirebaseBridge")
	if bridge == null:
		_set_cloud_status("FirebaseBridge autoload is missing.")
		return

	if active_avatar_profile == null:
		active_avatar_profile = AvatarProfile.load_from_json(ARCHETYPES_JSON_PATH, selected_archetype_key)

	var player_id := ""
	if firebase != null:
		player_id = str(firebase.get("user_id")).strip_edges()
	if player_id.is_empty():
		player_id = "architect_local_01"

	_set_cloud_status("Uploading %s..." % active_avatar_profile.avatar_name)
	if not bridge.is_connected("agent_uploaded", _on_cloud_agent_uploaded):
		bridge.connect("agent_uploaded", _on_cloud_agent_uploaded)
	bridge.call("upload_player_agent", player_id, active_avatar_profile.to_dict())


func _on_cloud_agent_uploaded(success: bool) -> void:
	if success:
		_set_cloud_status("Agent uploaded to cloud (%s)" % selected_archetype_key)
	else:
		_set_cloud_status("Agent upload failed")


func _setup_telemetry() -> void:
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus == null:
		return
	bus.connect("score_updated", _on_telemetry_score_updated)
	bus.connect("data_node_captured", _on_telemetry_data_captured)
	bus.connect("unit_entered_standby", _on_telemetry_standby)
	bus.connect("avatar_decision_made", _on_telemetry_decision)
	bus.connect("unit_recalibrated", _on_telemetry_recalibrated)
	bus.connect("gadget_activated", _on_telemetry_gadget)
	bus.connect("language_changed", _on_language_changed)
	bus.connect("player_agent_deployed", _on_player_agent_deployed)


func _on_player_agent_deployed(custom_config: Dictionary) -> void:
	if custom_config.is_empty():
		return
	var deployed_id: String = str(custom_config.get("id", selected_archetype_key)).strip_edges().to_lower()
	if not deployed_id.is_empty():
		selected_archetype_key = deployed_id
		if archetype_option != null:
			var idx: int = ARCHETYPE_KEYS.find(selected_archetype_key)
			if idx >= 0:
				archetype_option.select(idx)
	active_avatar_profile = AvatarProfile.from_dict(custom_config)
	_sync_logic_sliders()
	_last_telemetry_event = ("تم اعتماد الوكيل: %s" if _is_arabic() else "Deployed AI: %s") % selected_archetype_key
	_update_tag_hud_state()
	_refresh_telemetry_label()


func _on_language_button_pressed() -> void:
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.call("toggle_language")


func _on_language_changed(_lang: String) -> void:
	_apply_language()


func _is_arabic() -> bool:
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	return bus == null or bool(bus.call("is_arabic"))


func _apply_language() -> void:
	var is_ar: bool = _is_arabic()

	if language_button != null:
		language_button.text = "🌐 English" if is_ar else "🌐 العربية"

	if archetype_option != null:
		var labels: Array = ARCHETYPE_LABELS_AR if is_ar else ARCHETYPE_LABELS_EN
		for i in range(mini(archetype_option.item_count, labels.size())):
			archetype_option.set_item_text(i, str(labels[i]))

	if train_button != null:
		train_button.text = ("نشر بوت (%d)" if is_ar else "Deploy Bot (%d)") % UNIT_COST
	if upload_agent_button != null:
		upload_agent_button.text = "رفع الوكيل" if is_ar else "Upload Agent"
	if cloud_login_button != null:
		cloud_login_button.text = "دخول سحابي" if is_ar else "Cloud Login"
	if cloud_save_button != null:
		cloud_save_button.text = "حفظ سحابي" if is_ar else "Cloud Save"
	if cloud_load_button != null:
		cloud_load_button.text = "تحميل سحابي" if is_ar else "Cloud Load"

	if logic_header_label != null:
		logic_header_label.text = "مصفوفة منطق الذكاء (تعديل حي)" if is_ar else "AI Logic Matrix (Live Tuning)"
	if logic_hint_label != null:
		logic_hint_label.text = "عدّل الأوزان لإعادة برمجة الفريق 1 فوراً:" if is_ar else "Tune weights to reprogram Team 1 bots live:"

	for key in _logic_name_labels.keys():
		var lbl: Label = _logic_name_labels[key] as Label
		if lbl != null:
			lbl.text = str(lbl.get_meta("label_ar" if is_ar else "label_en", key))

	_update_hud()
	_update_tag_hud_state()
	_refresh_telemetry_label()


func _setup_tag_team_rosters() -> void:
	if not is_inside_tree():
		return

	_assign_ring_and_benches()
	_sync_player_direct_control()
	if _match_manager != null:
		_match_manager.start_match()
	_update_tag_hud_state()


func _assign_ring_and_benches() -> void:
	for t_id: int in [0, 1]:
		var roster: Array[KineticBot] = _get_team_roster(t_id)
		var ring_entry: Vector2 = TEAM1_RING_ENTRY if t_id == 0 else TEAM2_RING_ENTRY
		for i: int in range(roster.size()):
			var bot: KineticBot = roster[i]
			bot.is_player_controlled_ai = (t_id == player_team_id)
			bot.navigation_bounds = STAGE_ONE_COURT_BOUNDS
			if i == 0:
				bot.set_benched(false, Vector2.ZERO, ring_entry)
			else:
				for grp: StringName in bot.get_groups():
					bot.remove_from_group(grp)
				bot.queue_free()


func _get_team_roster(team_id: int) -> Array[KineticBot]:
	var roster: Array[KineticBot] = []
	for node: Node in get_tree().get_nodes_in_group("kinetic_bots"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if not node is KineticBot:
			continue
		var bot: KineticBot = node as KineticBot
		if bot.team_id == team_id and bot.get("auto_patrol") != true:
			roster.append(bot)
	return roster


func _get_active_fighter(team_id: int) -> KineticBot:
	for bot: KineticBot in _get_team_roster(team_id):
		if not bot.is_benched:
			return bot
	return null


func _get_benched_fighters(team_id: int, include_standby: bool = false) -> Array[KineticBot]:
	var bench: Array[KineticBot] = []
	for bot: KineticBot in _get_team_roster(team_id):
		if not bot.is_benched:
			continue
		if not include_standby and bot.is_in_standby:
			continue
		bench.append(bot)
	bench.sort_custom(
		func(a: KineticBot, b: KineticBot) -> bool:
			return a.sync_level > b.sync_level
	)
	return bench


func _get_bench_slot(team_id: int, slot_index: int) -> Vector2:
	var slots: Array[Vector2] = TEAM1_BENCH_SLOTS if team_id == 1 else TEAM2_BENCH_SLOTS
	var base: Vector2 = slots[slot_index % slots.size()]
	var stack_offset: int = int(float(slot_index) / float(slots.size()))
	return base + Vector2(-70.0 * stack_offset if team_id == 1 else 70.0 * stack_offset, 0.0)


func _on_tag_switch_pressed() -> void:
	tag_switch_team(player_team_id)


func tag_switch_team(
	team_id: int,
	preferred_incoming: KineticBot = null,
	bypass_cooldown: bool = false
) -> bool:
	if _match_over:
		return false
	if not bypass_cooldown and float(_tag_cooldowns.get(team_id, 0.0)) > 0.0:
		return false

	var active: KineticBot = _get_active_fighter(team_id)
	var bench: Array[KineticBot] = _get_benched_fighters(team_id, false)
	if bench.is_empty():
		return false

	var incoming: KineticBot = bench[0]
	if preferred_incoming != null and is_instance_valid(preferred_incoming) and bench.has(preferred_incoming):
		incoming = preferred_incoming

	var ring_entry: Vector2 = active.global_position if active != null else (
		TEAM1_RING_ENTRY if team_id == 1 else TEAM2_RING_ENTRY
	)
	ring_entry.x = clampf(ring_entry.x, -740.0, 740.0)
	ring_entry.y = clampf(ring_entry.y, 220.0, 1000.0)

	var target_bench_pos: Vector2 = incoming.bench_position
	if target_bench_pos == Vector2.ZERO:
		target_bench_pos = _get_bench_slot(team_id, 0)

	var out_id: String = active.get_unit_id() if active != null else "none"
	var in_id: String = incoming.get_unit_id()

	if active != null:
		active.set_benched(true, target_bench_pos)
	incoming.set_benched(false, Vector2.ZERO, ring_entry)

	_tag_cooldowns[team_id] = TAG_COOLDOWN_SECONDS
	_sync_player_direct_control()
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("tag_switch_performed", team_id, out_id, in_id)

	var is_ar: bool = _is_arabic()
	_last_telemetry_event = ("تبديل ف%d: دخول %s" if is_ar else "Tag T%d: %s tagged in") % [team_id, incoming.avatar_id]
	_update_tag_hud_state()
	_refresh_telemetry_label()
	return true


func _complete_match(winning_team_id: int) -> void:
	if _match_over:
		return
	_match_over = true
	_last_winning_team = winning_team_id

	for bot: KineticBot in _get_team_roster(winning_team_id):
		bot.grant_xp(MATCH_WIN_XP)

	if winning_team_id == player_team_id:
		player_xp += MATCH_WIN_XP
		player_level = 1 + int(float(player_xp) / 100.0)
		qualified_for_next_match = true

	# Pause arena bots until Next Match starts
	for t_id: int in [0, 1]:
		for bot: KineticBot in _get_team_roster(t_id):
			bot.stop_movement()
			var brain: Node = bot.get_node_or_null("AgentBrain")
			if brain != null:
				brain.set("brain_enabled", false)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("match_won", winning_team_id, MATCH_WIN_XP, match_round)
	if _match_manager != null and _match_manager.is_match_running:
		_match_manager.end_match_now(winning_team_id)

	var is_ar: bool = _is_arabic()
	if winning_team_id == player_team_id:
		_last_telemetry_event = (
			"فوز الجولة %d! +%d XP وتأهل للمباراة القادمة" % [match_round, MATCH_WIN_XP]
			if is_ar
			else "Round %d WON! +%d XP - Qualified!" % [match_round, MATCH_WIN_XP]
		)
	else:
		_last_telemetry_event = (
			"فاز الفريق %d في الجولة %d" % [winning_team_id, match_round]
			if is_ar
			else "Team %d won Round %d" % [winning_team_id, match_round]
		)

	_update_tag_hud_state()
	_refresh_telemetry_label()


func start_next_match() -> void:
	match_round += 1
	_match_over = false
	qualified_for_next_match = false
	_last_winning_team = 0
	team_data_points = {0: 0, 1: 0}
	_tag_cooldowns = {0: 0.0, 1: 0.0}

	for t_id: int in [0, 1]:
		for bot: KineticBot in _get_team_roster(t_id):
			bot.is_in_standby = false
			bot.standby_timer = 0.0
			bot.set_sync_level(bot.max_sync)
			var brain: Node = bot.get_node_or_null("AgentBrain")
			if brain != null:
				brain.set("brain_enabled", true)

	_assign_ring_and_benches()
	if _match_manager != null:
		_match_manager.start_match()
	var is_ar: bool = _is_arabic()
	_last_telemetry_event = ("بدأت المباراة %d (1 ضد 1)" if is_ar else "Match %d Started (1v1)") % match_round
	_update_tag_hud_state()
	_refresh_telemetry_label()


func _update_tag_hud_state() -> void:
	var is_ar: bool = _is_arabic()
	var active1: KineticBot = _get_active_fighter(player_team_id)
	var ready_bench1: Array[KineticBot] = _get_benched_fighters(player_team_id, false)
	var cd1: float = float(_tag_cooldowns.get(player_team_id, 0.0))

	if tag_switch_button != null:
		tag_switch_button.disabled = _match_over or cd1 > 0.0 or ready_bench1.is_empty()
		if cd1 > 0.0:
			tag_switch_button.text = ("🔄 تبديل (%.1fث)" if is_ar else "🔄 Tag (%.1fs)") % cd1
		else:
			tag_switch_button.text = ("🔄 سحب وتبديل (%d)" if is_ar else "🔄 Tag Switch (%d)") % ready_bench1.size()

	if next_match_button != null:
		next_match_button.disabled = not _match_over
		if _match_over and qualified_for_next_match:
			next_match_button.text = "⏭ المباراة التالية (مؤهل)" if is_ar else "⏭ Next Match (Qualified)"
		else:
			next_match_button.text = "⏭ المباراة التالية" if is_ar else "⏭ Next Match"

	if match_info_label != null:
		var p1: int = int(team_data_points.get(1, 0))
		var p2: int = int(team_data_points.get(2, 0))
		var fighter_name: String = active1.avatar_id if active1 != null else "-"
		if is_ar:
			match_info_label.text = "1v1 جولة %d | %d-%d/%d | %s | Lv.%d (%d XP)" % [
				match_round, p1, p2, MATCH_TARGET_SCORE, fighter_name, player_level, player_xp
			]
		else:
			match_info_label.text = "1v1 R%d | %d-%d/%d | %s | Lv.%d (%d XP)" % [
				match_round, p1, p2, MATCH_TARGET_SCORE, fighter_name, player_level, player_xp
			]


func _on_telemetry_score_updated(team_id: int, points: int) -> void:
	if _match_over or (team_id != 0 and team_id != 1):
		return
	team_data_points[team_id] = int(team_data_points.get(team_id, 0)) + points
	_last_telemetry_event = ("ف%d +%d نقطة" if _is_arabic() else "Team %d +%d pts") % [team_id, points]
	if int(team_data_points[team_id]) >= MATCH_TARGET_SCORE:
		_complete_match(team_id)
		return
	_update_tag_hud_state()
	_refresh_telemetry_label()


func _on_telemetry_data_captured(team_id: int, points: int) -> void:
	if _match_over:
		return
	_last_telemetry_event = ("ف%d التقط +%d بيانات" if _is_arabic() else "Team %d captured +%d data") % [team_id, points]
	_refresh_telemetry_label()


func _on_telemetry_standby(unit_id: String, duration: float) -> void:
	_last_telemetry_event = "%s STANDBY (%.0fs)" % [unit_id.left(14), duration]
	if not _match_over:
		for t_id: int in [0, 1]:
			var active: KineticBot = _get_active_fighter(t_id)
			if active != null and active.get_unit_id() == unit_id:
				var opponent_team: int = 1 if t_id == 0 else 0
				var bus: Node = get_node_or_null("/root/TelemetryBus")
				if bus != null:
					bus.emit_signal("score_updated", opponent_team, STANDBY_KNOCKDOWN_POINTS)
				break
	_update_tag_hud_state()
	_refresh_telemetry_label()


func _on_telemetry_decision(unit_id: String, state_name: String) -> void:
	_last_telemetry_event = "%s -> %s" % [unit_id.left(14), state_name]
	_refresh_telemetry_label()


func _on_telemetry_recalibrated(unit_id: String) -> void:
	_last_telemetry_event = "%s recalibrated (100%% Sync)" % unit_id.left(14)
	_refresh_telemetry_label()


func _on_telemetry_gadget(unit_id: String, gadget_id: String) -> void:
	_last_telemetry_event = "%s activated %s" % [unit_id.left(14), gadget_id]
	_refresh_telemetry_label()


func _refresh_telemetry_label() -> void:
	if telemetry_label == null:
		return
	var p1 := int(team_data_points.get(1, 0))
	var p2 := int(team_data_points.get(2, 0))
	var is_ar: bool = _is_arabic()
	var event_text: String = _last_telemetry_event
	if event_text.is_empty():
		event_text = "الحلبة جاهزة" if is_ar else "Arena Ready"
	if is_ar:
		telemetry_label.text = "النقاط ف1:%d | ف2:%d | %s" % [p1, p2, event_text]
	else:
		telemetry_label.text = "Score P1:%d | P2:%d | %s" % [p1, p2, event_text]


func _get_firebase() -> Node:
	return get_node_or_null("/root/FirebaseManager")


func _update_hud() -> void:
	if resource_label:
		var res_fmt: String = "الطاقة والبيانات: %d" if _is_arabic() else "Resources: %d"
		resource_label.text = res_fmt % resources
	if train_button:
		train_button.disabled = not is_instance_valid(barracks) or resources < UNIT_COST
	var firebase := _get_firebase()
	if cloud_login_button and firebase != null:
		cloud_login_button.disabled = (
			not bool(firebase.call("is_configured"))
			or bool(firebase.call("is_authenticated"))
		)


func _setup_firebase() -> void:
	var firebase := _get_firebase()
	if firebase == null:
		_set_cloud_status("FirebaseManager autoload is missing.")
		return

	firebase.connect("auth_succeeded", _on_firebase_auth_succeeded)
	firebase.connect("auth_failed", _on_firebase_auth_failed)
	firebase.connect("player_state_saved", _on_firebase_state_saved)
	firebase.connect("player_state_loaded", _on_firebase_state_loaded)
	firebase.connect("firestore_error", _on_firebase_firestore_error)

	if bool(firebase.call("is_configured")):
		_set_cloud_status("Firebase: Connecting...")
		firebase.call("restore_or_sign_in_anonymously")
	else:
		_set_cloud_status("Firebase: Set keys in firebase_config.json (Local Save active)")
	_update_hud()


func _on_cloud_login_pressed() -> void:
	var firebase := _get_firebase()
	if firebase == null:
		_set_cloud_status("FirebaseManager autoload is missing.")
		return
	if not bool(firebase.call("is_configured")):
		_set_cloud_status("Firebase: Fill firebase_config.json first.")
		return
	_set_cloud_status("Firebase: Signing in...")
	firebase.call("restore_or_sign_in_anonymously")


func save_game_to_cloud() -> void:
	var state := serialize_game_state()
	_write_local_backup(state)

	var firebase := _get_firebase()
	if firebase == null or not bool(firebase.call("is_configured")):
		_set_cloud_status("Saved locally (fill firebase_config.json for Cloud Sync)")
		return

	if not bool(firebase.call("is_authenticated")):
		_pending_cloud_action = "save"
		_set_cloud_status("Firebase: Signing in before saving...")
		firebase.call("restore_or_sign_in_anonymously")
		return

	_set_cloud_status("Firebase: Saving...")
	firebase.call("save_player_state", state)


func load_game_from_cloud() -> void:
	var firebase := _get_firebase()
	if firebase == null or not bool(firebase.call("is_configured")):
		var backup := _read_local_backup()
		if backup.is_empty():
			_set_cloud_status("No local save found; fill firebase_config.json for Cloud")
			return
		apply_game_state(backup)
		_set_cloud_status("Loaded local backup (fill firebase_config.json for Cloud)")
		return

	if not bool(firebase.call("is_authenticated")):
		_pending_cloud_action = "load"
		_set_cloud_status("Firebase: Signing in before loading...")
		firebase.call("restore_or_sign_in_anonymously")
		return

	_set_cloud_status("Firebase: Loading...")
	firebase.call("load_player_state")


func serialize_game_state() -> Dictionary:
	var units_data: Array = []
	for node in get_tree().get_nodes_in_group("selectable"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if not node is CharacterBody2D:
			continue
		if int(node.get("team_id")) != player_team_id:
			continue
		if node.get("auto_patrol") == true:
			continue

		var unit_body := node as CharacterBody2D
		var current_sync := float(unit_body.get("sync_level")) if unit_body.get("sync_level") != null else float(unit_body.get("current_health"))
		units_data.append({
			"position": unit_body.global_position,
			"vehicle_type": str(unit_body.get("vehicle_type")),
			"current_health": current_sync,
			"team_id": int(unit_body.get("team_id")),
			"combat_enabled": unit_body.get("combat_enabled") != false,
			"auto_patrol": unit_body.get("auto_patrol") == true,
			"unit_color": unit_body.get("unit_color"),
		})

	return {
		"resources": resources,
		"trained_unit_count": _trained_unit_count,
		"selected_vehicle_type": selected_vehicle_type,
		"units": units_data,
		"updated_at": int(Time.get_unix_time_from_system()),
	}


func apply_game_state(state: Dictionary) -> void:
	if state.is_empty():
		return

	if state.has("resources"):
		resources = int(state["resources"])
	if state.has("trained_unit_count"):
		_trained_unit_count = int(state["trained_unit_count"])
	if state.has("selected_vehicle_type"):
		var saved_type := str(state["selected_vehicle_type"])
		var type_index := VEHICLE_TYPES.find(saved_type)
		if type_index >= 0:
			selected_vehicle_type = saved_type

	if state.has("units") and state["units"] is Array and unit_scene != null:
		var world := get_parent() as Node2D
		if world != null:
			for existing in get_tree().get_nodes_in_group("selectable"):
				if (
					is_instance_valid(existing)
					and existing is CharacterBody2D
					and int(existing.get("team_id")) == player_team_id
					and existing.get("auto_patrol") != true
				):
					existing.queue_free()

			for raw_unit in state["units"] as Array:
				if not raw_unit is Dictionary:
					continue
				var unit_info := raw_unit as Dictionary
				var instance := unit_scene.instantiate()
				if not instance is CharacterBody2D:
					instance.queue_free()
					continue

				var unit_body := instance as CharacterBody2D
				var saved_pos: Variant = unit_info.get("position", Vector2.ZERO)
				var target_pos := Vector2.ZERO
				if saved_pos is Vector2:
					target_pos = saved_pos as Vector2
				elif saved_pos is Dictionary:
					var pos_dict := saved_pos as Dictionary
					target_pos = Vector2(float(pos_dict.get("x", 0.0)), float(pos_dict.get("y", 0.0)))

				unit_body.position = world.to_local(target_pos)
				unit_body.set("team_id", int(unit_info.get("team_id", player_team_id)))
				unit_body.set("vehicle_type", str(unit_info.get("vehicle_type", "Ambulance")))
				unit_body.set("combat_enabled", bool(unit_info.get("combat_enabled", true)))
				unit_body.set("auto_patrol", bool(unit_info.get("auto_patrol", false)))

				var saved_color: Variant = unit_info.get("unit_color", Color(1.0, 0.42, 1.0))
				if saved_color is Color:
					unit_body.set("unit_color", saved_color as Color)

				var saved_sync := float(unit_info.get("current_health", 100.0))
				unit_body.ready.connect(
					func() -> void:
						if unit_body.has_method("set_sync_level"):
							unit_body.call("set_sync_level", saved_sync)
						else:
							unit_body.set("current_health", saved_sync)
							if unit_body.has_method("_update_health_bar"):
								unit_body.call("_update_health_bar"),
					CONNECT_ONE_SHOT
				)
				world.add_child(unit_body)

	_update_hud()


func _on_firebase_auth_succeeded(user_data: Dictionary) -> void:
	var uid := str(user_data.get("user_id", ""))
	_set_cloud_status("Firebase: Connected (%s)" % uid.left(8))
	_update_hud()

	var pending := _pending_cloud_action
	_pending_cloud_action = ""
	if pending == "save":
		save_game_to_cloud()
	elif pending == "load":
		load_game_from_cloud()


func _on_firebase_auth_failed(error_message: String) -> void:
	_pending_cloud_action = ""
	_set_cloud_status("Firebase Auth failed: %s" % error_message)
	_update_hud()


func _on_firebase_state_saved(_state_data: Dictionary) -> void:
	_set_cloud_status("Firebase: Game saved to cloud")


func _on_firebase_state_loaded(state_data: Dictionary) -> void:
	if state_data.is_empty():
		_set_cloud_status("Firebase: No cloud save found yet")
		return
	apply_game_state(state_data)
	_set_cloud_status("Firebase: Game loaded from cloud")


func _on_firebase_firestore_error(operation: String, error_message: String) -> void:
	if operation == "load_player_state" and error_message.contains("NOT_FOUND"):
		var backup := _read_local_backup()
		if not backup.is_empty():
			apply_game_state(backup)
			_set_cloud_status("No cloud save yet; loaded local backup")
		else:
			_set_cloud_status("Firebase: No cloud save found for this user")
		return
	_set_cloud_status("Firebase error (%s): %s" % [operation, error_message])


func _set_cloud_status(message: String) -> void:
	if cloud_status_label:
		cloud_status_label.text = message


func _write_local_backup(state: Dictionary) -> void:
	var serializable := state.duplicate(true)
	var encoded_units: Array = []
	for item in serializable.get("units", []):
		if not item is Dictionary:
			continue
		var entry := (item as Dictionary).duplicate(true)
		var pos: Variant = entry.get("position", Vector2.ZERO)
		if pos is Vector2:
			var v := pos as Vector2
			entry["position"] = {"x": v.x, "y": v.y}
		var col: Variant = entry.get("unit_color", Color.WHITE)
		if col is Color:
			var c := col as Color
			entry["unit_color"] = {"r": c.r, "g": c.g, "b": c.b, "a": c.a}
		encoded_units.append(entry)
	serializable["units"] = encoded_units

	var file := FileAccess.open(LOCAL_SAVE_BACKUP_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(serializable, "  "))
		file.close()


func _read_local_backup() -> Dictionary:
	if not FileAccess.file_exists(LOCAL_SAVE_BACKUP_PATH):
		return {}
	var file := FileAccess.open(LOCAL_SAVE_BACKUP_PATH, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return {}
	var data := (parsed as Dictionary).duplicate(true)
	if data.has("units") and data["units"] is Array:
		var decoded_units: Array = []
		for item in data["units"] as Array:
			if not item is Dictionary:
				continue
			var entry := (item as Dictionary).duplicate(true)
			var raw_col: Variant = entry.get("unit_color", null)
			if raw_col is Dictionary:
				var c := raw_col as Dictionary
				entry["unit_color"] = Color(
					float(c.get("r", 1.0)),
					float(c.get("g", 1.0)),
					float(c.get("b", 1.0)),
					float(c.get("a", 1.0))
				)
			decoded_units.append(entry)
		data["units"] = decoded_units
	return data
