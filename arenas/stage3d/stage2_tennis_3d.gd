extends Node3D

## مشهد المرحلة الثلاثية الأبعاد المتكامل (Stage 2 Cyber-Tennis 3D).
## يجمع الاستاد 3D، الكاميرا التلفزيونية 3D، كرة التنس المضيئة، الروبوتين، الصوت الإجرائي، والواجهة اللمسية.

const MATCH_SUMMARY_SCENE := preload("res://ui/match_summary/match_summary_popup.tscn")
const TENNIS_SPEED_MIRROR_3D_SCRIPT := preload("res://arenas/stage3d/tennis_speed_mirror_3d.gd")

var camera_3d: BroadcastCamera3D
var player_bot: KineticBot3D
var ai_bot: KineticBot3D
var uplink_deck: BottomUplinkDeck
var tactical_dock: TacticalTuningDock
var match_manager: MatchManager
var scoreboard_hud: OlympicScoreboardHUD
var synth_audio: SynthAudioManager


func _ready() -> void:
	# 1. بناء الاستاد والإضاءة والجمهور 3D
	var stadium := Stadium3DBuilder.new()
	stadium.name = "Stadium3DBuilder"
	add_child(stadium)

	# 2. إضافة الكاميرا التلفزيونية 3D
	camera_3d = BroadcastCamera3D.new()
	camera_3d.name = "BroadcastCamera3D"
	add_child(camera_3d)

	# 3. إنزال كرة التنس المضيئة 3D ومرايا السرعة 3D
	var ball := CyberTennisBall3D.new()
	ball.name = "CyberTennisBall3D"
	add_child(ball)

	var mirror_positions: Array[Vector3] = [Vector3(0.0, 0.75, -3.4), Vector3(0.0, 0.75, 3.4)]
	for i: int in range(mirror_positions.size()):
		var mirror_3d: Area3D = TENNIS_SPEED_MIRROR_3D_SCRIPT.new() as Area3D
		if mirror_3d != null:
			mirror_3d.name = "TennisSpeedMirror3D_%d" % (i + 1)
			mirror_3d.position = mirror_positions[i]
			mirror_3d.set("current_mode", 0 if (i % 2 == 0) else 1)
			add_child(mirror_3d)

	# 4. إنزال روبوت اللاعب (فريق 0) وروبوت الخصم (فريق 1)
	player_bot = KineticBot3D.new()
	player_bot.name = "PlayerKineticBot3D"
	player_bot.team_id = 0
	add_child(player_bot)

	ai_bot = KineticBot3D.new()
	ai_bot.name = "RivalKineticBot3D"
	ai_bot.team_id = 1
	ai_bot.direct_player_control = false
	add_child(ai_bot)

	# 5. تشغيل الصوت الإجرائي وهمهمة الجماهير من SynthAudioManager المصحح
	synth_audio = SynthAudioManager.new()
	synth_audio.name = "SynthAudioManager"
	add_child(synth_audio)

	# 6. ربط شريط التحكم اللمسي، لوحة النتائج، مدير المباراة، ومختبر الترقية
	_setup_stage3d_hud()
	_connect_input_hub()
	_sync_player_direct_control()


func _exit_tree() -> void:
	_disconnect_input_hub()


func _process(_delta: float) -> void:
	if player_bot == null or not is_instance_valid(player_bot):
		return
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	var manual_on: bool = hub == null or bool(hub.get("manual_control_enabled"))
	player_bot.direct_player_control = manual_on
	if hub != null and manual_on:
		var move_v: Vector2 = hub.call("get_move_vector") as Vector2
		var aim_v: Vector2 = hub.call("get_aim_vector", Vector2.ZERO) as Vector2
		player_bot.set_direct_movement_input(move_v, aim_v)
	else:
		player_bot.set_direct_movement_input(Vector2.ZERO, Vector2.ZERO)


func _unhandled_input(event: InputEvent) -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and player_bot != null:
			player_bot.trigger_manual_swing_3d(false)


