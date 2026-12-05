class_name DeusIntroFx
extends RefCounted

# cspell:disable
## دوال الرسم والمؤثرات البصرية الإجرائية للمقدمة السينمائية (Scanlines، الشبكة، الموجة، اللمعان، الجسيمات).


static func seed_embers(count: int = 56) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(count):
		var fx: float = fmod(float(i * 73 + 19) / 100.0, 1.0)
		var fy: float = fmod(float(i * 41 + 7) / 100.0, 1.0)
		var spd: float = 0.032 + float(i % 6) * 0.014
		var sz: float = 1.8 + float(i % 4) * 0.85
		var trail: float = 12.0 + float(i % 5) * 6.5
		out.append({
			"x": fx,
			"y": fy,
			"speed": spd,
			"size": sz,
			"trail": trail,
			"phase": float(i) * 0.65,
			"fg": (i % 4 == 0),
		})
	return out


static func make_radial_texture(colors: PackedColorArray, offsets: PackedFloat32Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = colors
	g.offsets = offsets
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t


static func draw_scanlines(ctrl: Control) -> void:
	if ctrl == null:
		return
	var vp: Vector2 = ctrl.size
	var y: float = 0.0
	var line_col := Color(0.0, 0.85, 1.0, 0.03)
	while y < vp.y:
		ctrl.draw_line(Vector2(0.0, y), Vector2(vp.x, y), line_col, 1.0)
		y += 3.0
	var x: float = 0.0
	while x < vp.x:
		ctrl.draw_line(Vector2(x, 0.0), Vector2(x, vp.y), Color(0.0, 0.55, 0.8, 0.025), 1.0)
		x += 64.0


static func draw_grid_overlay(
	ctrl: Control,
	phase: float,
	elapsed: float,
	accent: Color,
	signal_blackout: bool,
	shockwave_timer: float,
	shockwave_color: Color,
	embers: Array[Dictionary]
) -> void:
	if ctrl == null:
		return
	var vp: Vector2 = ctrl.size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var center := Vector2(vp.x * 0.5, vp.y * 0.47)
	var pulse: float = 0.5 + 0.5 * sin(phase)

	# حلقات الهالة المركزية
	ctrl.draw_circle(center, 290.0 + pulse * 22.0, Color(accent.r, accent.g, accent.b, 0.05))
	ctrl.draw_circle(center, 185.0 + pulse * 12.0, Color(accent.r, accent.g, accent.b, 0.045))
	ctrl.draw_arc(center, 290.0 + pulse * 22.0, 0.0, TAU, 64, Color(accent.r, accent.g, accent.b, 0.11), 1.2)
	ctrl.draw_arc(center, 185.0 + pulse * 12.0, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.08), 1.0)

	# جسيمات بيانات صاعدة (Cyber Embers) بذيول وتوهج واضح في الخلفية
	for e: Dictionary in embers:
		if bool(e.get("fg", false)):
			continue
		var ex: float = float(e["x"]) * vp.x
		var ey: float = float(e["y"]) * vp.y
		var sz: float = float(e["size"])
		var tr_len: float = float(e.get("trail", 14.0))
		var twk: float = 0.40 + 0.60 * (0.5 + 0.5 * sin(phase * 2.2 + float(e["phase"])))
		ctrl.draw_line(Vector2(ex, ey), Vector2(ex, ey + tr_len), Color(accent.r, accent.g, accent.b, 0.28 * twk), maxf(1.2, sz * 0.55))
		ctrl.draw_circle(Vector2(ex, ey), sz * 2.2, Color(accent.r, accent.g, accent.b, 0.18 * twk))
		ctrl.draw_circle(Vector2(ex, ey), sz, Color(lerpf(accent.r, 1.0, 0.45), lerpf(accent.g, 1.0, 0.45), lerpf(accent.b, 1.0, 0.45), 0.72 * twk))

	# موجة الإشارة الحيوية أسفل اللوحة
	var wave_y: float = vp.y - 168.0
	var pts := PackedVector2Array()
	var steps: int = 72
	for s_idx: int in range(steps + 1):
		var t_x: float = float(s_idx) / float(steps)
		var px: float = lerpf(56.0, vp.x - 56.0, t_x)
		var amp: float = 0.0
		if signal_blackout:
			amp = (sin(t_x * 90.0 + elapsed * 32.0) * 2.5) if fmod(t_x + elapsed * 0.7, 0.33) < 0.04 else 0.0
		else:
			var env: float = sin(t_x * PI)
			amp = (sin(t_x * 18.0 - elapsed * 5.2) * 10.0 + cos(t_x * 34.0 + elapsed * 3.1) * 5.0) * env
		pts.append(Vector2(px, wave_y + amp))
	var wave_col: Color = Color(1.0, 0.32, 0.32, 0.68) if signal_blackout else Color(accent.r, accent.g, accent.b, 0.52)
	ctrl.draw_polyline(pts, wave_col, 1.8)

	# موجة صدمة متوسعة عند استيقاظ DEUS أو الضغط على بدء التزامن
	if shockwave_timer > 0.0:
		var sw_t: float = 1.0 - (shockwave_timer / 0.85)
		var sw_r: float = lerpf(40.0, maxf(vp.x, vp.y) * 0.62, sw_t)
		var sw_a: float = (1.0 - sw_t) * 0.75
		ctrl.draw_arc(center, sw_r, 0.0, TAU, 72, Color(shockwave_color.r, shockwave_color.g, shockwave_color.b, sw_a), 3.0)

	# شبكة أفقية خافتة أسفل المشهد
	var glow_col := Color(accent.r, accent.g, accent.b, 0.036 + pulse * 0.016)
	var x: float = 0.0
	while x < vp.x:
		ctrl.draw_line(Vector2(x, vp.y * 0.67), Vector2(x, vp.y), glow_col, 1.0)
		x += 48.0
	var yy: float = vp.y * 0.67
	while yy < vp.y:
		var t: float = (yy - vp.y * 0.67) / maxf(vp.y * 0.33, 1.0)
		var alpha: float = glow_col.a * (1.0 - t)
		ctrl.draw_line(Vector2(0.0, yy), Vector2(vp.x, yy), Color(glow_col.r, glow_col.g, glow_col.b, alpha), 1.0)
		yy += 32.0


