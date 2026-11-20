extends Node2D

## المرحلة الثالثة: اقتحام غرفة Deus EX عبر جسر السماء الممطر (2.5D)
## تحكم كامل للاعب في نورا فينس (NR-07) بالتحرك والأسلحة غير المميتة لمواجهة سيناريوهات الخصم المفاجئة.

const CONFIG_JSON_PATH: String = "res://data/stage3_deus_ex.json"
const CYBERFORGE_ASSETS := preload("res://core/cyberforge_assets.gd")
const STAGE3_UNIT_SCRIPT := preload("res://arenas/stage3_deus_ex/stage3_kinetic_unit.gd")
const STAGE3_BRAIN_SCRIPT := preload("res://arenas/stage3_deus_ex/stage3_avatar_brain.gd")
const MATCH_SUMMARY_SCENE := preload("res://ui/match_summary/match_summary_popup.tscn")

var _cfg: Dictionary = {}
var _walk_rect: Rect2 = Rect2(70.0, 315.0, 1460.0, 225.0)
var _deus_ex_room: Rect2 = Rect2(1270.0, 310.0, 280.0, 240.0)
var _terminal_pos: Vector2 = Vector2(1440.0, 425.0)
var _chip_spawn: Vector2 = Vector2(680.0, 430.0)
var _chip_pos: Vector2 = Vector2(680.0, 430.0)
var _chip_on_ground: bool = true
var _plant_duration: float = 3.0
var _plant_progress: float = 0.0
var _planting_requested_timer: float = 0.0
var _match_concluded: bool = false

var _player_unit: STAGE3_UNIT_SCRIPT
var _rival_boss: STAGE3_UNIT_SCRIPT
var _rival_drone: STAGE3_UNIT_SCRIPT
var _rival_brains: Array[STAGE3_BRAIN_SCRIPT] = []
var _camera: Camera2D

var _scenarios: Array = []
var _current_scenario_idx: int = -1
var _scenario_timer: float = 20.0
var _chip_trigger_used: bool = false
var _breach_trigger_used: bool = false

var _arena_tex: Texture2D
var _terminal_tex: Texture2D
var _chip_tex: Texture2D
var _rain_phase: float = 0.0
var _rain_drops: Array[Vector3] = []
var _core_pulse: float = 0.0
var _core_destroyed: bool = false

var _uplink_deck: BottomUplinkDeck
var _tactical_dock: TacticalTuningDock
var _match_manager: MatchManager
var _scoreboard_hud: OlympicScoreboardHUD
var _synth_audio: SynthAudioManager
var _floating_telemetry: FloatingTelemetryManager

var _hud_layer: CanvasLayer
var _sync_label: Label
var _weapon_label: Label
var _chip_status_label: Label
var _scenario_banner: PanelContainer
var _scenario_label: Label
var _banner_timer: float = 0.0


func _ready() -> void:
	randomize()
	_load_stage_config()
	_load_textures()
	_init_rain()
	_spawn_units_and_camera()
	_setup_stage3_systems()
	_connect_input_hub()
	_trigger_next_surprise_scenario(true)
	queue_redraw()


func _exit_tree() -> void:
	_disconnect_input_hub()


