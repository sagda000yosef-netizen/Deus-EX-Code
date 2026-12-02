extends SceneTree

## اختبار التحقق من اكتمال منشآت GAIA الثمانية:
## 1. وجود جميع الصور في assets/processed/gaia/buildings/ مع قناة ألفا حقيقية ومقاس أقصى <= 512px.
## 2. تحميل جميع موارد data/buildings/gaia_*.tres بنجاح وبمسارات صحيحة.

const POST := preload("res://addons/openai_image_asset_generator/image_post_processor.gd")

const GAIA_BUILDINGS: Array[String] = [
	"gaia_hq",
	"gaia_power_plant",
	"gaia_unit_factory",
	"gaia_mining_cave",
	"gaia_research_center",
	"gaia_diplomatic_tower",
	"gaia_bank",
	"gaia_financial_market",
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	for bid: String in GAIA_BUILDINGS:
		var png_res: String = "res://assets/processed/gaia/buildings/%s.png" % bid
		var png_abs: String = ProjectSettings.globalize_path(png_res)
		if not FileAccess.file_exists(png_abs):
			_fail("Missing processed PNG: %s" % png_res)
			return

		var img := Image.new()
		if img.load(png_abs) != OK or img.is_empty():
			_fail("Failed to load processed PNG: %s" % png_res)
			return
		if not POST.has_real_transparency(img):
			_fail("Missing alpha transparency in %s" % png_res)
			return
		if maxi(img.get_width(), img.get_height()) > 512:
			_fail("Dimensions exceed 512px in %s: %dx%d" % [png_res, img.get_width(), img.get_height()])
			return

		var tres_res: String = "res://data/buildings/%s.tres" % bid
		if not ResourceLoader.exists(tres_res):
			_fail("Missing RTSBuildingData resource: %s" % tres_res)
			return
		var res_obj: Resource = load(tres_res)
		if res_obj == null:
			_fail("Failed to load resource: %s" % tres_res)
			return
		if str(res_obj.get("faction_id")) != "gaia":
			_fail("Resource faction_id must be 'gaia' in %s" % tres_res)
			return
		if str(res_obj.get("sprite_path")) != png_res:
			_fail("Resource sprite_path mismatch in %s: %s" % [tres_res, str(res_obj.get("sprite_path"))])
			return
		var tex: Texture2D = load(png_res) as Texture2D
		if tex == null:
			_fail("Failed to load Texture2D in Godot: %s" % png_res)
			return

		var prev_res: String = "res://scenes/buildings/%s_preview.tscn" % bid
		if not ResourceLoader.exists(prev_res):
			_fail("Missing building preview scene: %s" % prev_res)
			return
		var prev_scene: PackedScene = load(prev_res) as PackedScene
		if prev_scene == null:
			_fail("Failed to load preview scene: %s" % prev_res)
			return

	var fac_res: Resource = load("res://data/factions/gaia_faction.tres")
	if fac_res == null or str(fac_res.get("faction_id")) != "gaia":
		_fail("Missing or invalid res://data/factions/gaia_faction.tres")
		return

	for uid: String in [
		"gaia_trooper",
		"gaia_champion",
		"gaia_vehicle",
		"gaia_recon_drone",
		"gaia_maintenance_drone",
		"gaia_medevac_helicopter",
	]:
		var u_path: String = "res://data/units/%s.tres" % uid
		var u_res: Resource = load(u_path)
		if u_res == null or str(u_res.get("faction_id")) != "gaia":
			_fail("Missing or invalid unit resource: %s" % u_path)
			return

	var unit_sprites: Array[String] = [
		"res://assets/processed/gaia/units/gaia_trooper.png",
		"res://assets/processed/gaia/units/gaia_trooper_back.png",
		"res://assets/processed/gaia/units/gaia_champion.png",
		"res://assets/processed/gaia/units/gaia_champion_back.png",
		"res://assets/processed/gaia/units/gaia_recon_drone.png",
		"res://assets/processed/gaia/units/gaia_recon_drone_back.png",
		"res://assets/processed/gaia/units/gaia_maintenance_drone.png",
		"res://assets/processed/gaia/units/gaia_maintenance_drone_back.png",
		"res://assets/processed/gaia/vehicles/gaia_vehicle.png",
		"res://assets/processed/gaia/vehicles/gaia_vehicle_back.png",
		"res://assets/processed/gaia/vehicles/gaia_medevac_helicopter.png",
		"res://assets/processed/gaia/vehicles/gaia_medevac_helicopter_back.png",
	]
	for sp_path: String in unit_sprites:
		var sp_abs: String = ProjectSettings.globalize_path(sp_path)
		var u_img := Image.new()
		if u_img.load(sp_abs) != OK or u_img.is_empty():
			_fail("Failed to load unit PNG: %s" % sp_path)
			return
		if not POST.has_real_transparency(u_img) or maxi(u_img.get_width(), u_img.get_height()) > 512:
			_fail("Invalid alpha or size for unit PNG: %s" % sp_path)
			return
		if (load(sp_path) as Texture2D) == null:
			_fail("Failed to load unit Texture2D: %s" % sp_path)
			return

	var emblem_tex: Texture2D = load("res://assets/processed/gaia/icons/gaia_emblem.svg") as Texture2D
	if emblem_tex == null:
		_fail("Failed to load GAIA emblem SVG as Texture2D")
		return

	print("PASS: All 8 GAIA buildings, previews, faction, 6 unit resources, 12 unit sprites, and emblem verified.")
	quit(0)


func _fail(msg: String) -> void:
	push_error(msg)
	print("FAIL: " + msg)
	quit(1)