static func draw_title_sheen(ctrl: Control, sheen_t: float, accent: Color) -> void:
	if ctrl == null or sheen_t < 0.0 or sheen_t > 1.0:
		return
	var s: Vector2 = ctrl.size
	if s.x <= 4.0 or s.y <= 4.0:
		return
	var sweep_x: float = lerpf(s.x + 80.0, -80.0, sheen_t)
	var fade_env: float = sin(sheen_t * PI)
	var beam_w: float = 54.0
	var pts := PackedVector2Array([
		Vector2(sweep_x - beam_w * 0.5, 4.0),
		Vector2(sweep_x + beam_w * 0.5, 4.0),
		Vector2(sweep_x + beam_w * 0.5 - 24.0, s.y - 4.0),
		Vector2(sweep_x - beam_w * 0.5 - 24.0, s.y - 4.0),
	])
	ctrl.draw_colored_polygon(pts, Color(lerpf(accent.r, 1.0, 0.65), lerpf(accent.g, 1.0, 0.65), lerpf(accent.b, 1.0, 0.65), 0.32 * fade_env))
	ctrl.draw_line(Vector2(sweep_x - 4.0, 6.0), Vector2(sweep_x - 28.0, s.y - 6.0), Color(1.0, 1.0, 1.0, 0.55 * fade_env), 2.5)


static func draw_rule_fx(ctrl: Control, accent: Color, rule_w_current: float, rule_expand_t: float) -> void:
	if ctrl == null or rule_w_current <= 1.0:
		return
	var cx: float = ctrl.size.x * 0.5
	var cy: float = 7.0
	var half_w: float = rule_w_current * 0.5
	ctrl.draw_line(Vector2(cx - half_w, cy), Vector2(cx + half_w, cy), Color(accent.r, accent.g, accent.b, 0.35), 7.0)
	if rule_expand_t > 0.02 and rule_expand_t < 0.98:
		var spark_a: float = 1.0 - rule_expand_t * 0.3
		ctrl.draw_circle(Vector2(cx - half_w, cy), 4.2, Color(1.0, 1.0, 1.0, 0.85 * spark_a))
		ctrl.draw_circle(Vector2(cx + half_w, cy), 4.2, Color(1.0, 1.0, 1.0, 0.85 * spark_a))


static func draw_fg_embers(ctrl: Control, phase: float, accent: Color, embers: Array[Dictionary]) -> void:
	if ctrl == null:
		return
	var vp: Vector2 = ctrl.size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	for e: Dictionary in embers:
		if not bool(e.get("fg", false)):
			continue
		var ex: float = float(e["x"]) * vp.x
		var ey: float = float(e["y"]) * vp.y
		var sz: float = float(e["size"])
		var tr_len: float = float(e.get("trail", 14.0))
		var twk: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(phase * 2.6 + float(e["phase"])))
		ctrl.draw_line(Vector2(ex, ey), Vector2(ex, ey + tr_len), Color(accent.r, accent.g, accent.b, 0.22 * twk), 1.4)
		ctrl.draw_circle(Vector2(ex, ey), sz * 2.0, Color(accent.r, accent.g, accent.b, 0.14 * twk))
		ctrl.draw_circle(Vector2(ex, ey), sz * 0.9, Color(1.0, 1.0, 1.0, 0.55 * twk))
# cspell:enable
