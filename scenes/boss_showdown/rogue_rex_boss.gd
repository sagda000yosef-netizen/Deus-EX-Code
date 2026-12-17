class_name RogueRexBoss
extends Node2D
## Colossal Rogue Mecha-Rex boss in the twilight canyon valley with 3 phases & critical hit zones.

signal boss_stats_changed(hp: float, max_hp: float, phase: int, cryo_sec: float, stun_sec: float)
signal boss_attack_projectile(kind: String, origin: Vector2, target: Vector2, damage: float)
signal boss_beam_tick(origin: Vector2, target: Vector2, damage: float)
signal boss_beam_state_changed(charging: bool, firing: bool, ratio: float, target: Vector2)
signal boss_shake_requested(intensity: float)
signal boss_defeated

const MAX_HP: float = 2400.0
const ANCHOR_POS := Vector2(955.0, 338.0)

var hp: float = MAX_HP
var phase: int = 1
var is_roaring: bool = false

var _sprite: Sprite2D = null
var _tex_idle: Texture2D = null
var _tex_roar: Texture2D = null
var _hero: BossHero = null

var _cryo_timer: float = 0.0
var _stun_timer: float = 0.0
var _attack_timer: float = 2.0
var _beam_charge_timer: float = 0.0
var _beam_fire_timer: float = 0.0
var _beam_tick_timer: float = 0.0
var _beam_target := Vector2(245.0, 488.0)
var _hit_flash: float = 0.0
var _roar_pose_timer: float = 0.0
var _anim_time: float = 0.0
var _step_cycle: int = 0


func setup(hero_ref: BossHero) -> void:
	_hero = hero_ref


func _ready() -> void:
	position = ANCHOR_POS
	_load_textures()
	_sprite = Sprite2D.new()
	_sprite.texture = _tex_idle
	add_child(_sprite)
	emit_stats()


func _process(delta: float) -> void:
	if hp <= 0.0:
		return
	_anim_time += delta
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
	if _cryo_timer > 0.0:
		_cryo_timer = maxf(0.0, _cryo_timer - delta)
	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_cancel_beam()
		_update_visuals()
		emit_stats()
		return
	if _roar_pose_timer > 0.0:
		_roar_pose_timer = maxf(0.0, _roar_pose_timer - delta)

	var speed_mult: float = 0.45 if _cryo_timer > 0.0 else 1.0
	_process_beam_sequence(delta * speed_mult)
	if _beam_charge_timer <= 0.0 and _beam_fire_timer <= 0.0:
		_attack_timer -= delta * speed_mult
		if _attack_timer <= 0.0:
			_trigger_next_attack()

	_update_visuals()
	emit_stats()


func apply_damage(amount: float, hit_pos: Vector2, weapon_kind: String) -> Dictionary:
	if hp <= 0.0:
		return {"damage": 0.0, "zone": "body", "crit": false}

	var zone_info: Dictionary = evaluate_hit_zone(hit_pos)
	var mult: float = float(zone_info["mult"])
	if weapon_kind == "beam" and str(zone_info["zone"]) == "jaw":
		mult = 2.0

	var final_dmg: float = maxf(1.0, round(amount * mult))
	hp = maxf(0.0, hp - final_dmg)
	_hit_flash = 1.0

	if str(zone_info["zone"]) == "jaw" and _beam_charge_timer > 0.0 and final_dmg >= 55.0:
		_cancel_beam()
		_attack_timer = 1.6
	if weapon_kind == "cryo":
		_cryo_timer = 4.5
	elif weapon_kind == "emp":
		_stun_timer = 1.8
		_cancel_beam()
		boss_shake_requested.emit(8.0)

	_update_phase()
	emit_stats()
	if hp <= 0.0:
		_cancel_beam()
		_roar_pose_timer = 1.5
		boss_shake_requested.emit(16.0)
		boss_defeated.emit()

	return {"damage": final_dmg, "zone": str(zone_info["zone"]), "crit": mult >= 1.3}


func evaluate_hit_zone(world_pos: Vector2) -> Dictionary:
	var jaw_pos: Vector2 = get_jaw_world_pos()
	if world_pos.distance_to(jaw_pos) <= 98.0:
		return {"zone": "jaw", "mult": 1.5}
	var core_pos: Vector2 = get_core_world_pos()
	if world_pos.distance_to(core_pos) <= 84.0:
		return {"zone": "core", "mult": 1.3}
	return {"zone": "body", "mult": 1.0}


func is_point_inside_hitbox(world_pos: Vector2) -> bool:
	var local: Vector2 = world_pos - global_position
	return absf(local.x) <= 230.0 and absf(local.y) <= 235.0


func get_jaw_world_pos() -> Vector2:
	return global_position + Vector2(-102.0, -135.0)


func get_core_world_pos() -> Vector2:
	return global_position + Vector2(-32.0, -18.0)


func reset_boss() -> void:
	hp = MAX_HP
	phase = 1
	_cryo_timer = 0.0
	_stun_timer = 0.0
	_attack_timer = 1.6
	_roar_pose_timer = 0.0
	_hit_flash = 0.0
	_cancel_beam()
	position = ANCHOR_POS
	_update_visuals()
	emit_stats()


