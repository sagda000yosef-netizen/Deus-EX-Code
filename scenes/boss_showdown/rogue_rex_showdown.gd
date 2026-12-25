class_name RogueRexShowdown
extends Node2D
## Rogue Mecha-Rex Showdown stage ported cleanly from DinoTycoon into Deus Ex Code.

const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const UI_KIT := preload("res://ui/deus_ui_kit.gd")
const OPTIONS_SCRIPT := preload("res://ui/hud/deus_options_panel.gd")
const TEXTS := preload("res://scenes/boss_showdown/boss_showdown_texts.gd")
const AUDIO_SCRIPT := preload("res://scenes/boss_showdown/boss_showdown_audio.gd")
const HERO_SCRIPT := preload("res://scenes/boss_showdown/boss_hero.gd")
const BOSS_SCRIPT := preload("res://scenes/boss_showdown/rogue_rex_boss.gd")
const PROJ_SCRIPT := preload("res://scenes/boss_showdown/boss_projectile.gd")
const WEAPON_CATALOG := preload("res://scenes/boss_showdown/boss_weapon_catalog.gd")
const HUD_SCRIPT := preload("res://scenes/boss_showdown/boss_hud.gd")

const BACKDROP_PATH: String = "res://assets/boss_showdown/boss_canyon_backdrop.jpg"
const MONORAIL_START := Vector2(560.0, 626.0)
const MONORAIL_MID := Vector2(920.0, 540.0)
const MONORAIL_END := Vector2(1310.0, 444.0)

var _camera: Camera2D = null
var _backdrop: Sprite2D = null
var _monorail_node: Node2D = null
var _audio: BossShowdownAudio = null
var _boss: RogueRexBoss = null
var _hero: BossHero = null
var _proj_layer: Node2D = null
var _fx_layer: Node2D = null
var _hud: BossHud = null
var _font: Font = null

var _return_scene: String = FLOW.MAIN_MENU_SCENE
var _paused: bool = false
var _match_ended: bool = false
var _shake: float = 0.0
var _monorail_t: float = 0.25
var _beam_charging: bool = false
var _beam_firing: bool = false
var _beam_ratio: float = 0.0
var _beam_target := Vector2(245.0, 488.0)


func _ready() -> void:
	if Engine.has_meta("boss_showdown_return_scene"):
		var ret: String = str(Engine.get_meta("boss_showdown_return_scene"))
		Engine.remove_meta("boss_showdown_return_scene")
		if not ret.is_empty():
			_return_scene = ret
	_font = UI_KIT.arabic_font()
	_build_scene_nodes()
	_wire_signals()
	_hud.show_banner(TEXTS.tr_key("boss_intro_banner"), Color("#00F5D4"))
	if "--boss-smoke-test" in OS.get_cmdline_user_args():
		call_deferred("_run_boss_smoke_test")


func _exit_tree() -> void:
	if _proj_layer != null:
		for c: Node in _proj_layer.get_children():
			c.queue_free()


func _process(delta: float) -> void:
	_monorail_t = fmod(_monorail_t + delta * 0.095, 1.0)
	_update_camera(delta)
	if _monorail_node != null:
		_monorail_node.queue_redraw()
	if _fx_layer != null:
		_fx_layer.queue_redraw()
	if _paused or _match_ended:
		return

	_hud.update_weapons(_hero.selected_idx, _hero.cooldowns, _hero.energy)
	if (
		Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		and get_viewport().gui_get_hovered_control() == null
	):
		_hero.try_fire(get_global_mouse_position())
	_check_projectile_collisions()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev := event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		if kev.keycode == KEY_ESCAPE:
			_on_pause_toggled()
			return
		if _paused or _match_ended:
			return
		if kev.keycode >= KEY_1 and kev.keycode <= KEY_8:
			_hero.select_weapon(kev.keycode - KEY_1)
			return
		if kev.keycode == KEY_SPACE:
			_hero.trigger_jump()
			return
		if kev.keycode == KEY_SHIFT or kev.keycode == KEY_E:
			_hero.trigger_dash()
			return
	elif event is InputEventMouseButton and not _paused and not _match_ended:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_hero.try_fire(get_global_mouse_position())


