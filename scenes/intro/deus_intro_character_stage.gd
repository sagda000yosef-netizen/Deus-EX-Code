class_name DeusIntroCharacterStage
extends Control

# cspell:disable
## مسرح استعراض الشخصيات السينمائي (v3.0) للمقدمة:
## - يعرض أبطال وجنود الفصائل الخمسة بحجم بطولي مع منصات هولوغرامية، حزم إضاءة، وتأثير Parallax مع الماوس.
## - يعرض أنيميشن البطل الحي (hero_sprite_frames.tres) في لوحة استيقاظ DEUS.
## - يحاكي مواجهة Cyber-Olympics حية (انخفاض SYNC -> STANDBY 5.0s) في اللوحة الرابعة.
## - يدعم إبراز أي فصيل تفاعلياً عند تمرير المؤشر على بطاقات الفصائل الخمسة واللوحة الختامية.

const DATA := preload("res://scenes/intro/deus_intro_data.gd")

var _tex_loader: Callable = Callable()
var _frames_loader: Callable = Callable()
var _mode: String = "prime_core"
var _accent: Color = Color("#00D4FF")
var _actors: Array[Dictionary] = []
var _elapsed: float = 0.0
var _reveal_t: float = 0.0
var _mouse_norm: Vector2 = Vector2.ZERO
var _spotlight_faction_id: String = ""
var _signal_blackout: bool = false
var _hero_anim: AnimatedSprite2D = null


func configure_loaders(tex_loader: Callable, frames_loader: Callable = Callable()) -> void:
	_tex_loader = tex_loader
	_frames_loader = frames_loader


func set_spotlight_faction(faction_id: String) -> void:
	var next_id: String = faction_id.to_lower().strip_edges()
	if _spotlight_faction_id == next_id:
		return
	_spotlight_faction_id = next_id
	queue_redraw()


func get_spotlight_faction() -> String:
	return _spotlight_faction_id


func set_diorama(kind: String, accent: Color, signal_blackout: bool = false) -> void:
	_mode = kind
	_accent = accent
	_signal_blackout = signal_blackout
	_spotlight_faction_id = ""
	_actors.clear()

	var specs: Array = DATA.STAGE_DIORAMAS.get(kind, []) as Array
	for raw_item: Variant in specs:
		if not (raw_item is Dictionary):
			continue
		var spec: Dictionary = raw_item as Dictionary
		var path: String = str(spec.get("path", ""))
		var tex: Texture2D = null
		if not path.is_empty() and _tex_loader.is_valid():
			tex = _tex_loader.call(path) as Texture2D
		if tex == null:
			continue
		_actors.append({
			"tex": tex,
			"anchor_x": float(spec.get("anchor_x", 0.5)),
			"anchor_y": float(spec.get("anchor_y", 0.82)),
			"target_height": float(spec.get("target_height", 240.0)),
			"accent": Color.from_string(str(spec.get("accent", "#00D4FF")), _accent),
			"flip_h": bool(spec.get("flip_h", false)),
			"depth_layer": float(spec.get("depth_layer", 1.0)),
			"faction_id": str(spec.get("faction_id", "")),
			"label": str(spec.get("label", "")),
		})

	_sync_live_hero_sprite()
	queue_redraw()


func _sync_live_hero_sprite() -> void:
	if _mode != "deus_awakening":
		if _hero_anim != null:
			_hero_anim.visible = false
			if _hero_anim.is_playing():
				_hero_anim.stop()
		return

	if _hero_anim == null:
		var sf: SpriteFrames = null
		if _frames_loader.is_valid():
			sf = _frames_loader.call(DATA.ASSET_DEUS_HERO_FRAMES) as SpriteFrames
		elif ResourceLoader.exists(DATA.ASSET_DEUS_HERO_FRAMES):
			sf = load(DATA.ASSET_DEUS_HERO_FRAMES) as SpriteFrames
		if sf == null:
			return
		_hero_anim = AnimatedSprite2D.new()
		_hero_anim.name = "HeroLivePreview"
		_hero_anim.sprite_frames = sf
		_hero_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_hero_anim.scale = Vector2(0.86, 0.86)
		add_child(_hero_anim)

	_hero_anim.visible = true
	if _hero_anim.sprite_frames != null and _hero_anim.sprite_frames.has_animation(&"strike"):
		_hero_anim.play(&"strike")


