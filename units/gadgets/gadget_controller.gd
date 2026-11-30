class_name GadgetController
extends Node2D

## Non-violent Cyber-Olympics tactical gadget controller attached to each KineticBot.
## Supports Kinetic Beam push, temporary LightBarrier deployment, and Logic Scramble slow.

const LIGHT_BARRIER_SCRIPT := preload("res://units/gadgets/light_barrier.gd")

@export var base_cooldown: float = 2.2
@export var beam_push_force: float = 420.0
@export var beam_sync_drain: float = 12.0
@export var scramble_duration: float = 2.5
@export var scramble_speed_factor: float = 0.55

var bot: KineticBot
var cooldown_timer: float = 0.0

var _kinetic_wave_timer: float = 0.0
var _kinetic_wave_duration: float = 0.35
var _kinetic_wave_target_pos: Vector2 = Vector2.ZERO
var _scramble_fx_timer: float = 0.0
var _scramble_fx_duration: float = 2.5
var _scramble_target_bot: KineticBot


func _ready() -> void:
	bot = get_parent() as KineticBot
	z_index = 6


func _process(delta: float) -> void:
	if cooldown_timer > 0.0:
		cooldown_timer = maxf(cooldown_timer - delta, 0.0)

	var needs_redraw: bool = false
	if _kinetic_wave_timer > 0.0:
		_kinetic_wave_timer = maxf(_kinetic_wave_timer - delta, 0.0)
		needs_redraw = true
	if _scramble_fx_timer > 0.0:
		_scramble_fx_timer = maxf(_scramble_fx_timer - delta, 0.0)
		needs_redraw = true

	if needs_redraw or _kinetic_wave_timer > 0.0 or _scramble_fx_timer > 0.0:
		queue_redraw()


func can_activate() -> bool:
	return (
		cooldown_timer <= 0.0
		and bot != null
		and is_instance_valid(bot)
		and not bot.is_in_standby
		and not bot.is_benched
	)


func use_kinetic_beam(target_bot: KineticBot) -> bool:
	if not can_activate():
		return false
	if target_bot == null or not is_instance_valid(target_bot) or target_bot == bot:
		return false
	if target_bot.is_in_standby or target_bot.is_benched:
		return false

	var direction: Vector2 = bot.global_position.direction_to(target_bot.global_position)
	if direction.length_squared() < 0.001:
		direction = Vector2.RIGHT

	var throttle: float = bot.power_throttle if bot != null else 1.0
	var effective_push: float = 180.0 * throttle
	var effective_drain: float = beam_sync_drain * throttle
	target_bot.apply_kinetic_push(direction * effective_push)
	target_bot.modify_sync(-effective_drain)

	_kinetic_wave_timer = _kinetic_wave_duration
	_kinetic_wave_target_pos = target_bot.global_position
	_start_cooldown("kinetic_beam")
	queue_redraw()
	return true