func _build_scene_nodes() -> void:
	_audio = AUDIO_SCRIPT.new() as BossShowdownAudio
	_audio.name = "BossAudio"
	add_child(_audio)

	_camera = Camera2D.new()
	_camera.position = Vector2(640.0, 360.0)
	add_child(_camera)
	_camera.make_current()

	_backdrop = Sprite2D.new()
	_backdrop.position = Vector2(640.0, 360.0)
	_backdrop.scale = Vector2(1.07, 1.07)
	if ResourceLoader.exists(BACKDROP_PATH):
		_backdrop.texture = load(BACKDROP_PATH) as Texture2D
	add_child(_backdrop)

	_monorail_node = Node2D.new()
	_monorail_node.z_index = 1
	_monorail_node.draw.connect(_draw_monorail_and_embers)
	add_child(_monorail_node)

	_hero = HERO_SCRIPT.new() as BossHero
	_hero.z_index = 6
	add_child(_hero)

	_boss = BOSS_SCRIPT.new() as RogueRexBoss
	_boss.z_index = 3
	_boss.setup(_hero)
	add_child(_boss)

	_proj_layer = Node2D.new()
	_proj_layer.z_index = 5
	add_child(_proj_layer)

	_fx_layer = Node2D.new()
	_fx_layer.z_index = 8
	_fx_layer.draw.connect(_draw_beams_and_reticle)
	add_child(_fx_layer)

	_hud = HUD_SCRIPT.new() as BossHud
	_hud.layer = 10
	add_child(_hud)


func _wire_signals() -> void:
	_hero.stats_changed.connect(
		func(hp: float, mhp: float, en: float, men: float, sh: float) -> void:
			_hud.update_hero_stats(hp, mhp, en, men, sh, _hero.get_dash_cooldown())
	)
	_hero.weapon_fired.connect(_on_hero_weapon_fired)
	_hero.sfx_requested.connect(func(sfx_name: String) -> void: _audio.play_sfx(sfx_name))
	_hero.shield_absorbed.connect(
		func(gain: float) -> void:
			_spawn_floating_text(
				_hero.global_position + Vector2(0.0, -90.0), "+%d⚡" % int(gain), Color("#00F5D4")
			)
	)
	_hero.hero_defeated.connect(_on_hero_defeated)

	_boss.boss_stats_changed.connect(_hud.update_boss_stats)
	_boss.boss_attack_projectile.connect(_on_boss_attack_projectile)
	_boss.boss_beam_tick.connect(_on_boss_beam_tick)
	_boss.boss_beam_state_changed.connect(_on_boss_beam_state)
	_boss.boss_shake_requested.connect(func(amt: float) -> void: _add_shake(amt))
	_boss.boss_defeated.connect(_on_boss_defeated)

	_audio.mute_changed.connect(_hud.set_muted_state)

	_hud.weapon_picked.connect(func(idx: int) -> void: _hero.select_weapon(idx))
	_hud.jump_pressed.connect(func() -> void: _hero.trigger_jump())
	_hud.dash_pressed.connect(func() -> void: _hero.trigger_dash())
	_hud.move_vec_changed.connect(func(v: Vector2) -> void: _hero.mobile_move_vec = v)
	_hud.pause_toggled.connect(_on_pause_toggled)
	_hud.mute_toggled.connect(func() -> void: _audio.toggle_mute())
	_hud.rematch_requested.connect(_on_rematch_requested)
	_hud.exit_requested.connect(_on_exit_to_menu)


func _add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount * OPTIONS_SCRIPT.get_screen_shake_scale())