func _load_stage_config() -> void:
	if FileAccess.file_exists(CONFIG_JSON_PATH):
		var raw: String = FileAccess.get_file_as_string(CONFIG_JSON_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			_cfg = parsed as Dictionary

	var arena_d: Dictionary = _cfg.get("arena", {}) as Dictionary
	var wr: Dictionary = arena_d.get("walk_rect", {}) as Dictionary
	if not wr.is_empty():
		_walk_rect = Rect2(
			float(wr.get("x", 70.0)),
			float(wr.get("y", 315.0)),
			float(wr.get("w", 1460.0)),
			float(wr.get("h", 225.0))
		)
	var dr: Dictionary = arena_d.get("deus_ex_room", {}) as Dictionary
	if not dr.is_empty():
		_deus_ex_room = Rect2(
			float(dr.get("x", 1270.0)),
			float(dr.get("y", 310.0)),
			float(dr.get("w", 280.0)),
			float(dr.get("h", 240.0))
		)
	var tp: Dictionary = arena_d.get("terminal_pos", {}) as Dictionary
	if not tp.is_empty():
		_terminal_pos = Vector2(float(tp.get("x", 1440.0)), float(tp.get("y", 425.0)))
	var cp: Dictionary = arena_d.get("chip_spawn", {}) as Dictionary
	if not cp.is_empty():
		_chip_spawn = Vector2(float(cp.get("x", 680.0)), float(cp.get("y", 430.0)))
	_chip_pos = _chip_spawn
	_plant_duration = maxf(float(arena_d.get("plant_duration_sec", 3.0)), 1.0)
	var scenarios_var: Variant = _cfg.get("rival_scenarios", [])
	if scenarios_var is Array:
		_scenarios = scenarios_var as Array


func _load_textures() -> void:
	_arena_tex = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.CONCEPT_ARENA)
	_terminal_tex = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_TERMINAL)
	_chip_tex = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_NEURAL_CHIP)


func _init_rain() -> void:
	_rain_drops.clear()
	for i: int in range(65):
		_rain_drops.append(Vector3(randf_range(0.0, 1600.0), randf_range(0.0, 648.0), randf_range(380.0, 620.0)))


func _spawn_units_and_camera() -> void:
	var weapons: Dictionary = _cfg.get("weapons", {}) as Dictionary
	var units_d: Dictionary = _cfg.get("units", {}) as Dictionary

	# 1. بطلة اللاعب بتحكم كامل: نورا فينس NR-07
	_player_unit = STAGE3_UNIT_SCRIPT.new() as STAGE3_UNIT_SCRIPT
	_player_unit.name = "PlayerNR07"
	_player_unit.unit_id = "player_nr07"
	_player_unit.team_id = 0
	_player_unit.role_type = "player"
	_player_unit.walk_bounds = _walk_rect
	_player_unit.position = Vector2(170.0, 430.0)
	_player_unit.apply_config(units_d.get("player_nr07", {}) as Dictionary, weapons)
	_player_unit.standby_entered.connect(_on_unit_entered_standby)
	add_child(_player_unit)

	# 2. الكاميرا السينمائية 2.5D تتبع اللاعب على طول الجسر
	_camera = Camera2D.new()
	_camera.name = "Stage3Camera2D"
	_camera.enabled = true
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 7.0
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = 1600
	_camera.limit_bottom = 648
	_camera.position = _player_unit.position
	add_child(_camera)
	_camera.make_current()

	# 3. القائد المنافس ARC-9 كينجي رايدن + عقل الذكاء الاصطناعي
	_rival_boss = STAGE3_UNIT_SCRIPT.new() as STAGE3_UNIT_SCRIPT
	_rival_boss.name = "RivalARC9"
	_rival_boss.unit_id = "rival_arc9"
	_rival_boss.team_id = 1
	_rival_boss.role_type = "rival_boss"
	_rival_boss.walk_bounds = _walk_rect
	_rival_boss.position = Vector2(1150.0, 430.0)
	_rival_boss.facing_dir = Vector2.LEFT
	_rival_boss.apply_config(units_d.get("rival_arc9", {}) as Dictionary, weapons)
	_rival_boss.standby_entered.connect(_on_unit_entered_standby)
	add_child(_rival_boss)

	var boss_brain: STAGE3_BRAIN_SCRIPT = STAGE3_BRAIN_SCRIPT.new() as STAGE3_BRAIN_SCRIPT
	boss_brain.name = "Stage3AvatarBrain_Boss"
	boss_brain.is_support_drone = false
	_rival_boss.add_child(boss_brain)
	boss_brain.configure(_player_unit, _terminal_pos)
	_rival_brains.append(boss_brain)

	# 4. درون الحراسة المساند للخصم DRN-Q02
	_rival_drone = STAGE3_UNIT_SCRIPT.new() as STAGE3_UNIT_SCRIPT
	_rival_drone.name = "RivalDroneQ02"
	_rival_drone.unit_id = "rival_drone"
	_rival_drone.team_id = 1
	_rival_drone.role_type = "rival_drone"
	_rival_drone.walk_bounds = _walk_rect
	_rival_drone.position = Vector2(940.0, 355.0)
	_rival_drone.facing_dir = Vector2.LEFT
	_rival_drone.apply_config(units_d.get("rival_drone", {}) as Dictionary, weapons)
	_rival_drone.standby_entered.connect(_on_unit_entered_standby)
	add_child(_rival_drone)

	var drone_brain: STAGE3_BRAIN_SCRIPT = STAGE3_BRAIN_SCRIPT.new() as STAGE3_BRAIN_SCRIPT
	drone_brain.name = "Stage3AvatarBrain_Drone"
	drone_brain.is_support_drone = true
	_rival_drone.add_child(drone_brain)
	drone_brain.configure(_player_unit, _terminal_pos)
	_rival_brains.append(drone_brain)


