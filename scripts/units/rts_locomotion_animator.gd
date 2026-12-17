class_name RTSLocomotionAnimator
extends RefCounted

## محرّك حركة المشي والجري الموحّد لجميع شخصيات ووحدات الفصائل الخمسة والبطل.
## يولّد نبض الخطوة، الارتداد الرأسي، انحناء الجري للأمام، الانضغاط/التمدد، وتوقيت أثر الخطوات.

enum Gait {
	IDLE = 0,
	WALK = 1,
	RUN = 2,
}

var phase: float = 0.0
var current_gait: int = Gait.IDLE
var _prev_sin: float = 0.0


func reset() -> void:
	phase = 0.0
	current_gait = Gait.IDLE
	_prev_sin = 0.0


func _fill_state(
	out_state: Dictionary,
	gait: int,
	bob_y: float,
	sway_x: float,
	rotation_rad: float,
	scale_mult: Vector2,
	anim_speed_scale: float,
	footstep_triggered: bool,
	shadow_scale: float
) -> Dictionary:
	out_state["gait"] = gait
	out_state["bob_y"] = bob_y
	out_state["sway_x"] = sway_x
	out_state["rotation_rad"] = rotation_rad
	out_state["scale_mult"] = scale_mult
	out_state["anim_speed_scale"] = anim_speed_scale
	out_state["footstep_triggered"] = footstep_triggered
	out_state["shadow_scale"] = shadow_scale
	return out_state


func step(
	delta: float,
	speed: float,
	base_speed: float,
	is_running: bool,
	facing_x: float,
	unit_class: String
) -> Dictionary:
	return step_into({}, delta, speed, base_speed, is_running, facing_x, unit_class)


func step_into(
	out_state: Dictionary,
	delta: float,
	speed: float,
	base_speed: float,
	is_running: bool,
	facing_x: float,
	unit_class: String
) -> Dictionary:
	var dir_sign: float = 1.0 if facing_x >= 0.0 else -1.0
	if speed < 12.0:
		current_gait = Gait.IDLE
		phase = fmod(phase + delta * 2.2, TAU)
		_prev_sin = sin(phase)
		var breath: float = _prev_sin * 0.015
		if unit_class == "recon" or unit_class == "support":
			return _fill_state(out_state, Gait.IDLE, _prev_sin * 2.2, 0.0, 0.0, Vector2.ONE, 1.0, false, 1.0 - _prev_sin * 0.04)
		if unit_class == "medium_tank":
			return _fill_state(out_state, Gait.IDLE, sin(phase * 3.0) * 0.4, 0.0, 0.0, Vector2.ONE, 1.0, false, 1.0)
		return _fill_state(out_state, Gait.IDLE, 0.0, 0.0, 0.0, Vector2(1.0 - breath, 1.0 + breath), 1.0, false, 1.0)

	var running_now: bool = is_running or speed >= maxf(base_speed, 1.0) * 1.18
	current_gait = Gait.RUN if running_now else Gait.WALK

	var speed_ratio: float = clampf(speed / maxf(base_speed, 60.0), 0.55, 1.85)
	var cadence: float = (14.5 if running_now else 8.5) * clampf(speed_ratio, 0.85, 1.35)
	if unit_class == "recon" or unit_class == "support":
		cadence = 13.0 if running_now else 6.8
	elif unit_class == "medium_tank":
		cadence = 14.0 if running_now else 9.5

	phase = fmod(phase + delta * cadence, TAU)
	var s: float = sin(phase)
	var footstep: bool = (_prev_sin <= 0.0 and s > 0.0) or (_prev_sin >= 0.0 and s < 0.0)
	_prev_sin = s
	var bob: float = absf(s)

	if unit_class == "recon" or unit_class == "support":
		var tilt: float = dir_sign * (0.18 if running_now else 0.07)
		var hover_y: float = (-6.0 + s * 2.5) if running_now else (-4.0 + s * 3.0)
		return _fill_state(
			out_state,
			current_gait,
			hover_y,
			s * (1.2 if running_now else 0.6),
			tilt,
			Vector2(1.04, 0.96) if running_now else Vector2.ONE,
			1.45 if running_now else 1.0,
			footstep and running_now,
			0.88 if running_now else 0.94
		)

	if unit_class == "medium_tank":
		var tank_bob: float = -bob * (2.5 if running_now else 1.4)
		var tank_rot: float = (dir_sign * 0.045 + s * 0.028) if running_now else (s * 0.018)
		var tank_sq: float = (0.03 if running_now else 0.018) * bob
		return _fill_state(
			out_state,
			current_gait,
			tank_bob,
			0.0,
			tank_rot,
			Vector2(1.0 + tank_sq, 1.0 - tank_sq),
			1.35 if running_now else 1.0,
			footstep,
			1.0
		)

	# المشاة والأبطال (infantry_robot)
	if running_now:
		var stretch: float = (0.5 - bob) * 0.14
		return _fill_state(
			out_state,
			Gait.RUN,
			-bob * 9.0,
			s * 2.2,
			dir_sign * 0.14 + s * 0.075,
			Vector2(1.0 + stretch, 1.0 - stretch),
			1.55,
			footstep,
			1.0 - bob * 0.16
		)

	var walk_stretch: float = (0.5 - bob) * 0.07
	return _fill_state(
		out_state,
		Gait.WALK,
		-bob * 5.0,
		s * 1.4,
		dir_sign * 0.035 + s * 0.055,
		Vector2(1.0 + walk_stretch, 1.0 - walk_stretch),
		1.0,
		footstep,
		1.0 - bob * 0.09
	)