func _on_hero_weapon_fired(wpn: Dictionary, muzzle: Vector2, target_pos: Vector2) -> void:
	var wkind: String = str(wpn["kind"])
	var wcol := wpn["color"] as Color
	var base_dmg: float = float(wpn["damage"])
	if wkind == "beam":
		_audio.play_sfx("laser_beam", 60)
	elif wkind == "rocket":
		_audio.play_sfx("heavy_cannon", 90)
	else:
		_audio.play_sfx("rifle", 55)

	if wkind == "beam":
		var hit_pt: Vector2 = target_pos
		if not _boss.is_point_inside_hitbox(hit_pt):
			hit_pt = _boss.get_jaw_world_pos() if target_pos.x > 640.0 else target_pos
		var beam_fx := PROJ_SCRIPT.new() as BossProjectile
		beam_fx.setup_beam(muzzle, hit_pt, wcol, 0.24)
		_proj_layer.add_child(beam_fx)
		if _boss.is_point_inside_hitbox(hit_pt):
			_apply_hit_on_boss(base_dmg, hit_pt, "beam", wcol)
		_add_shake(4.5)
		return

	var base_dir: Vector2 = (target_pos - muzzle).normalized()
	if wkind == "spread":
		for i: int in range(5):
			var ang_off: float = (float(i) - 2.0) * 0.08
			_spawn_player_proj("spread", muzzle, base_dir.rotated(ang_off), 980.0, base_dmg, wcol)
		_add_shake(5.0)
		return

	_spawn_player_proj(wkind, muzzle, base_dir, float(wpn["speed"]), base_dmg, wcol)


func _spawn_player_proj(
	p_kind: String, origin: Vector2, dir: Vector2, spd: float, dmg: float, col: Color
) -> void:
	var p := PROJ_SCRIPT.new() as BossProjectile
	p.setup_projectile(p_kind, origin, dir, spd, dmg, col, false)
	_proj_layer.add_child(p)


func _on_boss_attack_projectile(kind: String, origin: Vector2, target: Vector2, dmg: float) -> void:
	var p := PROJ_SCRIPT.new() as BossProjectile
	var spd: float = 420.0 if kind == "boss_fireball" else 510.0
	var col: Color = Color("#00F5D4") if kind == "boss_fireball" else Color("#FF9F1C")
	p.setup_projectile(kind, origin, (target - origin).normalized(), spd, dmg, col, true)
	_proj_layer.add_child(p)


func _on_boss_beam_state(charging: bool, firing: bool, ratio: float, target: Vector2) -> void:
	_beam_charging = charging
	_beam_firing = firing
	_beam_ratio = ratio
	_beam_target = target


func _on_boss_beam_tick(_origin: Vector2, target: Vector2, dmg: float) -> void:
	if _hero.global_position.distance_to(target) <= 85.0:
		var taken: float = _hero.take_damage(dmg)
		if taken > 0.0:
			_spawn_floating_text(
				_hero.global_position + Vector2(0.0, -70.0),
				"-%d" % int(round(taken)),
				Color("#FF595E")
			)
			_add_shake(7.0)


func _check_projectile_collisions() -> void:
	var projs: Array = _proj_layer.get_children()
	for node: Node in projs:
		if not is_instance_valid(node) or not (node is BossProjectile):
			continue
		var p := node as BossProjectile
		if p.is_effect or p.is_queued_for_deletion():
			continue
		if p.is_boss:
			if p.position.distance_to(_hero.global_position + Vector2(0.0, 20.0)) <= 62.0:
				if p.kind == "boss_shockwave" and _hero.jump_height >= 36.0:
					_spawn_floating_text(
						_hero.global_position + Vector2(0.0, -85.0), "DODGE! ⬆", Color("#00F5D4")
					)
					p.queue_free()
					continue
				var taken: float = _hero.take_damage(p.damage)
				if taken > 0.0:
					_spawn_floating_text(
						_hero.global_position + Vector2(0.0, -70.0),
						"-%d" % int(round(taken)),
						Color("#FF595E")
					)
				_add_shake(8.0)
				_spawn_burst(p.position, p.tint, 52.0)
				p.queue_free()
		else:
			if p.kind == "sonic":
				for other: Node in projs:
					if (
						is_instance_valid(other)
						and other is BossProjectile
						and (other as BossProjectile).is_boss
						and not other.is_queued_for_deletion()
					):
						if (
							p.position.distance_to((other as BossProjectile).position)
							<= p.hit_radius
						):
							_spawn_burst((other as BossProjectile).position, Color("#A855F7"), 58.0)
							other.queue_free()
			if _boss.is_point_inside_hitbox(p.position):
				_apply_hit_on_boss(p.damage, p.position, p.kind, p.tint)
				p.queue_free()