func _setup_stage3_systems() -> void:
	_floating_telemetry = FloatingTelemetryManager.new()
	_floating_telemetry.name = "FloatingTelemetryManager"
	add_child(_floating_telemetry)

	_synth_audio = SynthAudioManager.new()
	_synth_audio.name = "SynthAudioManager"
	add_child(_synth_audio)

	_scoreboard_hud = OlympicScoreboardHUD.new()
	_scoreboard_hud.name = "OlympicScoreboardHUD"
	add_child(_scoreboard_hud)

	_match_manager = MatchManager.new()
	_match_manager.name = "MatchManager"
	add_child(_match_manager)

	_tactical_dock = TacticalTuningDock.new()
	_tactical_dock.name = "TacticalTuningDock"
	_tactical_dock.layer = 26
	add_child(_tactical_dock)

	_uplink_deck = BottomUplinkDeck.new()
	_uplink_deck.name = "BottomUplinkDeck"
	add_child(_uplink_deck)
	if _player_unit != null:
		_uplink_deck.throttle_changed.connect(_player_unit.set_throttle)
	_uplink_deck.wireless_command_sent.connect(_on_uplink_command)
	_uplink_deck.open_upgrade_dock_requested.connect(_on_open_upgrade_dock_requested)

	var summary_layer: CanvasLayer = CanvasLayer.new()
	summary_layer.name = "MatchSummaryLayer"
	summary_layer.layer = 25
	summary_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var summary_popup: Control = MATCH_SUMMARY_SCENE.instantiate() as Control
	if summary_popup != null:
		summary_layer.add_child(summary_popup)
	add_child(summary_layer)

	_build_stage3_overlay_hud()

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("unit_registered", "player_nr07", 0, "NR-07")
		bus.emit_signal("unit_registered", "rival_arc9", 1, "ARC-9")


