extends SceneTree

## اختبار حركة المشي والجري (Walk & Run Locomotion) لجميع الفصائل الخمسة والبطل:
## 1. اختبار RTSLocomotionAnimator للفئات infantry_robot, recon, medium_tank في IDLE / WALK / RUN.
## 2. اختبار حي لوحدات من كل الفصائل الخمسة (deus, ares, gaia, oracle, prometheus) عبر RTSCombatUnit:
##    IDLE -> WALK -> RUN (سرعة أعلى + bob/lean أكبر + أثر خطوات وجري) -> STANDBY يعيد IDLE.
## 3. اختبار RTSHeroCommander (المشي + الجري + عدم كسر القفز/الانحناء/الزحف).

const LOCO_SCRIPT := preload("res://scripts/units/rts_locomotion_animator.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")
const HERO_SCRIPT := preload("res://scripts/units/rts_hero_commander.gd")
const UNIT_DATA_SCRIPT := preload("res://scripts/core/rts_unit_data.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	# 1. اختبار RTSLocomotionAnimator مباشرة لجميع الفئات
	for u_class: String in ["infantry_robot", "recon", "medium_tank"]:
		var loco: RefCounted = LOCO_SCRIPT.new()
		var st_idle: Dictionary = loco.call("step", 0.05, 0.0, 170.0, false, 1.0, u_class) as Dictionary
		if int(st_idle.get("gait", -1)) != 0:
			_fail("Expected IDLE gait for speed 0 on %s" % u_class)
			return

		var st_walk: Dictionary = loco.call("step", 0.10, 165.0, 170.0, false, 1.0, u_class) as Dictionary
		if int(st_walk.get("gait", -1)) != 1:
			_fail("Expected WALK gait for normal speed on %s" % u_class)
			return

		var st_run: Dictionary = loco.call("step", 0.10, 240.0, 170.0, true, 1.0, u_class) as Dictionary
		if int(st_run.get("gait", -1)) != 2:
			_fail("Expected RUN gait when is_running=true on %s" % u_class)
			return
		if float(st_run.get("anim_speed_scale", 1.0)) <= float(st_walk.get("anim_speed_scale", 1.0)):
			_fail("RUN anim_speed_scale must exceed WALK on %s" % u_class)
			return

		if u_class == "infantry_robot":
			var saw_step: bool = false
			var max_walk_bob: float = 0.0
			var max_run_bob: float = 0.0
			loco.call("reset")
			for _i: int in range(25):
				var sw: Dictionary = loco.call("step", 0.04, 170.0, 170.0, false, 1.0, u_class) as Dictionary
				max_walk_bob = maxf(max_walk_bob, absf(float(sw.get("bob_y", 0.0))))
				if bool(sw.get("footstep_triggered", false)):
					saw_step = true
			if not saw_step or max_walk_bob < 2.0:
				_fail("Walk must produce footstep triggers and vertical bob on infantry_robot")
				return
			for _j: int in range(25):
				var sr: Dictionary = loco.call("step", 0.04, 245.0, 170.0, true, 1.0, u_class) as Dictionary
				max_run_bob = maxf(max_run_bob, absf(float(sr.get("bob_y", 0.0))))
			if max_run_bob <= max_walk_bob:
				_fail("Run bob amplitude (%f) must exceed walk bob (%f)" % [max_run_bob, max_walk_bob])
				return

	# 2. اختبار حي لوحدات الفصائل الخمسة عبر RTSCombatUnit + RTSCombatBrain
	var faction_sprites: Dictionary = {
		"deus": "res://assets/processed/deus/units/deus_combat_bot.png",
		"ares": "res://assets/processed/ares/units/ares_assault_bot.png",
		"gaia": "res://assets/processed/gaia/units/gaia_trooper.png",
		"oracle": "res://assets/processed/oracle/units/oracle_trooper.png",
		"prometheus": "res://assets/processed/prometheus/units/prometheus_trooper.png",
	}
	var container := Node2D.new()
	container.name = "TestUnitsRoot"
	root.add_child(container)

	for fid: String in ["deus", "ares", "gaia", "oracle", "prometheus"]:
		var ud: Resource = UNIT_DATA_SCRIPT.new()
		ud.set("unit_id", fid + "_loco_test")
		ud.set("faction_id", "deus")
		ud.set("unit_class", "infantry_robot")
		ud.set("move_speed", 175.0)

		var u: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
		u.set("unit_data", ud)
		u.set("faction_id", "deus")
		u.set("visual_faction_id", fid)
		u.set("sprite_path", str(faction_sprites[fid]))
		u.position = Vector2(0.0, 120.0 * float(["deus", "ares", "gaia", "oracle", "prometheus"].find(fid)))
		var brain: Node = COMBAT_BRAIN_SCRIPT.new()
		brain.name = "RTSCombatBrain"
		u.add_child(brain)
		container.add_child(u)
		await process_frame

		var walk_spd: float = float(u.call("get_effective_move_speed"))
		u.call("set_run_mode", true)
		var run_spd: float = float(u.call("get_effective_move_speed"))
		if run_spd <= walk_spd:
			_fail("Run effective speed (%f) must exceed walk speed (%f) for faction %s" % [run_spd, walk_spd, fid])
			return

		# محاكاة حركة مشي عبر Brain ثم جري لعدة إطارات
		brain.call("issue_move_order", u.position + Vector2(180.0, 0.0), false)
		for _f: int in range(18):
			await physics_frame
		if str(u.call("get_gait_name")) != "WALK":
			_fail("Unit %s expected WALK gait while moving at base speed, got %s" % [fid, str(u.call("get_gait_name"))])
			return

		brain.call("issue_move_order", u.position + Vector2(600.0, 0.0), true)
		for _f2: int in range(18):
			await physics_frame
		if str(u.call("get_gait_name")) != "RUN":
			_fail("Unit %s expected RUN gait while sprinting, got %s" % [fid, str(u.call("get_gait_name"))])
			return

		# STANDBY يوقف الجري ويعيد IDLE
		u.call("apply_sync_disruption", 500.0)
		if bool(u.get("is_running")) or str(u.call("get_gait_name")) != "IDLE":
			_fail("STANDBY must stop running and reset gait to IDLE for %s" % fid)
			return

	# 3. اختبار RTSHeroCommander (المشي + الجري + عدم كسر القفز/الانحناء)
	var hero: CharacterBody2D = HERO_SCRIPT.new() as CharacterBody2D
	container.add_child(hero)
	await process_frame
	var h_walk: float = float(hero.call("get_effective_move_speed"))
	hero.call("set_run_mode", true)
	var h_run: float = float(hero.call("get_effective_move_speed"))
	if h_run <= h_walk:
		_fail("Hero effective run speed must exceed walk speed")
		return
	hero.call("set_move_intent", Vector2(h_run, 0.0))
	# في الوضع غير المباشر تحكم RTS يطبّق velocity عبر _desired_rts_vel
	for _hf: int in range(12):
		await physics_frame
	if str(hero.call("get_gait_name")) != "RUN":
		_fail("Hero expected RUN gait when sprinting, got %s" % str(hero.call("get_gait_name")))
		return
	if not bool(hero.call("trigger_jump")):
		_fail("Hero trigger_jump must still work alongside locomotion")
		return

	container.queue_free()
	await process_frame
	await process_frame
	print("PASS: Walk & Run locomotion verified for all 5 factions, 3 unit classes, and Hero Commander.")
	quit(0)


func _fail(msg: String) -> void:
	push_error(msg)
	print("FAIL: " + msg)
	quit(1)