func step_visuals(elapsed: float, reveal_t: float, mouse_norm: Vector2) -> void:
	_elapsed = elapsed
	_reveal_t = reveal_t
	_mouse_norm = mouse_norm

	if _hero_anim != null and _hero_anim.visible:
		var vp: Vector2 = size
		if vp.x > 4.0 and vp.y > 4.0:
			var px: float = vp.x * 0.50 + _mouse_norm.x * 16.0
			var py: float = vp.y * 0.84 + sin(_elapsed * 2.2) * 3.0 + _mouse_norm.y * 6.0
			_hero_anim.position = Vector2(px, py - 92.0)
			var enter_t: float = clampf(_reveal_t / 0.48, 0.0, 1.0)
			_hero_anim.modulate = Color(1.0, 1.0, 1.0, enter_t * 0.92)
			if _reveal_t > 0.75 and _hero_anim.sprite_frames != null:
				var next_anim: StringName = &"walk" if _hero_anim.sprite_frames.has_animation(&"walk") else &"idle"
				if _hero_anim.animation != next_anim:
					_hero_anim.play(next_anim)
	queue_redraw()


func cleanup() -> void:
	_actors.clear()
	_tex_loader = Callable()
	_frames_loader = Callable()
	if _hero_anim != null and is_instance_valid(_hero_anim):
		if _hero_anim.is_playing():
			_hero_anim.stop()
		_hero_anim.sprite_frames = null
		if _hero_anim.get_parent() == self:
			remove_child(_hero_anim)
		_hero_anim.free()
	_hero_anim = null


func _exit_tree() -> void:
	cleanup()


