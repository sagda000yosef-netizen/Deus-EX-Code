class_name Stadium3DBuilder
extends Node3D

## باني الاستاد الأولمبي ثلاثي الأبعاد إجرائياً (Procedural 3D Primitives + Emission Materials).
## ينشئ بيئة الإضاءة والتوهج (WorldEnvironment Glow) وأرضية الملعب والشبكة والمدرجات والمقصورات.

const CYBERFORGE_ASSETS := preload("res://core/cyberforge_assets.gd")


func _ready() -> void:
	_setup_world_environment()
	_build_court_floor_and_lines()
	_build_stadium_stands_and_booths()
	_build_invisible_walls()


## 1. إعداد بيئة الإضاءة والتوهج النيون (Sci-Fi Glow)
func _setup_world_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#04070F")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#1A2840")
	env.ambient_light_energy = 1.2

	# تفعيل التوهج للمجسمات المضيئة (متوافق مع iOS Mobile Renderer)
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	# إضاءة الاستاد الرئيسية العلوية
	var dir_light: DirectionalLight3D = DirectionalLight3D.new()
	dir_light.name = "StadiumDirectionalLight3D"
	dir_light.rotation_degrees = Vector3(-55.0, 25.0, 0.0)
	dir_light.shadow_enabled = true
	dir_light.light_energy = 1.1
	add_child(dir_light)


## 2. بناء أرضية الملعب (أبعاد الملعب: 24 متر طول × 14 متر عرض)
func _build_court_floor_and_lines() -> void:
	# أرضية الملعب الداكنة
	var floor_mesh: BoxMesh = BoxMesh.new()
	floor_mesh.size = Vector3(24.0, 0.4, 14.0)
	var floor_inst: MeshInstance3D = MeshInstance3D.new()
	floor_inst.name = "CourtFloor"
	floor_inst.mesh = floor_mesh
	floor_inst.position = Vector3(0.0, -0.2, 0.0)
	floor_inst.material_override = _create_mat(Color("#0B192C"), false)
	add_child(floor_inst)

	# خطوط الملعب البيضاء المضيئة
	_add_line_box(Vector3(0.0, 0.02, -7.0), Vector3(24.0, 0.04, 0.15), Color("#FFFFFF"))
	_add_line_box(Vector3(0.0, 0.02, 7.0), Vector3(24.0, 0.04, 0.15), Color("#FFFFFF"))
	_add_line_box(Vector3(-12.0, 0.02, 0.0), Vector3(0.15, 0.04, 14.0), Color("#FFFFFF"))
	_add_line_box(Vector3(12.0, 0.02, 0.0), Vector3(0.15, 0.04, 14.0), Color("#FFFFFF"))

	# شبكة الطاقة الليزرية في المنتصف (Energy Net)
	_add_line_box(Vector3(0.0, 0.4, 0.0), Vector3(0.08, 0.8, 14.4), Color("#00F0FF"), 2.5)


## 3. بناء مدرجات الجمهور ومقصورة المعلقين والصحافة بتدرج هرمي 3D
func _build_stadium_stands_and_booths() -> void:
	for tier: int in range(1, 5):
		var dist_z: float = 7.5 + (float(tier) * 1.6)
		var height_y: float = float(tier) * 0.7
		# مدرجات شمالية وجنوبية
		_add_stand_tier(Vector3(0.0, height_y / 2.0, -dist_z), Vector3(28.0, height_y, 1.4), tier)
		_add_stand_tier(Vector3(0.0, height_y / 2.0, dist_z), Vector3(28.0, height_y, 1.4), tier)

	# مقصورة المعلقين المعلقة فوق المدرج الخلفي
	_add_line_box(Vector3(0.0, 4.2, -14.5), Vector3(8.0, 1.8, 2.0), Color("#B388FF"), 1.5)

	# منصات الصحافة على الجانبين (موضوعة بزاوية لا تحجب المهندسين)
	_add_line_box(Vector3(-16.2, 0.8, -5.2), Vector3(1.4, 0.9, 5.0), Color("#FFD740"), 1.2)
	_add_line_box(Vector3(16.2, 0.8, -5.2), Vector3(1.4, 0.9, 5.0), Color("#FFD740"), 1.2)

	# مقصورات المهندسين اللاسلكية مع مجسم المهندس 3D خلف خطي الإرسال لكل فريق
	_build_operator_booth_3d(Vector3(-14.2, 0.0, 0.0), Color("#00F0FF"), 1.0)
	_build_operator_booth_3d(Vector3(14.2, 0.0, 0.0), Color("#FF2A85"), -1.0)


