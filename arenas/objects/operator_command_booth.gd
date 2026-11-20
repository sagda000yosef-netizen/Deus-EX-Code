class_name OperatorCommandBooth
extends Node2D

## External Operator Command Booth outside the arena perimeter.
## Draws a stylized engineer avatar at a glowing tactical laptop desk with a wireless
## antenna, and renders live wireless command pulses directly to the controlled KineticBot.

const UPLINK_PULSE_DURATION: float = 1.4
const CYBERFORGE_ASSETS := preload("res://core/cyberforge_assets.gd")

@export var team_id: int = 0
@export var is_left_side: bool = true
@export var booth_label: String = "PLAYER OPERATOR"

var target_bot: KineticBot
var _uplink_timer: float = 0.0
var _pulse_phase: float = 0.0
var _last_command_text: String = "WIRELESS READY"
var _engineer_texture: Texture2D
var _terminal_texture: Texture2D


func _ready() -> void:
	z_index = 4
	_engineer_texture = CYBERFORGE_ASSETS.load_texture(
		CYBERFORGE_ASSETS.CHAR_PLAYER_AVATAR if team_id == 0 else CYBERFORGE_ASSETS.CHAR_RIVAL_FULL
	)
	_terminal_texture = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_TERMINAL)
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		if bus.has_signal("wireless_command_sent") and not bus.is_connected("wireless_command_sent", _on_wireless_command_sent):
			bus.connect("wireless_command_sent", _on_wireless_command_sent)
		if bus.has_signal("player_agent_deployed") and not bus.is_connected("player_agent_deployed", _on_player_agent_deployed):
			bus.connect("player_agent_deployed", _on_player_agent_deployed)
		if bus.has_signal("agent_state_changed") and not bus.is_connected("agent_state_changed", _on_agent_state_changed):
			bus.connect("agent_state_changed", _on_agent_state_changed)

	queue_redraw()


func _process(delta: float) -> void:
	_pulse_phase += delta * 3.4
	if _uplink_timer > 0.0:
		_uplink_timer = maxf(_uplink_timer - delta, 0.0)

	if not _is_bot_valid(target_bot):
		target_bot = _find_team_bot()

	queue_redraw()


func _is_bot_valid(candidate: KineticBot) -> bool:
	return (
		candidate != null
		and is_instance_valid(candidate)
		and not candidate.is_queued_for_deletion()
		and not candidate.is_benched
		and candidate.team_id == team_id
	)


func _find_team_bot() -> KineticBot:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group("kinetic_bots"):
		if not (node is KineticBot) or not is_instance_valid(node):
			continue
		var bot: KineticBot = node as KineticBot
		if bot.get("auto_patrol") == true or bot.is_benched:
			continue
		if bot.team_id == team_id:
			return bot
	return null


func _on_wireless_command_sent(cmd_team_id: int, command_name: String) -> void:
	if cmd_team_id != team_id:
		return
	_last_command_text = command_name
	_uplink_timer = UPLINK_PULSE_DURATION


func _on_player_agent_deployed(_custom_config: Dictionary) -> void:
	if team_id == 0:
		_last_command_text = "CODE UPDATED"
		_uplink_timer = UPLINK_PULSE_DURATION


func _on_agent_state_changed(unit_id: String, new_state_name: String) -> void:
	if _is_bot_valid(target_bot) and target_bot.get_unit_id() == unit_id:
		_last_command_text = new_state_name
		_uplink_timer = maxf(_uplink_timer, 0.75)