## تفعيل أداة الدفع الحركي اللاسلكية عند ضغط زر اللابتوب السفلي من قبل المهندس
func trigger_wireless_push() -> void:
	if not is_instance_valid(bot):
		return

	# تحديد مدى تأثير موجة الدفع الحركي (بالبكسل)
	var push_range: float = 200.0

	# البحث عن أقرب منافس داخل النطاق عبر دالة الروبوت
	var nearest_opponent: CharacterBody2D = null
	if bot.has_method("get_nearest_opponent"):
		nearest_opponent = bot.call("get_nearest_opponent", push_range) as CharacterBody2D

	if nearest_opponent != null and is_instance_valid(nearest_opponent):
		# حساب اتجاه الدفع من روبوت اللاعب نحو المنافس
		var push_dir: Vector2 = (nearest_opponent.global_position - bot.global_position).normalized()
		if push_dir.length_squared() < 0.001:
			push_dir = Vector2.RIGHT
		var push_force: float = 420.0 # قوة دفع حركي رياضية ونظيفة

		# تطبيق الدفع على الهيكل الفيزيائي للمنافس
		if nearest_opponent.has_method("apply_kinetic_push"):
			nearest_opponent.call("apply_kinetic_push", push_dir * push_force)

		# خفض تزامن المنافس بمقدار بسيط وغير مدمر (كعقوبة تكتيكية للمناورة)
		if nearest_opponent.has_method("apply_sync_pulse"):
			nearest_opponent.call("apply_sync_pulse", -12.0)

		_kinetic_wave_timer = _kinetic_wave_duration
		_kinetic_wave_target_pos = nearest_opponent.global_position
		queue_redraw()

		# إرسال إشارة التغذية البصرية والصوتية (الشارة العائمة والنغمة الرقمية)
		var bus: Node = get_node_or_null("/root/TelemetryBus")
		if bus != null:
			var team_col: Color = TeamPalette.get_team_colors(bot.team_id).get("primary", Color("#00F0FF")) as Color
			bus.emit_signal(
				"world_feedback_requested",
				bot.global_position,
				"🌊 KINETIC PUSH",
				team_col,
				"kinetic_push"
			)
			bus.emit_signal("stat_gadget_activated", bot.team_id, "kinetic_beam")

		print("GadgetController: Wireless Kinetic Push executed successfully!")
	else:
		print("GadgetController: Kinetic Push fired, but no opponent in range.")


func trigger_virtual_weapon() -> bool:
	if not can_activate() or bot == null:
		return false
	var throttle: float = maxf(bot.power_throttle, 0.5)
	var weapon_range: float = 260.0 * throttle
	var target: KineticBot = bot.get_nearest_opponent(weapon_range)
	var fired: bool = false
	if target != null:
		fired = use_kinetic_beam(target)
	else:
		fired = deploy_light_barrier()
	if fired and throttle > 1.0:
		var cost: float = 1.8 * pow(throttle, 2.2) * 0.4
		bot.modify_sync(-cost)
	return fired


func deploy_light_barrier(pursuer: KineticBot = null) -> bool:
	if not can_activate():
		return false
	var world_parent: Node = bot.get_parent()
	if world_parent == null:
		return false

	var placement_dir: Vector2 = Vector2.LEFT
	if pursuer != null and is_instance_valid(pursuer) and not pursuer.is_in_standby:
		placement_dir = bot.global_position.direction_to(pursuer.global_position)
	elif bot.velocity.length_squared() > 25.0:
		placement_dir = -bot.velocity.normalized()
	else:
		placement_dir = Vector2.LEFT.rotated(bot.rotation)

	if placement_dir.length_squared() < 0.001:
		placement_dir = Vector2.LEFT

	var barrier: LightBarrier = LIGHT_BARRIER_SCRIPT.new() as LightBarrier
	barrier.team_id = bot.team_id
	barrier.global_position = bot.global_position + placement_dir * 46.0
	barrier.rotation = placement_dir.angle()
	barrier.add_collision_exception_with(bot)
	world_parent.add_child(barrier)

	_start_cooldown("light_barrier")
	return true


## تحميل سكريبت الجدار الهولوجرامي ونشره لاسلكياً عند ضغط الزر
func trigger_light_barrier() -> void:
	if not is_instance_valid(bot):
		return

	# تحميل كلاس الجدار الهولوجرامي الذي أنشأناه سابقاً
	var barrier_script: Script = LIGHT_BARRIER_SCRIPT
	if barrier_script == null:
		barrier_script = load("res://units/gadgets/light_barrier.gd") as Script
	if barrier_script == null:
		push_error("GadgetController: Could not load LightBarrier script.")
		return

	# إنشاء عقدة StaticBody2D جديدة برمجياً للجدار
	var barrier_node: StaticBody2D = StaticBody2D.new()
	barrier_node.set_script(barrier_script)

	# تحديد موقع النشر: خلف روبوت اللاعب بمسافة قصيرة لحمايته أثناء التراجع
	var spawn_offset: Vector2 = -bot.transform.x * 60.0
	barrier_node.global_position = bot.global_position + spawn_offset
	barrier_node.rotation = bot.transform.x.angle()
	barrier_node.add_collision_exception_with(bot)

	# تمرير رقم الفريق لكي يتلون الجدار بلون فريق اللاعب
	var bot_team_id: int = bot.team_id
	barrier_node.set("team_id", bot_team_id)

	# إضافة الجدار إلى المشهد الرئيسي (الـ Root أو الحلبة الحالية)
	var tree: SceneTree = get_tree()
	var target_parent: Node = tree.current_scene if tree != null else null
	if target_parent == null:
		target_parent = bot.get_parent()
	if target_parent != null:
		target_parent.add_child(barrier_node)

	# إرسال إشارة التغذية البصرية والصوتية (الشارة العائمة والنغمة)
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		var team_col: Color = TeamPalette.get_team_colors(bot_team_id).get("primary", Color("#00F0FF")) as Color
		bus.emit_signal(
			"world_feedback_requested",
			barrier_node.global_position,
			"🛡️ LIGHT BARRIER",
			team_col,
			"light_barrier"
		)
		bus.emit_signal("stat_gadget_activated", bot_team_id, "light_barrier")

	print("GadgetController: Light Barrier deployed successfully behind the bot!")