func _apply_hit_on_boss(dmg: float, hit_pos: Vector2, wkind: String, col: Color) -> void:
	var res: Dictionary = _boss.apply_damage(dmg, hit_pos, wkind)
	var final_d: int = int(res["damage"])
	if final_d <= 0:
		return
	var rad: float = 98.0 if wkind == "rocket" else 56.0
	_spawn_burst(hit_pos, col, rad)
	var tag: String = "CRIT! -%d" % final_d if bool(res["crit"]) else "-%d" % final_d
	if wkind == "cryo":
		tag += " ❄️"
	elif wkind == "emp":
		tag += " ⚡"
	_spawn_floating_text(hit_pos, tag, Color("#FFD93D") if bool(res["crit"]) else Color.WHITE)
	if wkind == "rocket":
		_add_shake(11.0)


func _spawn_burst(pos: Vector2, col: Color, radius: float) -> void:
	var fx := PROJ_SCRIPT.new() as BossProjectile
	fx.setup_burst(pos, col, radius)
	_proj_layer.add_child(fx)


func _spawn_floating_text(pos: Vector2, txt: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = txt
	if _font != null:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 0.95))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.position = pos + Vector2(-28.0, -14.0)
	_proj_layer.add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 44.0, 0.65)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.tween_callback(lbl.queue_free)


func _draw_monorail_and_embers() -> void:
	var t: float = _monorail_t
	var mt: float = 1.0 - t
	var p: Vector2 = mt * mt * MONORAIL_START + 2.0 * mt * t * MONORAIL_MID + t * t * MONORAIL_END
	var tang: Vector2 = (
		(2.0 * mt * (MONORAIL_MID - MONORAIL_START) + 2.0 * t * (MONORAIL_END - MONORAIL_MID))
		.normalized()
	)
	var nrm := Vector2(-tang.y, tang.x)
	var body := PackedVector2Array(
		[
			p - tang * 36.0 + nrm * 6.0,
			p + tang * 36.0 + nrm * 6.0,
			p + tang * 30.0 - nrm * 7.0,
			p - tang * 30.0 - nrm * 7.0,
		]
	)
	_monorail_node.draw_colored_polygon(body, Color("#E2E8F0"))
	_monorail_node.draw_line(p - tang * 26.0, p + tang * 26.0, Color("#00F5D4"), 3.0)


func _draw_beams_and_reticle() -> void:
	var jaw: Vector2 = _boss.get_jaw_world_pos()
	if _beam_charging:
		_fx_layer.draw_circle(jaw, 18.0 + 28.0 * _beam_ratio, Color(0.0, 0.96, 0.85, 0.45))
		_fx_layer.draw_line(
			jaw, _beam_target, Color(0.0, 0.96, 0.85, 0.25 + 0.35 * _beam_ratio), 3.0
		)
	elif _beam_firing:
		_fx_layer.draw_line(jaw, _beam_target, Color(0.0, 0.88, 1.0, 0.42), 34.0)
		_fx_layer.draw_line(jaw, _beam_target, Color.WHITE, 10.0)

	if not _match_ended and not _paused:
		var mpos: Vector2 = get_global_mouse_position()
		var wpn: Dictionary = WEAPON_CATALOG.get_weapon(_hero.selected_idx)
		var rcol := wpn["color"] as Color
		_fx_layer.draw_arc(mpos, 16.0, 0.0, TAU, 24, rcol, 2.0)
		_fx_layer.draw_line(mpos - Vector2(22.0, 0.0), mpos - Vector2(8.0, 0.0), rcol, 2.0)
		_fx_layer.draw_line(mpos + Vector2(8.0, 0.0), mpos + Vector2(22.0, 0.0), rcol, 2.0)


