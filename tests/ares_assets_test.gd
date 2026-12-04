extends SceneTree

## اختبار اكتمال أصول فصيل ARES بنسبة 100%:
## - ares_faction.tres و ares_emblem.svg
## - 8 مبانٍ (.tres + معاينة .tscn + PNG شفاف <= 512px)
## - 6 موارد وحدات (.tres)
## - 12 سبرايتات وحدات ومركبات (6 أمامي + 6 خلفي بـ alpha حقيقية).

const POST := preload("res://addons/openai_image_asset_generator/image_post_processor.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var faction_res: Resource = load("res://data/factions/ares_faction.tres")
	if faction_res == null or str(faction_res.get("faction_id")) != "ares":
		_fail("Failed to load ares_faction.tres")
		return

	var buildings: Array[String] = [
		"ares_hq",
		"ares_power_plant",
		"ares_unit_factory",
		"ares_mining_cave",
		"ares_research_center",
		"ares_diplomatic_tower",
		"ares_bank",
		"ares_financial_market",
	]
	for bid: String in buildings:
		var b_res: Resource = load("res://data/buildings/%s.tres" % bid)
		if b_res == null or str(b_res.get("building_id")) != bid:
			_fail("Missing or invalid ARES building .tres: %s" % bid)
			return
		var preview_path: String = "res://scenes/buildings/%s_preview.tscn" % bid
		if not ResourceLoader.exists(preview_path):
			_fail("Missing ARES building preview: %s" % preview_path)
			return
		var img_path: String = "res://assets/processed/ares/buildings/%s.png" % bid
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(img_path)) != OK or img.is_empty():
			_fail("Failed to load ARES building PNG: %s" % img_path)
			return
		if not POST.has_real_transparency(img) or maxi(img.get_width(), img.get_height()) > 512:
			_fail("Invalid alpha or size for ARES building PNG: %s" % img_path)
			return
		if (load(img_path) as Texture2D) == null:
			_fail("Failed to load ARES building Texture2D: %s" % img_path)
			return

	var unit_ids: Array[String] = [
		"ares_assault_bot",
		"ares_heavy_mech",
		"ares_assault_tank",
		"ares_recon_drone",
		"ares_maintenance_drone",
		"ares_medevac_helicopter",
	]
	for uid: String in unit_ids:
		var u_res: Resource = load("res://data/units/%s.tres" % uid)
		if u_res == null or str(u_res.get("unit_id")) != uid:
			_fail("Missing or invalid ARES unit .tres: %s" % uid)
			return

	var unit_sprites: Array[String] = [
		"res://assets/processed/ares/units/ares_assault_bot.png",
		"res://assets/processed/ares/units/ares_assault_bot_back.png",
		"res://assets/processed/ares/units/ares_heavy_mech.png",
		"res://assets/processed/ares/units/ares_heavy_mech_back.png",
		"res://assets/processed/ares/units/ares_recon_drone.png",
		"res://assets/processed/ares/units/ares_recon_drone_back.png",
		"res://assets/processed/ares/units/ares_maintenance_drone.png",
		"res://assets/processed/ares/units/ares_maintenance_drone_back.png",
		"res://assets/processed/ares/vehicles/ares_assault_tank.png",
		"res://assets/processed/ares/vehicles/ares_assault_tank_back.png",
		"res://assets/processed/ares/vehicles/ares_medevac_helicopter.png",
		"res://assets/processed/ares/vehicles/ares_medevac_helicopter_back.png",
	]
	for sp_path: String in unit_sprites:
		var u_img := Image.new()
		if u_img.load(ProjectSettings.globalize_path(sp_path)) != OK or u_img.is_empty():
			_fail("Failed to load ARES unit PNG: %s" % sp_path)
			return
		if not POST.has_real_transparency(u_img):
			_fail("ARES unit PNG missing alpha transparency: %s" % sp_path)
			return
		if (load(sp_path) as Texture2D) == null:
			_fail("Failed to load ARES unit Texture2D: %s" % sp_path)
			return

	var emblem_tex: Texture2D = load("res://assets/processed/ares/icons/ares_emblem.svg") as Texture2D
	if emblem_tex == null:
		_fail("Failed to load ARES emblem SVG as Texture2D")
		return

	print("PASS: All 8 ARES buildings, previews, faction, 6 unit resources, 12 unit sprites (front+back), and emblem verified.")
	quit(0)


func _fail(reason: String) -> void:
	push_error("FAIL: " + reason)
	quit(1)