func use_logic_scramble(target_bot: KineticBot) -> bool:
	if not can_activate():
		return false
	if target_bot == null or not is_instance_valid(target_bot) or target_bot == bot:
		return false
	if target_bot.is_in_standby or target_bot.is_benched:
		return false

	target_bot.apply_scramble(scramble_duration, scramble_speed_factor)
	_scramble_fx_duration = scramble_duration
	_scramble_fx_timer = scramble_duration
	_scramble_target_bot = target_bot
	_start_cooldown("logic_scramble")
	queue_redraw()
	return true


## تفعيل أداة التشويش المنطقي لإبطاء حركة المنافس مؤقتاً
func trigger_logic_scramble() -> void:
	if not is_instance_valid(bot):
		return

	var scramble_range: float = 280.0 # مدى تأثير نبضة التشويش
	var nearest_opponent: CharacterBody2D = null

	if bot.has_method("get_nearest_opponent"):
		nearest_opponent = bot.call("get_nearest_opponent", scramble_range) as CharacterBody2D

	if nearest_opponent != null and is_instance_valid(nearest_opponent):
		# تطبيق إبطاء مؤقت على سرعة المنافس (55% لمدة 2.5 ثانية)
		if nearest_opponent.has_method("apply_scramble"):
			nearest_opponent.call("apply_scramble", scramble_duration, scramble_speed_factor)
		elif nearest_opponent.has_method("apply_speed_multiplier_temporary"):
			nearest_opponent.call("apply_speed_multiplier_temporary", scramble_speed_factor, scramble_duration)
		elif "base_speed" in nearest_opponent:
			var original_speed: float = float(nearest_opponent.get("base_speed"))
			nearest_opponent.set("base_speed", original_speed * scramble_speed_factor)
			var timer: SceneTreeTimer = get_tree().create_timer(scramble_duration)
			timer.timeout.connect(func() -> void:
				if is_instance_valid(nearest_opponent):
					nearest_opponent.set("base_speed", original_speed)
			)

		# تفعيل الحلقات البصرية للتشويش حول المنافس
		if nearest_opponent is KineticBot:
			_scramble_fx_duration = scramble_duration
			_scramble_fx_timer = scramble_duration
			_scramble_target_bot = nearest_opponent as KineticBot
			queue_redraw()

		# إرسال إشارة التغذية البصرية والصوتية (الشارة العائمة والنغمة)
		var bus: Node = get_node_or_null("/root/TelemetryBus")
		if bus != null:
			var team_col: Color = TeamPalette.get_team_colors(bot.team_id).get("primary", Color("#B388FF")) as Color
			bus.emit_signal(
				"world_feedback_requested",
				nearest_opponent.global_position,
				"🌀 LOGIC SCRAMBLE",
				team_col,
				"logic_scramble"
			)
			bus.emit_signal("stat_gadget_activated", bot.team_id, "logic_scramble")

		print("GadgetController: Logic Scramble successfully deployed on opponent!")
	else:
		print("GadgetController: Logic Scramble fired, but no opponent in range.")


