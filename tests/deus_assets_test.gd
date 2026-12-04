extends SceneTree

## اختبار اكتمال أصول فصيل DEUS بنسبة 100%:
## - deus_faction.tres و deus_emblem.svg
## - 8 مبانٍ (.tres + معاينة .tscn + PNG شفاف)
## - 5 موارد وحدات (.tres)
## - 10 سبرايتات وحدات ومركبات (5 أمامي + 5 خلفي بـ alpha حقيقية).

const POST := preload("res://addons/openai_image_asset_generator/image_post_processor.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var faction_res: Resource = load("res://data/factions/deus_faction.tres")
	if faction_res == null or str(faction_res.get("faction_id")) != "deus":
		_fail("Failed to load deus_faction.tres")
		return

	var buildings: Array[String] = [
		"deus_command_center",
		"deus_power_plant",
		"deus_unit_factory",
		"deus_mining_cave",
		"deus_research_center",
		"deus_diplomatic_tower",
		"deus_bank",
		"deus_financial_market",
	]
	for bid: String in buildings:
		var b_res: Resource = load("res://data/buildings/%s.tres" % bid)
		if b_res == null or str(b_res.get("building_id")) != bid:
			_fail("Missing or invalid DEUS building .tres: %s" % bid)
			return
		var preview_path: String = "res://scenes/buildings/%s_preview.tscn" % bid
		if not ResourceLoader.exists(preview_path):
			_fail("Missing DEUS building preview: %s" % preview_path)
			return
		var img_path: String = "res://assets/processed/deus/buildings/%s.png" % bid
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(img_path)) != OK or not POST.has_real_transparency(img):
			_fail("Invalid DEUS building PNG or alpha: %s" % img_path)
			return
		if (load(img_path) as Texture2D) == null:
			_fail("Failed to load DEUS building Texture2D: %s" % img_path)
			return

	var unit_ids: Array[String] = [
		"deus_combat_bot",
		"deus_recon_drone",
		"deus_medium_tank",
		"deus_maintenance_drone",
		"deus_medevac_helicopter",
	]
	for uid: String in unit_ids:
		var u_res: Resource = load("res://data/units/%s.tres" % uid)
		if u_res == null or str(u_res.get("unit_id")) != uid:
			_fail("Missing or invalid DEUS unit .tres: %s" % uid)
			return

	var unit_sprites: Array[String] = [
		"res://assets/processed/deus/units/deus_combat_bot.png",
		"res://assets/processed/deus/units/deus_combat_bot_back.png",
		"res://assets/processed/deus/units/deus_recon_drone.png",
		"res://assets/processed/deus/units/deus_recon_drone_back.png",
		"res://assets/processed/deus/units/deus_maintenance_drone.png",
		"res://assets/processed/deus/units/deus_maintenance_drone_back.png",
		"res://assets/processed/deus/vehicles/deus_medium_tank.png",
		"res://assets/processed/deus/vehicles/deus_medium_tank_back.png",
		"res://assets/processed/deus/vehicles/deus_medevac_helicopter.png",
		"res://assets/processed/deus/vehicles/deus_medevac_helicopter_back.png",
	]
	for sp_path: String in unit_sprites:
		var u_img := Image.new()
		if u_img.load(ProjectSettings.globalize_path(sp_path)) != OK or u_img.is_empty():
			_fail("Failed to load DEUS unit PNG: %s" % sp_path)
			return
		if not POST.has_real_transparency(u_img):
			_fail("DEUS unit PNG missing alpha transparency: %s" % sp_path)
			return
		if (load(sp_path) as Texture2D) == null:
			_fail("Failed to load DEUS unit Texture2D: %s" % sp_path)
			return

	var emblem_tex: Texture2D = load("res://assets/processed/deus/icons/deus_emblem.svg") as Texture2D
	if emblem_tex == null:
		_fail("Failed to load DEUS emblem SVG as Texture2D")
		return

	print("PASS: All 8 DEUS buildings, previews, faction, 5 unit resources, 10 unit sprites (front+back), and emblem verified.")
	quit(0)


func _fail(reason: String) -> void:
	push_error("FAIL: " + reason)
	quit(1)
