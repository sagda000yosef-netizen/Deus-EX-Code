class_name RTSVisualFX
extends RefCounted

## أدوات المؤثرات البصرية الموحدة (Shaders + ظلال التلامس + الجسيمات).
## متوافقة مع GL Compatibility وتتحقق من وضع headless لتفادي أي عبء أثناء الاختبارات.

const ENTITY_SHADER_PATH: String = "res://assets/shaders/deus_entity_fx.gdshader"
const FOG_SHADER_PATH: String = "res://assets/shaders/deus_smooth_fog.gdshader"

static var _entity_shader: Shader = null
static var _fog_shader: Shader = null
static var _shadow_tex: ImageTexture = null


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func faction_accent(faction_id: String) -> Color:
	match faction_id:
		"ares":
			return Color("#FB923C")
		"gaia":
			return Color("#00FFA3")
		"oracle":
			return Color("#B388FF")
		"prometheus":
			return Color("#FFD740")
		_:
			return Color("#00D4FF")


static func create_entity_material(accent: Color = Color("#00D4FF")) -> ShaderMaterial:
	if _entity_shader == null and ResourceLoader.exists(ENTITY_SHADER_PATH):
		_entity_shader = load(ENTITY_SHADER_PATH) as Shader
	var mat := ShaderMaterial.new()
	if _entity_shader != null:
		mat.shader = _entity_shader
	mat.set_shader_parameter("holo_color", accent)
	mat.set_shader_parameter("hit_flash", 0.0)
	mat.set_shader_parameter("standby_amount", 0.0)
	mat.set_shader_parameter("build_progress", 1.0)
	return mat


static func create_fog_material(map_size: Vector2i) -> ShaderMaterial:
	if _fog_shader == null and ResourceLoader.exists(FOG_SHADER_PATH):
		_fog_shader = load(FOG_SHADER_PATH) as Shader
	var mat := ShaderMaterial.new()
	if _fog_shader != null:
		mat.shader = _fog_shader
	mat.set_shader_parameter(
		"tex_pixel_size",
		Vector2(1.0 / maxf(float(map_size.x), 1.0), 1.0 / maxf(float(map_size.y), 1.0))
	)
	return mat


static func create_contact_shadow_texture() -> ImageTexture:
	if _shadow_tex != null:
		return _shadow_tex
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var nx: float = (float(x) + 0.5 - half) / half
			var ny: float = (float(y) + 0.5 - half) / half
			var dist: float = sqrt(nx * nx + ny * ny)
			var alpha: float = pow(1.0 - clampf(dist, 0.0, 1.0), 1.8) * 0.56
			img.set_pixel(x, y, Color(0.01, 0.02, 0.05, alpha))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


static func attach_contact_shadow(parent: Node2D, width_px: float, height_px: float, offset: Vector2 = Vector2(0.0, 10.0)) -> Sprite2D:
	if parent == null:
		return null
	var existing: Sprite2D = parent.get_node_or_null("ContactShadow") as Sprite2D
	if existing != null:
		return existing
	var shadow := Sprite2D.new()
	shadow.name = "ContactShadow"
	shadow.texture = create_contact_shadow_texture()
	shadow.show_behind_parent = true
	shadow.z_index = -1
	shadow.position = offset
	shadow.scale = Vector2(width_px / 64.0, height_px / 64.0)
	parent.add_child(shadow)
	return shadow


static func spawn_impact_burst(parent: Node, world_pos: Vector2, color: Color, count: int = 10, spread_speed: float = 115.0) -> void:
	if parent == null or is_headless():
		return
	var p := CPUParticles2D.new()
	p.global_position = world_pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.92
	p.lifetime = 0.28
	p.amount = count
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = spread_speed * 0.45
	p.initial_velocity_max = spread_speed
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.2
	p.color = color
	var grad := Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.add_point(0.35, color)
	grad.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = grad
	parent.add_child(p)
	p.finished.connect(p.queue_free)


static func spawn_explosion_burst(parent: Node, world_pos: Vector2, color: Color, radius: float = 48.0) -> void:
	if parent == null or is_headless():
		return
	var p := CPUParticles2D.new()
	p.global_position = world_pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.42
	p.amount = 18
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = radius * 1.1
	p.initial_velocity_max = radius * 3.2
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.5
	p.color = color
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.98, 0.85, 1.0))
	grad.add_point(0.4, color)
	grad.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = grad
	parent.add_child(p)
	p.finished.connect(p.queue_free)


static func spawn_standby_ring_burst(parent: Node, world_pos: Vector2, color: Color) -> void:
	if parent == null or is_headless():
		return
	var p := CPUParticles2D.new()
	p.global_position = world_pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.75
	p.lifetime = 0.55
	p.amount = 14
	p.direction = Vector2(0.0, -1.0)
	p.spread = 35.0
	p.gravity = Vector2(0.0, -25.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 18.0
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 58.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.8
	p.color = color
	var grad := Gradient.new()
	grad.set_color(0, Color(color.r, color.g, color.b, 0.95))
	grad.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = grad
	parent.add_child(p)
	p.finished.connect(p.queue_free)
