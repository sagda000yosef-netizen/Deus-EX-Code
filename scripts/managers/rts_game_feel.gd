class_name RTSGameFeel
extends RefCounted

## طبقة Game Feel موحدة (ثابتة، بلا حالة):
## • اهتزاز كاميرا يعتمد scale من الإعدادات (DeusOptionsPanel.get_screen_shake_scale)
## • أرقام disruption طافية بألوان الأسلحة
## • Hit-stop قصير (Engine.time_scale) عند الإصابة
## كلها تُستدعى بأمان من أي مشهد، ولا تفعل شيئًا في وضع headless.

const OPTIONS := preload("res://ui/hud/deus_options_panel.gd")
const SHAKE_DRIVER := preload("res://scripts/managers/rts_game_feel_shake_driver.gd")
const FLOAT_TEXT_SCRIPT := preload("res://scripts/managers/rts_floating_number.gd")

static var _hit_stop_token: int = 0


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## اهتزاز كاميرا: أضف اهتزازًا إلى أي Camera2D قريب.
## الشدة intensity بالبكسل؛ المدة duration بالثانية.
static func shake_camera(cam: Camera2D, intensity: float = 6.0, duration: float = 0.22) -> void:
	if cam == null or is_headless() or intensity <= 0.0:
		return
	var node := cam as Node
	if not node.has_meta("deus_shake_base_offset"):
		node.set_meta("deus_shake_base_offset", node.get_meta("deus_shake_base_offset", Vector2.ZERO))
		if not node.has_meta("deus_shake_t"):
			node.set_meta("deus_shake_t", 0.0)
			node.set_meta("deus_shake_intensity", 0.0)
			node.set_meta("deus_shake_duration", 0.0)
			node.set_meta("deus_shake_amp", 0.0)
			# اربط التحديث بعملية الكاميرا (مرة واحدة)
			var driver: Node = SHAKE_DRIVER.new()
			driver.name = "GameFeelShakeDriver"
			driver.target_path = node.get_path()
			node.add_child(driver)
	node.set_meta("deus_shake_intensity", intensity)
	node.set_meta("deus_shake_duration", duration)
	node.set_meta("deus_shake_t", 0.0)


## أرقام طافية: تعرض رقم disruption بلون السلاح عند نقطة عالمية.
static func show_float_number(parent: Node, world_pos: Vector2, amount: float, color: Color, label_suffix: String = "") -> void:
	if parent == null or is_headless():
		return
	var num := FLOAT_TEXT_SCRIPT.new()
	num.global_start = world_pos + Vector2(randf_range(-6.0, 6.0), -18.0)
	num.amount = amount
	num.color = color
	num.suffix = label_suffix
	parent.add_child(num)


## Hit-stop: يجمّد الزمن للحظة قصيرة عند الإصابة (احترامًا لإعدادات الاهتزاز/السلاسة).
static func hit_stop(duration: float = 0.06, time_scale: float = 0.15) -> void:
	if is_headless() or duration <= 0.0 or OPTIONS.get_screen_shake_scale() <= 0.0:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_hit_stop_token += 1
	var my_token: int = _hit_stop_token
	Engine.time_scale = clampf(time_scale, 0.05, 1.0)
	var real_duration: float = clampf(duration, 0.015, 0.25)
	var timer := tree.create_timer(real_duration, true, false, true)
	timer.timeout.connect(func() -> void:
		if _hit_stop_token == my_token:
			Engine.time_scale = 1.0
	)