func _setup_stage3d_hud() -> void:
	scoreboard_hud = OlympicScoreboardHUD.new()
	scoreboard_hud.name = "OlympicScoreboardHUD"
	add_child(scoreboard_hud)

	match_manager = MatchManager.new()
	match_manager.name = "MatchManager"
	add_child(match_manager)

	tactical_dock = TacticalTuningDock.new()
	tactical_dock.name = "TacticalTuningDock"
	tactical_dock.layer = 26
	add_child(tactical_dock)

	uplink_deck = BottomUplinkDeck.new()
	uplink_deck.name = "BottomUplinkDeck"
	add_child(uplink_deck)

	if player_bot != null:
		uplink_deck.throttle_changed.connect(player_bot.set_throttle)
		uplink_deck.wireless_command_sent.connect(player_bot.execute_wireless_command)
	uplink_deck.open_upgrade_dock_requested.connect(_on_open_upgrade_dock_requested)

	var summary_layer: CanvasLayer = CanvasLayer.new()
	summary_layer.name = "MatchSummaryLayer"
	summary_layer.layer = 25
	summary_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var summary_popup: Control = MATCH_SUMMARY_SCENE.instantiate() as Control
	if summary_popup != null:
		summary_layer.add_child(summary_popup)
	add_child(summary_layer)

	# زر تبديل زوايا الكاميرا السينمائية ثلاثية الأبعاد
	var cam_layer: CanvasLayer = CanvasLayer.new()
	cam_layer.name = "CameraCycleLayer"
	cam_layer.layer = 16
	add_child(cam_layer)

	var btn_cam: Button = Button.new()
	btn_cam.text = "🎥 زاوية الكاميرا"
	btn_cam.custom_minimum_size = Vector2(148.0, 44.0)
	btn_cam.focus_mode = Control.FOCUS_NONE
	btn_cam.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_cam.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn_cam.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_cam.offset_left = -168.0
	btn_cam.offset_top = 18.0
	btn_cam.offset_right = -20.0
	btn_cam.offset_bottom = 62.0
	btn_cam.pressed.connect(_on_cycle_camera_pressed)
	cam_layer.add_child(btn_cam)


func _on_open_upgrade_dock_requested() -> void:
	if tactical_dock != null:
		tactical_dock.visible = true
		if tactical_dock.has_method("open_dock"):
			tactical_dock.call("open_dock")
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = true


func _on_cycle_camera_pressed() -> void:
	if camera_3d != null:
		camera_3d.cycle_camera_angle()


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
	if not hub.is_connected("camera_cycle_triggered", _on_cycle_camera_pressed):
		hub.connect("camera_cycle_triggered", _on_cycle_camera_pressed)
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
	if hub.is_connected("camera_cycle_triggered", _on_cycle_camera_pressed):
		hub.disconnect("camera_cycle_triggered", _on_cycle_camera_pressed)
	if hub.is_connected("throttle_step_triggered", _on_hub_throttle_step):
		hub.disconnect("throttle_step_triggered", _on_hub_throttle_step)


func _sync_player_direct_control() -> void:
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	var manual_on: bool = hub == null or bool(hub.get("manual_control_enabled"))
	if player_bot != null:
		player_bot.direct_player_control = manual_on
	if ai_bot != null:
		ai_bot.direct_player_control = false


func _on_manual_control_changed(_enabled: bool) -> void:
	_sync_player_direct_control()


func _on_hub_primary_action() -> void:
	if player_bot != null and is_instance_valid(player_bot):
		player_bot.trigger_manual_swing_3d(false)


func _on_hub_quick_slot(slot_idx: int) -> void:
	if player_bot == null or not is_instance_valid(player_bot):
		return
	var cmd_map: Array[String] = [
		"tennis_smash",
		"tennis_cross",
		"tennis_mirror_aim",
		"virtual_weapon_push",
		"deploy_light_barrier",
		"trigger_logic_scramble",
	]
	if slot_idx >= 1 and slot_idx <= cmd_map.size():
		player_bot.execute_wireless_command(cmd_map[slot_idx - 1])


func _on_hub_throttle_step(delta_step: float) -> void:
	if uplink_deck != null and uplink_deck.has_method("adjust_throttle_by"):
		uplink_deck.call("adjust_throttle_by", delta_step)