func _draw() -> void:
	var vp: Vector2 = size
	if vp.x <= 8.0 or vp.y <= 8.0:
		return

	var reveal_alpha: float = clampf(_reveal_t / 0.42, 0.0, 1.0)
	var is_title_card: bool = (_mode == "title_card")
	var base_opacity: float = 0.72 if is_title_card else (0.34 if _signal_blackout else 0.86)

	for i: int in range(_actors.size()):
		var act: Dictionary = _actors[i]
		var tex: Texture2D = act.get("tex") as Texture2D
		if tex == null:
			continue
		var actor_col: Color = act.get("accent", _accent) as Color
		var depth_w: float = float(act.get("depth_layer", 1.0))
		var fac_id: String = str(act.get("faction_id", ""))
		var is_spot: bool = (not _spotlight_faction_id.is_empty() and fac_id == _spotlight_faction_id)
		var dim_other: bool = (not _spotlight_faction_id.is_empty() and fac_id != _spotlight_faction_id)

		var hover_boost: float = 1.14 if is_spot else (0.94 if dim_other else 1.0)
		var alpha_mult: float = 1.0 if is_spot else (0.42 if dim_other else 1.0)
		var final_alpha: float = clampf(reveal_alpha * base_opacity * alpha_mult, 0.0, 1.0)

		var bob: float = sin(_elapsed * 1.9 + float(i) * 1.35) * 4.5 * depth_w
		var par_x: float = _mouse_norm.x * 18.0 * depth_w
		var par_y: float = _mouse_norm.y * 8.0 * depth_w
		if _signal_blackout:
			par_x += sin(_elapsed * 38.0 + float(i) * 7.0) * 3.5

		var foot := Vector2(vp.x * float(act.get("anchor_x", 0.5)) + par_x, vp.y * float(act.get("anchor_y", 0.82)) + par_y)
		var target_h: float = float(act.get("target_height", 240.0)) * hover_boost
		var aspect: float = float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)
		var draw_size := Vector2(target_h * aspect, target_h)
		var top_left := Vector2(foot.x - draw_size.x * 0.5, foot.y - draw_size.y + bob)

		# 1) شعاع ضوئي عمودي خلف البطل
		var beam_half_top: float = draw_size.x * 0.24
		var beam_half_bot: float = draw_size.x * 0.56
		var beam_pts := PackedVector2Array([
			Vector2(foot.x - beam_half_top, maxf(0.0, top_left.y - 90.0)),
			Vector2(foot.x + beam_half_top, maxf(0.0, top_left.y - 90.0)),
			Vector2(foot.x + beam_half_bot, foot.y + 8.0),
			Vector2(foot.x - beam_half_bot, foot.y + 8.0),
		])
		var beam_a: float = (0.16 if is_spot else 0.075) * final_alpha
		draw_colored_polygon(beam_pts, Color(actor_col.r, actor_col.g, actor_col.b, beam_a))

		# 2) منصة إيزومترية مضيئة أسفل القدمين
		var ped_r: float = maxf(44.0, draw_size.x * 0.44)
		draw_set_transform(foot + Vector2(0.0, 4.0), 0.0, Vector2(1.0, 0.38))
		draw_circle(Vector2.ZERO, ped_r, Color(actor_col.r, actor_col.g, actor_col.b, 0.14 * final_alpha))
		draw_arc(Vector2.ZERO, ped_r, 0.0, TAU, 36, Color(actor_col.r, actor_col.g, actor_col.b, (0.85 if is_spot else 0.48) * final_alpha), 2.4)
		var spin_a: float = _elapsed * (1.4 if is_spot else 0.75) + float(i)
		draw_arc(Vector2.ZERO, ped_r * 1.18, spin_a, spin_a + PI * 0.65, 18, Color(1.0, 1.0, 1.0, 0.45 * final_alpha), 1.8)
		draw_arc(Vector2.ZERO, ped_r * 1.18, spin_a + PI, spin_a + PI * 1.65, 18, Color(actor_col.r, actor_col.g, actor_col.b, 0.55 * final_alpha), 1.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 3) توهج حواف خلفي خفيف (Rim Halo) + رسم الشخصية كاملة
		var draw_rect_main := Rect2(top_left, draw_size)
		var rim_rect := draw_rect_main.grow(4.0 if not is_spot else 7.0)
		var flip_h: bool = bool(act.get("flip_h", false))
		if flip_h:
			draw_rect_main.size.x = -draw_rect_main.size.x
			draw_rect_main.position.x += draw_size.x
			rim_rect.size.x = -rim_rect.size.x
			rim_rect.position.x += draw_size.x + (8.0 if not is_spot else 14.0)

		draw_texture_rect(tex, rim_rect, false, Color(actor_col.r, actor_col.g, actor_col.b, (0.34 if is_spot else 0.18) * final_alpha))
		var body_tint := Color(1.0, 1.0, 1.0, final_alpha)
		if _signal_blackout:
			body_tint = Color(0.95, 0.35, 0.35, final_alpha * 0.72)
		draw_texture_rect(tex, draw_rect_main, false, body_tint)

		# 4) خط مسح ضوئي عند ظهور الشخصية
		if _reveal_t < 0.90:
			var scan_p: float = clampf(_reveal_t / 0.90, 0.0, 1.0)
			var sy: float = lerpf(foot.y, top_left.y, scan_p)
			draw_line(Vector2(foot.x - ped_r, sy), Vector2(foot.x + ped_r, sy), Color(actor_col.r, actor_col.g, actor_col.b, (1.0 - scan_p) * 0.85), 2.5, true)

	# 5) عرض مواجهة السايبر-أولمبياد الحية (SYNC -> STANDBY 5.0s) في اللوحة الرابعة
	if _mode == "cyber_olympics":
		_draw_cyber_olympics_duel(vp, reveal_alpha)