func _build_operator_booth_3d(pos: Vector3, team_col: Color, facing_dir: float) -> void:
	# منصة المهندس المرتفعة
	var base := BoxMesh.new()
	base.size = Vector3(2.4, 0.45, 3.2)
	var base_inst := MeshInstance3D.new()
	base_inst.mesh = base
	base_inst.position = pos + Vector3(0.0, 0.225, 0.0)
	base_inst.material_override = _create_mat(Color("#11192C"), false)
	add_child(base_inst)

	# إطار نيون حول المنصة لتمييز موقع المهندس
	_add_line_box(pos + Vector3(0.0, 0.46, 0.0), Vector3(2.46, 0.06, 3.26), team_col, 1.6)

	# مجسم المهندس ثلاثي الأبعاد (الجذع، الرأس، ونظارة التحكم السيبيرانية)
	var engineer_x: float = pos.x - 0.45 * facing_dir
	var torso_mesh := CylinderMesh.new()
	torso_mesh.top_radius = 0.28
	torso_mesh.bottom_radius = 0.36
	torso_mesh.height = 0.95
	var torso_inst := MeshInstance3D.new()
	torso_inst.mesh = torso_mesh
	torso_inst.position = Vector3(engineer_x, 0.95, pos.z)
	torso_inst.material_override = _create_mat(Color("#1E2C4A"), false)
	add_child(torso_inst)

	# شريط أكتاف مضيء بلون الفريق
	_add_line_box(Vector3(engineer_x, 1.32, pos.z), Vector3(0.32, 0.14, 0.82), team_col, 1.8)

	# رأس المهندس
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.24
	head_mesh.height = 0.48
	var head_inst := MeshInstance3D.new()
	head_inst.mesh = head_mesh
	head_inst.position = Vector3(engineer_x, 1.66, pos.z)
	head_inst.material_override = _create_mat(Color("#2B3D63"), false)
	add_child(head_inst)

	# نظارة الواقع التكتيكي المضيئة باتجاه الملعب
	_add_line_box(Vector3(engineer_x + 0.18 * facing_dir, 1.68, pos.z), Vector3(0.14, 0.10, 0.36), team_col, 2.8)

	# طاولة اللابتوب السحابي أمام المهندس
	var desk_x: float = pos.x + 0.55 * facing_dir
	var desk_mesh := BoxMesh.new()
	desk_mesh.size = Vector3(0.75, 0.65, 1.7)
	var desk_inst := MeshInstance3D.new()
	desk_inst.mesh = desk_mesh
	desk_inst.position = Vector3(desk_x, 0.78, pos.z)
	desk_inst.material_override = _create_mat(Color("#152038"), false)
	add_child(desk_inst)

	# شاشة اللابتوب التفاعلية المضيئة
	var screen := MeshInstance3D.new()
	var screen_box := BoxMesh.new()
	screen_box.size = Vector3(0.08, 0.52, 0.95)
	screen.mesh = screen_box
	screen.position = Vector3(desk_x - 0.12 * facing_dir, 1.32, pos.z)
	screen.rotation_degrees = Vector3(0.0, 0.0, -22.0 * facing_dir)
	screen.material_override = _create_mat(team_col, true, 2.2)
	add_child(screen)

	# عمود هوائي البث اللاسلكي
	_add_line_box(Vector3(desk_x, 1.75, pos.z - 1.15), Vector3(0.10, 2.2, 0.10), team_col, 2.6)

	# لوحة صورة المهندس ثلاثية الأبعاد (CyberForge Character Sprite3D)
	var char_tex: Texture2D = CYBERFORGE_ASSETS.load_texture(
		CYBERFORGE_ASSETS.CHAR_PLAYER_AVATAR if facing_dir > 0.0 else CYBERFORGE_ASSETS.CHAR_RIVAL_FULL
	)
	if char_tex != null:
		var portrait_sprite := Sprite3D.new()
		portrait_sprite.name = "EngineerPortraitSprite3D"
		portrait_sprite.texture = char_tex
		portrait_sprite.position = Vector3(engineer_x, 2.65, pos.z)
		portrait_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		portrait_sprite.pixel_size = 1.25 / float(maxi(char_tex.get_height(), 1))
		portrait_sprite.modulate = Color(1.0, 1.0, 1.0, 0.95)
		add_child(portrait_sprite)

	# مجسم طرفية الاختراق فوق طاولة المهندس
	var terminal_tex: Texture2D = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_TERMINAL)
	if terminal_tex != null:
		var terminal_sprite := Sprite3D.new()
		terminal_sprite.name = "TerminalSprite3D"
		terminal_sprite.texture = terminal_tex
		terminal_sprite.position = Vector3(desk_x, 1.48, pos.z)
		terminal_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		terminal_sprite.pixel_size = 0.85 / float(maxi(terminal_tex.get_height(), 1))
		add_child(terminal_sprite)


func _add_stand_tier(pos: Vector3, sz: Vector3, _tier_idx: int) -> void:
	var m: BoxMesh = BoxMesh.new()
	m.size = sz
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = m
	inst.position = pos
	inst.material_override = _create_mat(Color("#101A2E"), false)
	add_child(inst)

	# شريط إضاءة نيون يمثل تفاعل المتفرجين في كل صف
	_add_line_box(pos + Vector3(0.0, sz.y / 2.0 + 0.05, 0.0), Vector3(sz.x - 1.0, 0.08, 0.12), Color("#00E5FF"), 1.5)


## 4. جدران ارتداد فيزيائية غير مرئية لحفظ الكرة داخل الملعب (محور Z)
func _build_invisible_walls() -> void:
	_create_wall(Vector3(0.0, 1.0, -7.1), Vector3(26.0, 3.0, 0.4))
	_create_wall(Vector3(0.0, 1.0, 7.1), Vector3(26.0, 3.0, 0.4))


func _create_wall(pos: Vector3, sz: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = sz
	col.shape = box
	body.add_child(col)
	add_child(body)


func _add_line_box(pos: Vector3, sz: Vector3, col: Color, energy: float = 1.8) -> void:
	var m: BoxMesh = BoxMesh.new()
	m.size = sz
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = m
	inst.position = pos
	inst.material_override = _create_mat(col, true, energy)
	add_child(inst)


func _create_mat(col: Color, glowing: bool, energy: float = 2.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.35
	if glowing:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = energy
	return mat
