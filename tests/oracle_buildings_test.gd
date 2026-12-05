extends SceneTree

## اختبار التحقق من اكتمال منشآت ORACLE الثمانية:
## 1. وجود جميع الصور في assets/processed/oracle/buildings/ مع قناة ألفا حقيقية ومقاس أقصى <= 512px.
## 2. تحميل جميع موارد data/buildings/oracle_*.tres بنجاح وبمسارات صحيحة.
## 3. تحميل جميع مشاهد المعاينة scenes/buildings/oracle_*_preview.tscn ومعرض الفصيل.

const POST := preload("res://addons/openai_image_asset_generator/image_post_processor.gd")

const ORACLE_BUILDINGS: Array[String] = [
	"oracle_hq",
	"oracle_power_plant",
	"oracle_unit_factory",
	"oracle_mining_cave",
	"oracle_research_center",
	"oracle_diplomatic_tower",
	"oracle_bank",
	"oracle_financial_market",
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	for bid: String in ORACLE_BUILDINGS:
		var png_res: String = "res://assets/processed/oracle/buildings/%s.png" % bid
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
		if res_obj == null or str(res_obj.get("faction_id")) != "oracle":
			_fail("Invalid faction_id in %s" % tres_res)
			return
		if str(res_obj.get("sprite_path")) != png_res:
			_fail("Resource sprite_path mismatch in %s: %s" % [tres_res, str(res_obj.get("sprite_path"))])
			return
		if (load(png_res) as Texture2D) == null:
			_fail("Failed to load Texture2D in Godot: %s" % png_res)
			return

		var prev_res: String = "res://scenes/buildings/%s_preview.tscn" % bid
		if not ResourceLoader.exists(prev_res) or (load(prev_res) as PackedScene) == null:
			_fail("Missing or invalid preview scene: %s" % prev_res)
			return

	var showcase: PackedScene = load("res://scenes/buildings/oracle_faction_showcase.tscn") as PackedScene
	if showcase == null:
		_fail("Missing oracle_faction_showcase.tscn")
		return

	var fac_res: Resource = load("res://data/factions/oracle_faction.tres")
	if fac_res == null or str(fac_res.get("faction_id")) != "oracle":
		_fail("Missing or invalid res://data/factions/oracle_faction.tres")
		return

	for spec: Dictionary in [
		{"id": "oracle_trooper", "dir": "units"},
		{"id": "oracle_champion", "dir": "units"},
		{"id": "oracle_recon_drone", "dir": "units"},
		{"id": "oracle_maintenance_drone", "dir": "units"},
		{"id": "oracle_vehicle", "dir": "vehicles"},
		{"id": "oracle_medevac_helicopter", "dir": "vehicles"},
	]:
		var uid: String = str(spec["id"])
		var u_path: String = "res://data/units/%s.tres" % uid
		var u_res: Resource = load(u_path)
		if u_res == null or str(u_res.get("faction_id")) != "oracle":
			_fail("Missing or invalid unit resource: %s" % u_path)
			return
		var u_png_res: String = "res://assets/processed/oracle/%s/%s.png" % [str(spec["dir"]), uid]
		var u_png_abs: String = ProjectSettings.globalize_path(u_png_res)
		var u_img := Image.new()
		if not FileAccess.file_exists(u_png_abs) or u_img.load(u_png_abs) != OK or u_img.is_empty():
			_fail("Missing or unreadable unit PNG: %s" % u_png_res)
			return
		if not POST.has_real_transparency(u_img) or maxi(u_img.get_width(), u_img.get_height()) > 512:
			_fail("Invalid alpha or size >512px in unit PNG: %s" % u_png_res)
			return
		if (load(u_png_res) as Texture2D) == null:
			_fail("Failed to load Texture2D: %s" % u_png_res)
			return

		var b_png_res: String = "res://assets/processed/oracle/%s/%s_back.png" % [str(spec["dir"]), uid]
		var b_png_abs: String = ProjectSettings.globalize_path(b_png_res)
		var b_img := Image.new()
		if not FileAccess.file_exists(b_png_abs) or b_img.load(b_png_abs) != OK or b_img.is_empty():
			_fail("Missing or unreadable back unit PNG: %s" % b_png_res)
			return
		if not POST.has_real_transparency(b_img) or maxi(b_img.get_width(), b_img.get_height()) > 512:
			_fail("Invalid alpha or size >512px in back unit PNG: %s" % b_png_res)
			return
		if (load(b_png_res) as Texture2D) == null:
			_fail("Failed to load back Texture2D: %s" % b_png_res)
			return

	print("PASS: oracle_buildings_test (8 buildings, 8 previews, showcase, 6 front + 6 back units/drones OK)")
	quit(0)


func _fail(reason: String) -> void:
	printerr("FAIL: " + reason)
	quit(1)