func _draw_cyber_olympics_duel(vp: Vector2, reveal_alpha: float) -> void:
	if reveal_alpha < 0.05:
		return
	var cycle_t: float = fmod(_elapsed, 4.2)
	var left_muzzle := Vector2(vp.x * 0.17, vp.y * 0.62)
	var right_target := Vector2(vp.x * 0.84, vp.y * 0.64)
	var right_bar_pos := Vector2(vp.x * 0.87, vp.y * 0.44)
	var left_bar_pos := Vector2(vp.x * 0.13, vp.y * 0.44)

	# شريط تزامن DEUS (100% مستقر)
	_draw_sync_gauge(left_bar_pos, 1.0, Color("#00D4FF"), false, reveal_alpha)

	# نبضات طاقة غير مميتة تنطلق من DEUS إلى ARES خلال أول ثانيتين من الدورة
	var in_standby: bool = cycle_t >= 2.0
	var sync_ratio: float = 0.0 if in_standby else clampf(1.0 - (cycle_t / 2.0), 0.0, 1.0)
	_draw_sync_gauge(right_bar_pos, sync_ratio, Color("#F59E0B") if in_standby else Color("#FB923C"), in_standby, reveal_alpha)

	if not in_standby:
		var bolt_t: float = fmod(cycle_t, 0.65) / 0.65
		var bx: float = lerpf(left_muzzle.x, right_target.x, bolt_t)
		var by: float = lerpf(left_muzzle.y, right_target.y, bolt_t) - sin(bolt_t * PI) * 28.0
		var bolt_p := Vector2(bx, by)
		draw_line(bolt_p - Vector2(28.0, 0.0), bolt_p, Color(0.0, 0.83, 1.0, 0.72 * reveal_alpha), 4.0, true)
		draw_circle(bolt_p, 6.0, Color(0.0, 1.0, 0.85, 0.9 * reveal_alpha))
		if bolt_t > 0.85:
			draw_circle(right_target, 22.0 * (1.0 - (bolt_t - 0.85) / 0.15), Color(0.0, 0.94, 1.0, 0.5 * reveal_alpha))
	else:
		# حلقة إعادة المعايرة STANDBY 5.0s حول آلية ARES
		var sb_p: float = clampf((cycle_t - 2.0) / 2.2, 0.0, 1.0)
		var ring_c := Vector2(vp.x * 0.87, vp.y * 0.66)
		draw_arc(ring_c, 84.0, 0.0, TAU, 36, Color(0.96, 0.62, 0.04, 0.28 * reveal_alpha), 4.0)
		draw_arc(ring_c, 84.0, -PI * 0.5, -PI * 0.5 + TAU * sb_p, 36, Color(0.98, 0.75, 0.14, 0.92 * reveal_alpha), 5.0, true)


func _draw_sync_gauge(center: Vector2, ratio: float, col: Color, is_standby: bool, alpha: float) -> void:
	var w: float = 96.0
	var h: float = 8.0
	var rect := Rect2(center.x - w * 0.5, center.y, w, h)
	draw_rect(rect.grow(2.0), Color(0.02, 0.05, 0.12, 0.85 * alpha), true)
	draw_rect(Rect2(rect.position.x, rect.position.y, w * clampf(ratio, 0.0, 1.0), h), Color(col.r, col.g, col.b, alpha), true)
	draw_rect(rect.grow(2.0), Color(col.r, col.g, col.b, 0.78 * alpha), false, 1.5)
	var fnt: Font = ThemeDB.fallback_font
	if fnt != null:
		var lbl: String = "STANDBY 5s" if is_standby else ("SYNC %d%%" % int(round(ratio * 100.0)))
		draw_string(fnt, Vector2(center.x - 54.0, center.y - 6.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 108.0, 12, Color(col.r, col.g, col.b, alpha))
# cspell:enable