func _start_cooldown(gadget_id: String) -> void:
	var eff: float = maxf(bot.energy_efficiency, 0.5) if bot != null else 1.0
	var param_cd: float = float(bot.gadget_params.get("cooldown", base_cooldown)) if bot != null else base_cooldown
	cooldown_timer = maxf(param_cd / eff, 0.4)
	if bot != null:
		bot.gadget_cooldown_timer = cooldown_timer
		var bus: Node = get_node_or_null("/root/TelemetryBus")
		if bus != null:
			bus.emit_signal("gadget_activated", bot.get_unit_id(), gadget_id)
			bus.emit_signal("stat_gadget_activated", bot.team_id, gadget_id)
			var palette: Dictionary = TeamPalette.get_team_colors(bot.team_id)
			var team_color: Color = palette.get("primary", Color("#00F0FF")) as Color
			var label_text: String = "⚡ GADGET"
			var feedback_sfx: String = "gadget_pulse"
			match gadget_id:
				"kinetic_beam":
					label_text = "🌊 KINETIC PUSH"
					feedback_sfx = "kinetic_push"
				"light_barrier":
					label_text = "🛡️ LIGHT BARRIER"
					feedback_sfx = "light_barrier"
				"logic_scramble":
					label_text = "🌀 LOGIC SCRAMBLE"
					feedback_sfx = "logic_scramble"
			bus.emit_signal(
				"world_feedback_requested",
				bot.global_position + Vector2(0.0, -26.0),
				label_text,
				team_color,
				feedback_sfx
			)


func _draw() -> void:
	var palette: Dictionary = TeamPalette.get_team_colors(bot.team_id if bot != null else 0)
	var primary_color: Color = palette.get("primary", Color("#00F0FF")) as Color
	var glow_color: Color = palette.get("glow", Color("#80F8FF")) as Color

	# Expanding Wave Arc between bot and Kinetic Beam target over 0.35s
	if _kinetic_wave_timer > 0.0:
		var progress: float = 1.0 - clampf(_kinetic_wave_timer / maxf(_kinetic_wave_duration, 0.01), 0.0, 1.0)
		var alpha: float = (1.0 - progress) * 0.92
		var target_local: Vector2 = to_local(_kinetic_wave_target_pos)
		var target_dist: float = clampf(target_local.length(), 48.0, 220.0)
		var dir_angle: float = target_local.angle() if target_local.length_squared() > 1.0 else 0.0

		draw_line(
			Vector2.ZERO,
			target_local,
			Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.45),
			5.0,
			true
		)
		for ring_idx: int in range(2):
			var ring_progress: float = clampf(progress + float(ring_idx) * 0.16, 0.0, 1.0)
			var wave_radius: float = lerpf(24.0, target_dist + 26.0, ring_progress)
			var arc_color: Color = Color(glow_color.r, glow_color.g, glow_color.b, (1.0 - ring_progress) * 0.95)
			draw_arc(
				Vector2.ZERO,
				wave_radius,
				dir_angle - 0.52,
				dir_angle + 0.52,
				28,
				arc_color,
				3.4 - float(ring_idx),
				true
			)

	# Gentle interference rings around scrambled opponent
	if _scramble_fx_timer > 0.0 and is_instance_valid(_scramble_target_bot):
		var fx_progress: float = 1.0 - clampf(_scramble_fx_timer / maxf(_scramble_fx_duration, 0.01), 0.0, 1.0)
		var target_center: Vector2 = to_local(_scramble_target_bot.global_position)
		var spin: float = fx_progress * TAU * 3.0
		var ring_alpha: float = clampf(_scramble_fx_timer / 0.6, 0.0, 0.85)
		var ring_col: Color = Color(primary_color.r, primary_color.g, primary_color.b, ring_alpha)
		draw_arc(target_center, 30.0, spin, spin + PI * 1.15, 24, ring_col, 2.4, true)
		draw_arc(target_center, 38.0, -spin, -spin + PI * 1.15, 24, Color(glow_color.r, glow_color.g, glow_color.b, ring_alpha * 0.75), 1.8, true)