func _build_stage3_overlay_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "Stage3TacticalOverlay"
	_hud_layer.layer = 14
	add_child(_hud_layer)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root_ctrl)

	# بطاقة حالة نورا فينس (NR-07) على اليمين
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.offset_left = -245.0
	card.offset_top = 64.0
	card.offset_right = -16.0
	card.offset_bottom = 166.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.05, 0.08, 0.15, 0.88)
	card_style.border_color = Color("#14B8A6")
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(12)
	card_style.content_margin_left = 10.0
	card_style.content_margin_right = 10.0
	card_style.content_margin_top = 8.0
	card_style.content_margin_bottom = 8.0
	card.add_theme_stylebox_override("panel", card_style)
	root_ctrl.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	_sync_label = Label.new()
	_sync_label.text = "NR-07 | التزامن: 100/100"
	_sync_label.add_theme_font_size_override("font_size", 13)
	_sync_label.add_theme_color_override("font_color", Color("#14B8A6"))
	vbox.add_child(_sync_label)

	_weapon_label = Label.new()
	_weapon_label.text = "السلاح: سيف الإغماء (1-4 | Space)"
	_weapon_label.add_theme_font_size_override("font_size", 12)
	_weapon_label.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(_weapon_label)

	_chip_status_label = Label.new()
	_chip_status_label.text = "المهمة: التقط شريحة الفيروس وسط الجسر"
	_chip_status_label.add_theme_font_size_override("font_size", 11)
	_chip_status_label.add_theme_color_override("font_color", Color("#FFD740"))
	vbox.add_child(_chip_status_label)

	# لافتة مفاجآت سيناريو الخصم في منتصف الأعلى
	_scenario_banner = PanelContainer.new()
	_scenario_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_scenario_banner.offset_left = 290.0
	_scenario_banner.offset_top = 64.0
	_scenario_banner.offset_right = -290.0
	_scenario_banner.offset_bottom = 102.0
	_scenario_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var banner_style := StyleBoxFlat.new()
	banner_style.bg_color = Color(0.14, 0.06, 0.08, 0.90)
	banner_style.border_color = Color("#F59E0B")
	banner_style.set_border_width_all(2)
	banner_style.set_corner_radius_all(10)
	_scenario_banner.add_theme_stylebox_override("panel", banner_style)
	root_ctrl.add_child(_scenario_banner)

	_scenario_label = Label.new()
	_scenario_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scenario_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scenario_label.add_theme_font_size_override("font_size", 13)
	_scenario_label.add_theme_color_override("font_color", Color("#FFD740"))
	_scenario_banner.add_child(_scenario_label)


func _unhandled_input(event: InputEvent) -> void:
	var tree: SceneTree = get_tree()
	if _match_concluded or (tree != null and tree.paused) or _player_unit == null or not is_instance_valid(_player_unit):
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var aim_vec: Vector2 = (get_global_mouse_position() - _player_unit.global_position).normalized()
		if aim_vec.length_squared() > 0.001:
			_player_unit.use_weapon(_player_unit.active_weapon_id, aim_vec)


func _process(delta: float) -> void:
	_core_pulse += delta * 4.0
	_rain_phase += delta
	for i: int in range(_rain_drops.size()):
		var d: Vector3 = _rain_drops[i]
		d.y += d.z * delta
		d.x -= d.z * 0.18 * delta
		if d.y > 648.0:
			d.y = -12.0
			d.x = randf_range(0.0, 1720.0)
		_rain_drops[i] = d

	if _banner_timer > 0.0:
		_banner_timer = maxf(_banner_timer - delta, 0.0)
		if _scenario_banner != null:
			_scenario_banner.modulate.a = clampf(_banner_timer / 0.5, 0.0, 1.0) if _banner_timer < 0.5 else 1.0
	elif _scenario_banner != null:
		_scenario_banner.visible = false

	if _match_concluded:
		queue_redraw()
		return

	_handle_player_movement(delta)
	_update_chip_and_deus_ex_logic(delta)
	_update_dynamic_surprise_scenarios(delta)
	_update_camera_and_hud(delta)
	queue_redraw()


func _handle_player_movement(_delta: float) -> void:
	if _player_unit == null or not is_instance_valid(_player_unit):
		return
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	var move_vec: Vector2 = Vector2.ZERO
	if hub != null and hub.has_method("get_move_vector"):
		move_vec = hub.call("get_move_vector") as Vector2
	else:
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move_vec.x += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move_vec.x -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			move_vec.y += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			move_vec.y -= 1.0
	_player_unit.set_desired_movement(move_vec)
	if hub != null and hub.has_method("get_aim_vector"):
		var aim_v: Vector2 = hub.call("get_aim_vector", Vector2.ZERO) as Vector2
		if aim_v.length_squared() > 0.05:
			_player_unit.facing_dir = aim_v.normalized()


