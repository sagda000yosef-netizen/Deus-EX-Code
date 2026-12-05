extends SceneTree

## اختبار الساحات الإيزومترية الأربع والخلفيات المتفاعلة الأربع من Nano Banana:
## - وجود وتحميل 4 ملفات ساحات و4 خلفيات
## - شفافية زوايا ساحة ORACLE الماسية
## - تسجيل الخلفيات الأربع في BackgroundCatalog
## - تفعيل ArenaSurface وRTSReactiveBackdrop داخل مشاهد المراحل الأربع.

const BG_CATALOG := preload("res://core/background_catalog.gd")

const ARENA_PATHS: Array[String] = [
	"res://assets/environment/terrain/arena_deus_reboot_citadel.png",
	"res://assets/environment/terrain/arena_oracle_signal_sanctum.png",
	"res://assets/environment/terrain/arena_ares_iron_front.png",
	"res://assets/environment/terrain/arena_gaia_bio_domain.png",
]

const BG_IDS: Array[String] = [
	"deus_reboot_citadel",
	"oracle_signal_sanctum",
	"ares_iron_front",
	"gaia_bio_domain",
]

const STAGE_SCENES: Array[Dictionary] = [
	{"scene": "res://scenes/battlefield/mission_01_system_reboot.tscn", "bg": "deus_reboot_citadel"},
	{"scene": "res://scenes/battlefield/mission_02_lost_signal.tscn", "bg": "oracle_signal_sanctum"},
	{"scene": "res://scenes/battlefield/mission_03_first_contact.tscn", "bg": "oracle_signal_sanctum"},
	{"scene": "res://scenes/battlefield/mission_04_core_factory.tscn", "bg": "deus_reboot_citadel"},
	{"scene": "res://scenes/battlefield/mission_05_unknown_code.tscn", "bg": "oracle_signal_sanctum"},
	{"scene": "res://scenes/battlefield/deus_mining_diplomacy_hub.tscn", "bg": "ares_iron_front"},
	{"scene": "res://scenes/battlefield/mission_gaia_equilibrium.tscn", "bg": "gaia_bio_domain"},
]


func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	push_error(msg)
	print("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	for ap: String in ARENA_PATHS:
		if not ResourceLoader.exists(ap):
			_fail("Missing arena texture: %s" % ap)
			return
		var tex: Texture2D = load(ap) as Texture2D
		if tex == null or tex.get_width() < 512:
			_fail("Invalid arena texture: %s" % ap)
			return

	# التحقق من شفافية حواف ساحة ORACLE الماسية
	var oracle_tex: Texture2D = load("res://assets/environment/terrain/arena_oracle_signal_sanctum.png") as Texture2D
	var o_img: Image = oracle_tex.get_image()
	if o_img.get_pixel(0, 0).a > 0.05:
		_fail("ORACLE arena corner must be transparent")
		return
	if o_img.get_pixel(o_img.get_width() / 2, o_img.get_height() / 2).a < 0.95:
		_fail("ORACLE arena center must be opaque")
		return

	BG_CATALOG.load_catalog(true)
	for bg_id: String in BG_IDS:
		var tex: Texture2D = BG_CATALOG.load_texture_by_id(bg_id)
		if tex == null:
			_fail("Missing catalog background texture for id: %s" % bg_id)
			return

	for entry: Dictionary in STAGE_SCENES:
		var sp: String = str(entry["scene"])
		var expected_bg: String = str(entry["bg"])
		var packed: PackedScene = load(sp) as PackedScene
		if packed == null:
			_fail("Failed to load stage scene: %s" % sp)
			return
		var inst: Node = packed.instantiate()
		root.add_child(inst)
		await process_frame
		await process_frame

		var iso_map: Node = inst.get_node_or_null("RTSIsoMap")
		if iso_map == null:
			_fail("Missing RTSIsoMap in %s" % sp)
			return
		var arena_surf: Node = iso_map.get_node_or_null("ArenaSurface")
		if arena_surf == null:
			_fail("Missing ArenaSurface inside RTSIsoMap in %s" % sp)
			return

		var backdrop: Node = inst.get_node_or_null("RTSReactiveBackdrop")
		if backdrop == null:
			_fail("Missing RTSReactiveBackdrop in %s" % sp)
			return
		if str(backdrop.get("active_bg_id")) != expected_bg:
			_fail("Expected active_bg_id '%s' in %s, got '%s'" % [expected_bg, sp, str(backdrop.get("active_bg_id"))])
			return
		var bg_rect: TextureRect = backdrop.get("_bg_rect") as TextureRect
		if bg_rect == null or not bg_rect.visible or bg_rect.texture == null:
			_fail("RTSReactiveBackdrop TextureRect must be visible with texture in %s" % sp)
			return

		inst.queue_free()
		await process_frame

	print("PASS: 4 Nano Banana arenas, 4 parallax backgrounds, ORACLE transparency, and all 4 stage bindings verified.")
	quit(0)