func _update_camera(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 26.0)
	var mpos: Vector2 = get_global_mouse_position()
	var parallax := Vector2(
		clampf((mpos.x - 640.0) * 0.025, -18.0, 18.0),
		clampf((mpos.y - 360.0) * 0.025, -12.0, 12.0)
	)
	var offset_shake := Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	_camera.position = Vector2(640.0, 360.0) + parallax + offset_shake


func _on_pause_toggled() -> void:
	if _match_ended:
		return
	_paused = not _paused
	_boss.set_process(not _paused)
	_hero.set_process(not _paused)
	_hud.set_paused_ui(_paused)


func _on_boss_defeated() -> void:
	if _match_ended:
		return
	_match_ended = true
	if DisplayServer.get_name() != "headless":
		var cs: Node = get_node_or_null("/root/CampaignState")
		if cs != null and cs.has_method("award_commander_xp"):
			cs.call("award_commander_xp", 150)
	_audio.play_sfx("fanfare")
	_hud.show_end_screen(true)


func _on_hero_defeated() -> void:
	if _match_ended:
		return
	_match_ended = true
	_hud.show_end_screen(false)


func _on_rematch_requested() -> void:
	_match_ended = false
	_paused = false
	for c: Node in _proj_layer.get_children():
		c.queue_free()
	_hero.set_process(true)
	_boss.set_process(true)
	_hero.reset_hero()
	_boss.reset_boss()
	_hud.hide_end_screen()
	_hud.set_paused_ui(false)


func _on_exit_to_menu() -> void:
	FLOW.mark_intro_shown_this_session()
	if not FLOW.go_to_scene(get_tree(), _return_scene):
		FLOW.return_to_main_menu(get_tree())


func _run_boss_smoke_test() -> void:
	assert(WEAPON_CATALOG.get_count() == 8, "Expected 8 cyber weapons")
	_hero.set_aim_override(Vector2(900.0, 110.0))
	var ang_up: Vector2 = _hero.get_aim_angles()
	_hero.set_aim_override(Vector2(900.0, 620.0))
	var ang_down: Vector2 = _hero.get_aim_angles()
	assert(absf(ang_up.x - ang_down.x) > 0.4, "Shoulder must rotate when aiming up vs down")
	assert(absf(ang_up.y - ang_down.y) > 0.08, "Elbow must articulate when aiming up vs down")

	var pos0: Vector2 = _hero.position
	_hero.mobile_move_vec = Vector2(1.0, -1.0)
	_hero._process(0.18)
	assert(absf(_hero.position.x - pos0.x) > 10.0, "Hero must move in X")
	assert(absf(_hero.position.y - pos0.y) > 10.0, "Hero must move in 2D depth (Y)")
	_hero.mobile_move_vec = Vector2.ZERO
	assert(_hero.trigger_jump(), "Hero jump failed")
	_hero._process(0.08)
	assert(_hero.jump_height > 20.0, "Hero jump height must increase")
	_hero.reset_hero()

	for i: int in range(8):
		_hero.select_weapon(i)
		_hero.energy = 100.0
		_hero.cooldowns[i] = 0.0
		assert(_hero.try_fire(_boss.get_jaw_world_pos()), "Weapon fire failed: %d" % i)
	assert(_hero.is_shield_active(), "Holo shield must activate on weapon 8")
	var dmg_with_shield: float = _hero.take_damage(50.0)
	assert(dmg_with_shield < 10.0, "Shield must reduce incoming damage")
	_boss.apply_damage(40.0, _boss.get_jaw_world_pos(), "cryo")
	_boss.apply_damage(40.0, _boss.get_core_world_pos(), "emp")
	_boss.apply_damage(1000.0, _boss.get_jaw_world_pos(), "beam")
	assert(_boss.phase >= 2, "Boss phase transition failed")
	_boss.apply_damage(2000.0, _boss.get_jaw_world_pos(), "rocket")
	assert(_match_ended and _boss.hp <= 0.0, "Victory trigger failed")
	print("BOSS_SHOWDOWN_SMOKE_OK: weapons=8 phase=%d" % _boss.phase)
	get_tree().quit(0)