func _update_chip_and_deus_ex_logic(delta: float) -> void:
	if _player_unit == null:
		return

	if _chip_on_ground and not _player_unit.is_in_standby:
		if _player_unit.global_position.distance_to(_chip_pos) <= 44.0:
			_chip_on_ground = false
			_player_unit.carrying_virus_chip = true
			var bus: Node = get_node_or_null("/root/TelemetryBus")
			if bus != null:
				bus.emit_signal("world_feedback_requested", _player_unit.global_position + Vector2(0.0, -44.0), "💾 VIRUS CHIP ACQUIRED!", Color("#14B8A6"), "data_collect")
			if not _chip_trigger_used:
				_chip_trigger_used = true
				_trigger_next_surprise_scenario(false, "CHIP_HEIST_COUNTER")

	for brain: STAGE3_BRAIN_SCRIPT in _rival_brains:
		if is_instance_valid(brain):
			brain.update_chip_state(_chip_pos, _chip_on_ground)

	# متابعة زرع وتفعيل شريحة الفيروس عند غرفة Deus EX
	if _planting_requested_timer > 0.0:
		_planting_requested_timer = maxf(_planting_requested_timer - delta, 0.0)
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	var holding_e: bool = (hub != null and hub.has_method("is_interact_held") and hub.call("is_interact_held") == true) or Input.is_key_pressed(KEY_E) or _planting_requested_timer > 0.0
	var near_terminal: bool = _player_unit.global_position.distance_to(_terminal_pos) <= 115.0

	if _player_unit.carrying_virus_chip and near_terminal and not _player_unit.is_in_standby and holding_e:
		_plant_progress += delta
		if _plant_progress >= _plant_duration:
			_conclude_deus_ex_victory()
	else:
		_plant_progress = maxf(_plant_progress - delta * 0.65, 0.0)


func _update_dynamic_surprise_scenarios(delta: float) -> void:
	if _player_unit == null:
		return

	if not _breach_trigger_used and _player_unit.global_position.x >= 980.0:
		_breach_trigger_used = true
		_trigger_next_surprise_scenario(false, "DEUS_EX_LOCKDOWN")
		return

	_scenario_timer -= delta
	if _scenario_timer <= 0.0:
		_scenario_timer = 18.0
		_trigger_next_surprise_scenario(false)


func _trigger_next_surprise_scenario(is_initial: bool, forced_id: String = "") -> void:
	if _scenarios.is_empty():
		return

	var chosen: Dictionary = {}
	if not forced_id.is_empty():
		for i: int in range(_scenarios.size()):
			var sc: Dictionary = _scenarios[i] as Dictionary
			if str(sc.get("id", "")) == forced_id:
				_current_scenario_idx = i
				chosen = sc
				break

	if chosen.is_empty():
		var next_idx: int = randi() % _scenarios.size()
		if _scenarios.size() > 1 and next_idx == _current_scenario_idx:
			next_idx = (next_idx + 1) % _scenarios.size()
		_current_scenario_idx = next_idx
		chosen = _scenarios[next_idx] as Dictionary

	for brain: STAGE3_BRAIN_SCRIPT in _rival_brains:
		if is_instance_valid(brain):
			brain.apply_scenario(chosen)

	var title_ar: String = str(chosen.get("title_ar", ""))
	if _scenario_label != null and _scenario_banner != null:
		_scenario_label.text = ("سيناريو الخصم: " if is_initial else "⚠️ مفاجأة الخصم: ") + title_ar
		_scenario_banner.visible = true
		_scenario_banner.modulate.a = 1.0
		_banner_timer = 5.0

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("world_feedback_requested", _rival_boss.global_position + Vector2(0.0, -48.0) if is_instance_valid(_rival_boss) else Vector2(800.0, 220.0), "⚡ " + title_ar, Color("#F59E0B"), "gadget_pulse")


func _on_unit_entered_standby(unit: STAGE3_UNIT_SCRIPT) -> void:
	if unit == _player_unit and unit.carrying_virus_chip:
		# تسقط الشريحة عند فقدان الوعي المؤقت
		unit.carrying_virus_chip = false
		_chip_pos = unit.global_position
		_chip_on_ground = true
		_plant_progress = 0.0
	elif unit == _rival_boss:
		_trigger_next_surprise_scenario(false, "AMBUSH_BLITZ")