func emit_stats() -> void:
	boss_stats_changed.emit(hp, MAX_HP, phase, _cryo_timer, _stun_timer)


func _load_textures() -> void:
	var p_idle: String = "res://assets/boss_showdown/boss_mecha_rex_idle.png"
	var p_roar: String = "res://assets/boss_showdown/boss_mecha_rex_roar.png"
	if ResourceLoader.exists(p_idle):
		_tex_idle = load(p_idle) as Texture2D
	if ResourceLoader.exists(p_roar):
		_tex_roar = load(p_roar) as Texture2D


func _update_phase() -> void:
	var ratio: float = hp / MAX_HP
	var next_phase: int = 1 if ratio > 0.66 else (2 if ratio > 0.33 else 3)
	if next_phase > phase:
		phase = next_phase
		_roar_pose_timer = 1.2
		boss_shake_requested.emit(12.0)


func _trigger_next_attack() -> void:
	var target: Vector2 = _hero.global_position if _hero != null else Vector2(245.0, 488.0)
	_step_cycle += 1
	if phase >= 2 and (_step_cycle % 3 == 0):
		_beam_target = target + Vector2(0.0, -10.0)
		_beam_charge_timer = 1.45 if phase == 2 else 1.15
		_roar_pose_timer = 2.6
		boss_shake_requested.emit(6.0)
		return

	if _step_cycle % 2 == 0:
		boss_attack_projectile.emit(
			"boss_shockwave",
			global_position + Vector2(-110.0, 185.0),
			Vector2(target.x, 585.0),
			14.0 if phase < 3 else 18.0
		)
		_roar_pose_timer = 0.55
		boss_shake_requested.emit(7.0)
	else:
		var orb_count: int = 1 if phase == 1 else (2 if phase == 2 else 3)
		for i: int in range(orb_count):
			var spread_y: float = (float(i) - float(orb_count - 1) * 0.5) * 44.0
			boss_attack_projectile.emit(
				"boss_fireball",
				get_jaw_world_pos(),
				target + Vector2(0.0, spread_y - 12.0),
				13.0 if phase < 3 else 16.0
			)
		_roar_pose_timer = 0.65

	_attack_timer = 2.1 if phase == 1 else (1.65 if phase == 2 else 1.25)


func _process_beam_sequence(dt: float) -> void:
	if _beam_charge_timer > 0.0:
		_beam_charge_timer = maxf(0.0, _beam_charge_timer - dt)
		var total_c: float = 1.45 if phase == 2 else 1.15
		boss_beam_state_changed.emit(
			true, false, 1.0 - (_beam_charge_timer / total_c), _beam_target
		)
		if _beam_charge_timer <= 0.0:
			_beam_fire_timer = 1.05
			_beam_tick_timer = 0.0
			boss_shake_requested.emit(10.0)
		return

	if _beam_fire_timer > 0.0:
		_beam_fire_timer = maxf(0.0, _beam_fire_timer - dt)
		if _hero != null:
			_beam_target = _beam_target.lerp(_hero.global_position + Vector2(0.0, -10.0), dt * 2.2)
		boss_beam_state_changed.emit(false, true, 1.0, _beam_target)
		_beam_tick_timer -= dt
		if _beam_tick_timer <= 0.0:
			_beam_tick_timer = 0.22
			boss_beam_tick.emit(get_jaw_world_pos(), _beam_target, 9.0 if phase == 2 else 12.0)
		if _beam_fire_timer <= 0.0:
			_cancel_beam()
			_attack_timer = 1.75 if phase == 2 else 1.35


func _cancel_beam() -> void:
	_beam_charge_timer = 0.0
	_beam_fire_timer = 0.0
	boss_beam_state_changed.emit(false, false, 0.0, _beam_target)


func _update_visuals() -> void:
	if _sprite == null:
		return
	var roar_active: bool = (
		_roar_pose_timer > 0.0 or _beam_charge_timer > 0.0 or _beam_fire_timer > 0.0
	)
	is_roaring = roar_active
	_sprite.texture = _tex_roar if (roar_active and _tex_roar != null) else _tex_idle

	var pace: float = 1.8 if _cryo_timer > 0.0 else (2.6 + float(phase - 1) * 0.6)
	var bob_y: float = sin(_anim_time * pace) * 8.0
	var jitter_x: float = sin(_anim_time * 42.0) * 6.0 if _stun_timer > 0.0 else 0.0
	_sprite.position = Vector2(jitter_x, bob_y)
	var breathe: float = 1.0 + sin(_anim_time * pace * 0.5) * 0.018
	_sprite.scale = Vector2(breathe, 2.0 - breathe)

	if _hit_flash > 0.0:
		_sprite.modulate = Color(1.4, 1.4, 1.4)
	elif _stun_timer > 0.0:
		_sprite.modulate = Color(0.65, 0.85, 1.25)
	elif _cryo_timer > 0.0:
		_sprite.modulate = Color(0.62, 0.90, 1.15)
	elif phase == 3:
		var pulse: float = 0.85 + 0.15 * sin(_anim_time * 8.0)
		_sprite.modulate = Color(1.1, pulse, pulse)
	else:
		_sprite.modulate = Color.WHITE
