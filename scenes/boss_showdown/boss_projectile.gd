class_name BossProjectile
extends Node2D
## Handles player weapon bolts/beams/rockets/sonic waves and boss fireballs/shockwaves.

var kind: String = "bolt"
var velocity := Vector2.ZERO
var damage: float = 20.0
var is_boss: bool = false
var tint := Color("#00F5D4")
var beam_end := Vector2.ZERO
var life: float = 2.0
var max_life: float = 2.0
var hit_radius: float = 22.0
var is_effect: bool = false


func setup_projectile(
	p_kind: String,
	start_pos: Vector2,
	dir: Vector2,
	speed: float,
	p_dmg: float,
	p_col: Color,
	boss: bool
) -> void:
	kind = p_kind
	position = start_pos
	velocity = dir.normalized() * speed
	damage = p_dmg
	tint = p_col
	is_boss = boss
	max_life = 2.8 if not boss else 3.8
	life = max_life
	hit_radius = 42.0 if kind == "sonic" else (28.0 if kind == "boss_fireball" else 22.0)


func setup_beam(start_pos: Vector2, end_pos: Vector2, p_col: Color, duration: float = 0.22) -> void:
	kind = "beam"
	is_effect = true
	position = start_pos
	beam_end = end_pos - start_pos
	tint = p_col
	max_life = duration
	life = duration


func setup_burst(center_pos: Vector2, p_col: Color, radius: float = 68.0) -> void:
	kind = "burst"
	is_effect = true
	position = center_pos
	tint = p_col
	hit_radius = radius
	max_life = 0.28
	life = 0.28


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if not is_effect:
		position += velocity * delta
		if kind == "sonic":
			hit_radius = minf(115.0, hit_radius + delta * 120.0)
	queue_redraw()


func _draw() -> void:
	var ratio: float = clampf(life / maxf(0.01, max_life), 0.0, 1.0)
	if kind == "beam":
		draw_line(Vector2.ZERO, beam_end, Color(tint.r, tint.g, tint.b, 0.35 * ratio), 18.0)
		draw_line(Vector2.ZERO, beam_end, Color(1.0, 1.0, 1.0, 0.92 * ratio), 5.0)
		return
	if kind == "burst":
		var r: float = hit_radius * (1.0 - ratio * 0.65)
		draw_circle(Vector2.ZERO, r * 0.55, Color(tint.r, tint.g, tint.b, 0.38 * ratio))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.85 * ratio), 4.0)
		return
	if kind == "sonic":
		draw_arc(
			Vector2.ZERO, hit_radius * 0.62, -1.1, 1.1, 18, Color(tint.r, tint.g, tint.b, 0.85), 5.0
		)
		draw_arc(Vector2.ZERO, hit_radius * 0.42, -1.0, 1.0, 14, Color(1.0, 1.0, 1.0, 0.75), 3.0)
		return
	if kind == "boss_shockwave":
		draw_line(Vector2(-10.0, -34.0), Vector2(-10.0, 12.0), Color("#F59E0B"), 8.0)
		draw_arc(Vector2.ZERO, 34.0, -1.7, 1.7, 16, Color("#FDE68A"), 4.5)
		return
	if kind == "boss_fireball":
		draw_circle(Vector2.ZERO, 22.0, Color(0.0, 0.85, 1.0, 0.38))
		draw_circle(Vector2.ZERO, 14.0, Color("#00F5D4"))
		draw_circle(Vector2(-3.0, -3.0), 7.0, Color.WHITE)
		return
	var tail: Vector2 = -velocity.normalized() * (28.0 if kind == "rocket" else 18.0)
	var rad: float = 10.0 if kind == "rocket" else 6.5
	draw_line(tail, Vector2.ZERO, Color(tint.r, tint.g, tint.b, 0.75), rad * 1.4)
	draw_circle(Vector2.ZERO, rad, tint)
	draw_circle(Vector2.ZERO, rad * 0.55, Color.WHITE)