func _conclude_deus_ex_victory() -> void:
	if _match_concluded:
		return
	_match_concluded = true
	_core_destroyed = true
	_plant_progress = _plant_duration

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("score_updated", 0, 100)
		bus.emit_signal("world_feedback_requested", _terminal_pos + Vector2(0.0, -55.0), "💥 تم تدمير نواة Deus EX!", Color("#00FFA3"), "match_whistle")
		bus.emit_signal("match_ended", 0, {0: 100, 1: 0})


func _on_uplink_command(cmd_name: String) -> void:
	if _match_concluded or _player_unit == null or not is_instance_valid(_player_unit):
		return

	match cmd_name:
		"rubber_rounds", "stun_blade", "stun_dagger", "stun_grenade":
			_player_unit.select_weapon(cmd_name)
			_player_unit.use_weapon(cmd_name, _player_unit.facing_dir)
		"deploy_light_barrier":
			_player_unit.deploy_light_barrier()
		"plant_virus":
			_planting_requested_timer = 3.2


func _on_open_upgrade_dock_requested() -> void:
	if _tactical_dock != null:
		_tactical_dock.visible = true
		if _tactical_dock.has_method("open_dock"):
			_tactical_dock.call("open_dock")
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = true


func _connect_input_hub() -> void:
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub == null:
		return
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
	if hub.is_connected("primary_action_triggered", _on_hub_primary_action):
		hub.disconnect("primary_action_triggered", _on_hub_primary_action)
	if hub.is_connected("quick_slot_triggered", _on_hub_quick_slot):
		hub.disconnect("quick_slot_triggered", _on_hub_quick_slot)
	if hub.is_connected("throttle_step_triggered", _on_hub_throttle_step):
		hub.disconnect("throttle_step_triggered", _on_hub_throttle_step)


func _on_hub_primary_action() -> void:
	if _match_concluded or _player_unit == null or not is_instance_valid(_player_unit):
		return
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	var aim_vec: Vector2 = hub.call("get_aim_vector", _player_unit.facing_dir) as Vector2 if (hub != null and hub.has_method("get_aim_vector")) else _player_unit.facing_dir
	_player_unit.use_weapon(_player_unit.active_weapon_id, aim_vec)


func _on_hub_quick_slot(slot_idx: int) -> void:
	if _match_concluded or _player_unit == null or not is_instance_valid(_player_unit):
		return
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	var is_gamepad: bool = hub != null and str(hub.get("active_input_mode")) == "gamepad"
	var aim_vec: Vector2 = hub.call("get_aim_vector", _player_unit.facing_dir) as Vector2 if (hub != null and hub.has_method("get_aim_vector")) else _player_unit.facing_dir
	match slot_idx:
		1:
			_player_unit.select_weapon("rubber_rounds")
		2:
			_player_unit.select_weapon("stun_blade")
		3:
			_player_unit.select_weapon("stun_dagger")
			if is_gamepad:
				_player_unit.use_weapon("stun_dagger", aim_vec)
		4:
			_player_unit.select_weapon("stun_grenade")
			if is_gamepad:
				_player_unit.use_weapon("stun_grenade", aim_vec)
		5:
			_player_unit.deploy_light_barrier()
		6:
			_planting_requested_timer = 0.65


func _on_hub_throttle_step(delta_step: float) -> void:
	if _uplink_deck != null and _uplink_deck.has_method("adjust_throttle_by"):
		_uplink_deck.call("adjust_throttle_by", delta_step)


