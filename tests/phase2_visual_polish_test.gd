extends SceneTree

## اختبار حزمة المرحلة 2 (الجودة البصرية والـ Shaders وظلال التلامس وضباب الحرب الناعم).

const VFX := preload("res://scripts/managers/rts_visual_fx.gd")
const BUILDING_SCRIPT := preload("res://scripts/buildings/rts_building.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const HERO_SCRIPT := preload("res://scripts/units/rts_hero_commander.gd")
const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const FOG_SCRIPT := preload("res://scripts/managers/rts_fog_of_war.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	push_error(msg)
	print("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	# 1) تحميل الـ Shaders
	for sp: String in [VFX.ENTITY_SHADER_PATH, VFX.FOG_SHADER_PATH]:
		if not ResourceLoader.exists(sp):
			_fail("Missing shader: %s" % sp)
			return
		var sh: Shader = load(sp) as Shader
		if sh == null:
			_fail("Failed to load shader: %s" % sp)
			return

	# 2) نسيج ظل التلامس
	var shadow_tex: ImageTexture = VFX.create_contact_shadow_texture()
	if shadow_tex == null or shadow_tex.get_size() != Vector2(64, 64):
		_fail("Contact shadow texture must be 64x64")
		return
	var shadow_img: Image = shadow_tex.get_image()
	if shadow_img.get_pixel(0, 0).a > 0.02:
		_fail("Contact shadow corner must be transparent")
		return
	if shadow_img.get_pixel(32, 32).a < 0.3:
		_fail("Contact shadow center must be shaded")
		return

	# 3) RTSBuilding: ContactShadow + ShaderMaterial + build_progress + hit_flash + standby_amount
	var bld: Node2D = BUILDING_SCRIPT.new() as Node2D
	bld.set("building_data", load("res://data/buildings/deus_power_plant.tres"))
	root.add_child(bld)
	await process_frame

	if bld.get_node_or_null("ContactShadow") == null:
		_fail("RTSBuilding must attach ContactShadow")
		return
	var b_mat: ShaderMaterial = bld.get("_fx_mat") as ShaderMaterial
	if b_mat == null or b_mat.shader == null:
		_fail("RTSBuilding must attach ShaderMaterial")
		return
	var bp_start: float = float(bld.get("_build_progress"))
	await create_timer(0.12).timeout
	var bp_after: float = float(bld.get("_build_progress"))
	if bp_after <= bp_start:
		_fail("RTSBuilding build_progress must advance over time")
		return

	bld.call("apply_sync_disruption", 20.0)
	await process_frame
	if float(b_mat.get_shader_parameter("hit_flash")) <= 0.01:
		_fail("RTSBuilding hit_flash shader param must rise on damage")
		return
	bld.call("apply_sync_disruption", 1000.0)
	await process_frame
	if float(b_mat.get_shader_parameter("standby_amount")) < 0.99:
		_fail("RTSBuilding standby_amount must reach 1.0 when sync hits 0")
		return

	# 4) RTSCombatUnit & RTSHeroCommander: ContactShadow + ShaderMaterial + hit_flash / standby
	var unit: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	unit.set("faction_id", "deus")
	unit.set("sprite_path", "res://assets/processed/deus/units/deus_combat_bot.png")
	root.add_child(unit)
	await process_frame

	if unit.get_node_or_null("ContactShadow") == null:
		_fail("RTSCombatUnit must attach ContactShadow")
		return
	var u_mat: ShaderMaterial = unit.get("_fx_mat") as ShaderMaterial
	if u_mat == null or u_mat.shader == null:
		_fail("RTSCombatUnit must attach ShaderMaterial")
		return
	unit.call("apply_sync_disruption", 25.0)
	await physics_frame
	if float(u_mat.get_shader_parameter("hit_flash")) <= 0.01:
		_fail("RTSCombatUnit hit_flash shader param must rise on disruption")
		return
	unit.call("apply_sync_disruption", 500.0)
	await physics_frame
	if float(u_mat.get_shader_parameter("standby_amount")) < 0.99:
		_fail("RTSCombatUnit standby_amount must reach 1.0 on standby")
		return

	var hero: CharacterBody2D = HERO_SCRIPT.new() as CharacterBody2D
	root.add_child(hero)
	await process_frame
	if hero.get_node_or_null("ContactShadow") == null:
		_fail("RTSHeroCommander must attach ContactShadow")
		return
	var h_mat: ShaderMaterial = hero.get("_fx_mat") as ShaderMaterial
	if h_mat == null or h_mat.shader == null:
		_fail("RTSHeroCommander must attach ShaderMaterial")
		return
	hero.call("apply_sync_disruption", 20.0)
	await physics_frame
	if float(h_mat.get_shader_parameter("hit_flash")) <= 0.01:
		_fail("RTSHeroCommander hit_flash shader param must rise on disruption")
		return
	hero.call("apply_sync_disruption", 500.0)
	await physics_frame
	if float(h_mat.get_shader_parameter("standby_amount")) < 0.99:
		_fail("RTSHeroCommander standby_amount must reach 1.0 on standby")
		return

	# 5) RTSFogOfWar: FogMesh Polygon2D + ImageTexture + ShaderMaterial
	var iso_map: Node2D = ISO_MAP_SCRIPT.new() as Node2D
	root.add_child(iso_map)
	await process_frame
	var fog: Node2D = FOG_SCRIPT.new() as Node2D
	root.add_child(fog)
	fog.call("initialize", iso_map)

	var fog_mesh: Polygon2D = fog.get_node_or_null("FogMesh") as Polygon2D
	if fog_mesh == null or not (fog_mesh.material is ShaderMaterial):
		_fail("RTSFogOfWar must create FogMesh Polygon2D with ShaderMaterial")
		return
	var fog_tex: ImageTexture = fog.get("_fog_tex") as ImageTexture
	var map_sz: Vector2i = iso_map.get("map_size")
	if fog_tex == null or fog_tex.get_size() != Vector2(map_sz):
		_fail("RTSFogOfWar ImageTexture size must match iso_map.map_size")
		return

	var sources: Array[Dictionary] = [{"cell": Vector2i(5, 5), "radius": 3}]
	fog.call("refresh_visibility", sources)
	if int(fog.call("get_cell_state", Vector2i(5, 5))) != FOG_SCRIPT.VisState.VISIBLE:
		_fail("Cell (5,5) must be VISIBLE")
		return
	var fog_img: Image = fog.get("_fog_img") as Image
	if fog_img.get_pixel(5, 5).r > 0.01:
		_fail("Visible fog pixel red channel must be 0.0")
		return
	if fog_img.get_pixel(40, 40).r < 0.80:
		_fail("Unexplored fog pixel red channel must be >= 0.80")
		return

	fog.queue_free()
	iso_map.queue_free()
	hero.queue_free()
	unit.queue_free()
	bld.queue_free()

	print("PASS: Phase 2 visual polish verified (entity & fog shaders, contact shadows, holographic build/standby, smooth fog mesh).")
	quit(0)