func _draw() -> void:
	var palette: Dictionary = TeamPalette.get_team_colors(team_id)
	var primary: Color = palette.get("primary", Color("#00F0FF")) as Color
	var glow: Color = palette.get("glow", Color("#80F8FF")) as Color
	var dir_sign: float = 1.0 if is_left_side else -1.0

	# 2.5D extruded operator platform base + shadow
	draw_circle(Vector2(4.0, 10.0), 46.0, Color(0.01, 0.02, 0.05, 0.62))
	draw_circle(Vector2(0.0, 6.0), 44.0, Color(0.03, 0.06, 0.12, 0.95))
	draw_circle(Vector2.ZERO, 44.0, Color(0.05, 0.08, 0.15, 0.90))
	draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 40, Color(primary.r, primary.g, primary.b, 0.55), 2.0, true)
	draw_arc(Vector2.ZERO, 50.0, -PI * 0.45, PI * 0.45, 24, Color(glow.r, glow.g, glow.b, 0.25), 1.5, true)

	# Stylized Engineer Avatar standing behind desk (outside court)
	var operator_pos: Vector2 = Vector2(-14.0 * dir_sign, 0.0)
	# Shoulders capsule
	draw_circle(operator_pos + Vector2(0.0, -10.0), 7.5, Color(0.14, 0.20, 0.32, 1.0))
	draw_circle(operator_pos + Vector2(0.0, 10.0), 7.5, Color(0.14, 0.20, 0.32, 1.0))
	draw_rect(Rect2(operator_pos + Vector2(-7.5, -10.0), Vector2(15.0, 20.0)), Color(0.14, 0.20, 0.32, 1.0))
	# Head + cyber headset visor facing arena (or CyberForge portrait)
	draw_circle(operator_pos, 9.0, Color(0.20, 0.28, 0.42, 1.0))
	draw_arc(operator_pos, 9.5, -0.8 if is_left_side else PI - 0.8, 0.8 if is_left_side else PI + 0.8, 12, glow, 2.8, true)
	if _engineer_texture != null:
		draw_rect(Rect2(operator_pos - Vector2(17.0, 17.0), Vector2(34.0, 34.0)), Color(0.04, 0.07, 0.14, 0.92), true)
		draw_texture_rect(_engineer_texture, Rect2(operator_pos - Vector2(16.0, 16.0), Vector2(32.0, 32.0)), false, Color(1.0, 1.0, 1.0, 0.96))
		draw_rect(Rect2(operator_pos - Vector2(17.0, 17.0), Vector2(34.0, 34.0)), primary, false, 1.6)

	# Tactical desk & glowing Laptop / Terminal
	var desk_pos: Vector2 = Vector2(12.0 * dir_sign, 0.0)
	draw_rect(Rect2(desk_pos + Vector2(-10.0, -24.0), Vector2(20.0, 48.0)), Color(0.09, 0.13, 0.22, 0.98))
	draw_rect(Rect2(desk_pos + Vector2(-10.0, -24.0), Vector2(20.0, 48.0)), Color(primary.r, primary.g, primary.b, 0.45), false, 1.4)
	if _terminal_texture != null:
		draw_texture_rect(_terminal_texture, Rect2(desk_pos - Vector2(14.0, 16.0), Vector2(28.0, 32.0)), false, Color(1.0, 1.0, 1.0, 0.92))

	# Glowing tactical laptop screen on desk
	var laptop_rect: Rect2 = Rect2(desk_pos + Vector2(-6.0, -12.0), Vector2(12.0, 24.0))
	draw_rect(laptop_rect, Color(primary.r * 0.25, primary.g * 0.35, primary.b * 0.45, 0.95))
	draw_rect(laptop_rect, glow, false, 1.5)
	draw_line(
		desk_pos + Vector2(-3.0 * dir_sign, -7.0),
		desk_pos + Vector2(-3.0 * dir_sign, 7.0),
		Color.WHITE,
		1.5,
		true
	)

	# Wireless transmitter antenna emitting gentle broadcast waves
	var antenna_base: Vector2 = desk_pos + Vector2(6.0 * dir_sign, -18.0)
	var antenna_tip: Vector2 = antenna_base + Vector2(6.0 * dir_sign, -12.0)
	draw_line(antenna_base, antenna_tip, Color(0.75, 0.88, 1.0, 0.9), 2.0, true)
	draw_circle(antenna_tip, 3.2, glow)

	var wave_frac: float = fposmod(_pulse_phase * 0.45, 1.0)
	var arc_center_angle: float = 0.0 if is_left_side else PI
	for ring_i: int in range(2):
		var frac: float = fposmod(wave_frac + float(ring_i) * 0.5, 1.0)
		var r: float = lerpf(6.0, 22.0, frac)
		var alpha: float = (1.0 - frac) * (0.85 if _uplink_timer > 0.0 else 0.38)
		draw_arc(antenna_tip, r, arc_center_angle - 0.65, arc_center_angle + 0.65, 14, Color(glow.r, glow.g, glow.b, alpha), 1.8, true)

	# Booth role label above platform
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(-64.0, -56.0), booth_label, HORIZONTAL_ALIGNMENT_CENTER, 128.0, 10, glow)
		if _uplink_timer > 0.0:
			draw_string(font, Vector2(-64.0, 62.0), _last_command_text, HORIZONTAL_ALIGNMENT_CENTER, 128.0, 9, Color.WHITE)

	# Visual Wireless Uplink from Laptop Antenna -> Controlled Robot inside Arena
	if _is_bot_valid(target_bot):
		var bot_local: Vector2 = to_local(target_bot.global_position)
		_draw_wireless_uplink(antenna_tip, bot_local, primary, glow)


func _draw_wireless_uplink(from_pos: Vector2, to_pos: Vector2, primary: Color, glow: Color) -> void:
	var dist: float = from_pos.distance_to(to_pos)
	if dist < 8.0:
		return

	var active_boost: float = clampf(_uplink_timer / UPLINK_PULSE_DURATION, 0.0, 1.0)
	var line_alpha: float = lerpf(0.14, 0.68, active_boost)
	var dash_len: float = 12.0
	var gap_len: float = 10.0
	var dir: Vector2 = (to_pos - from_pos) / dist
	var scroll: float = fposmod(_pulse_phase * 28.0, dash_len + gap_len)
	var cursor: float = scroll

	while cursor < dist:
		var seg_start: Vector2 = from_pos + dir * cursor
		var seg_end: Vector2 = from_pos + dir * minf(cursor + dash_len, dist)
		draw_line(seg_start, seg_end, Color(primary.r, primary.g, primary.b, line_alpha), 1.6 + active_boost * 1.2, true)
		cursor += dash_len + gap_len

	# Animated pulse packets sliding along uplink during wireless commands
	if active_boost > 0.01:
		var progress_base: float = 1.0 - active_boost
		for packet_i: int in range(3):
			var packet_t: float = fposmod(progress_base * 1.8 + float(packet_i) * 0.33, 1.0)
			var packet_pos: Vector2 = from_pos.lerp(to_pos, packet_t)
			draw_circle(packet_pos, 5.5, Color(glow.r, glow.g, glow.b, active_boost * 0.78))
			draw_circle(packet_pos, 2.5, Color(1.0, 1.0, 1.0, active_boost))