func _update_camera_and_hud(delta: float) -> void:
	if _camera != null and is_instance_valid(_player_unit):
		_camera.position = _camera.position.lerp(_player_unit.global_position, clampf(delta * 6.0, 0.0, 1.0))

	if _player_unit != null and _sync_label != null:
		if _player_unit.is_in_standby:
			_sync_label.text = "NR-07 | فاقدة للوعي (%.1fs)" % _player_unit.standby_timer
		else:
			_sync_label.text = "NR-07 | التزامن: %d / %d" % [roundi(_player_unit.sync_level), roundi(_player_unit.max_sync)]

	if _weapon_label != null and _player_unit != null:
		var w_cfg: Dictionary = (_cfg.get("weapons", {}) as Dictionary).get(_player_unit.active_weapon_id, {}) as Dictionary
		var w_name: String = str(w_cfg.get("label_ar", _player_unit.active_weapon_id))
		_weapon_label.text = "السلاح النشط: %s" % w_name

	if _chip_status_label != null and _player_unit != null:
		if _core_destroyed:
			_chip_status_label.text = "✅ تم تدمير غرفة Deus EX!"
		elif not _player_unit.carrying_virus_chip:
			_chip_status_label.text = "المهمة: التقط شريحة الفيروس وسط الجسر"
		elif _player_unit.global_position.distance_to(_terminal_pos) <= 115.0:
			_chip_status_label.text = "اضغط [E] أو (زرع الفيروس) لتدمير Deus EX!"
		else:
			_chip_status_label.text = "معك الشريحة! اقتحم غرفة Deus EX يميناً"


func _draw() -> void:
	# 1. خلفية جسر السماء الممطر من CyberForge
	if _arena_tex != null:
		draw_texture_rect(_arena_tex, Rect2(Vector2.ZERO, Vector2(1600.0, 648.0)), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, Vector2(1600.0, 648.0)), Color("#08101C"), true)

	# 2. تظليل أرضية الممر 2.5D وحدود الحركة
	draw_rect(_walk_rect, Color(0.03, 0.08, 0.14, 0.42), true)
	draw_rect(_walk_rect, Color(0.08, 0.65, 0.90, 0.35), false, 2.0)

	# 3. غرفة Deus EX المحصنة يمين الجسر
	var chamber_col: Color = Color("#00FFA3") if _core_destroyed else Color("#FF3366")
	var glow_alpha: float = 0.25 + 0.12 * sin(_core_pulse)
	draw_rect(_deus_ex_room, Color(chamber_col.r, chamber_col.g, chamber_col.b, glow_alpha * 0.45), true)
	draw_rect(_deus_ex_room, chamber_col, false, 3.0)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, _deus_ex_room.position + Vector2(24.0, 26.0), "غرفة DEUS EX — نواة الهدف", HORIZONTAL_ALIGNMENT_LEFT, 240.0, 14, chamber_col)

	# محطة Deus EX الرئيسية
	draw_circle(_terminal_pos + Vector2(0.0, 8.0), 34.0, Color(0.0, 0.0, 0.0, 0.55))
	draw_arc(_terminal_pos, 46.0, 0.0, TAU, 36, chamber_col, 2.5, true)
	if _terminal_tex != null:
		draw_texture_rect(_terminal_tex, Rect2(_terminal_pos - Vector2(30.0, 56.0), Vector2(60.0, 64.0)), false)

	# حلقة تقدم زرع شريحة الفيروس
	if _plant_progress > 0.01:
		var prog: float = clampf(_plant_progress / _plant_duration, 0.0, 1.0)
		draw_arc(_terminal_pos + Vector2(0.0, -24.0), 54.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 40, Color("#00FFA3"), 5.5, true)

	# 4. شريحة الفيروس الملقاة على الجسر
	if _chip_on_ground:
		var bob_y: float = -4.0 + sin(_core_pulse * 1.4) * 4.0
		draw_circle(_chip_pos + Vector2(0.0, 8.0), 18.0, Color(0.0, 0.0, 0.0, 0.5))
		draw_arc(_chip_pos, 24.0, 0.0, TAU, 28, Color("#38BDF8"), 2.2, true)
		if _chip_tex != null:
			draw_texture_rect(_chip_tex, Rect2(_chip_pos + Vector2(-18.0, -24.0 + bob_y), Vector2(36.0, 36.0)), false)

	# 5. المطر السيبيراني الخفيف فوق المشهد
	var rain_col := Color(0.55, 0.88, 1.0, 0.24)
	for drop: Vector3 in _rain_drops:
		var p1 := Vector2(drop.x, drop.y)
		var p2 := p1 + Vector2(-4.0, 18.0)
		draw_line(p1, p2, rain_col, 1.2, true)
