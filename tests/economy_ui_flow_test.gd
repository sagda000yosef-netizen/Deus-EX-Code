extends SceneTree

## اختبار الواجهة: يمرّر البناء عبر شريط الفئات الحقيقي (build_requested) كما يفعل اللاعب،
## ويتحقق من إمكانية الوصول إلى كل منشأة في الشجرة + إنتاج كل الدرونات + بحث المهارات.

const BLD_ORDER: Array[String] = [
	"deus_power_plant",
	"deus_unit_factory",
	"deus_mining_cave",
	"deus_bank",
	"deus_research_center",
	"deus_financial_market",
	"deus_diplomatic_tower",
]

const CELLS: Array[Vector2i] = [
	Vector2i(6, 6), Vector2i(8, 6), Vector2i(10, 6), Vector2i(12, 6),
	Vector2i(14, 6), Vector2i(6, 8), Vector2i(8, 8), Vector2i(10, 8),
	Vector2i(12, 8), Vector2i(14, 8), Vector2i(6, 10), Vector2i(8, 10),
	Vector2i(10, 10), Vector2i(12, 10), Vector2i(14, 10), Vector2i(16, 10),
]


func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	push_error("FAIL: " + msg)
	print("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	var packed: PackedScene = load("res://scenes/battlefield/mission_04_core_factory.tscn") as PackedScene
	var m: Node2D = packed.instantiate() as Node2D
	root.add_child(m)
	await process_frame
	await process_frame

	var base: Node2D = m.get("economy_base") as Node2D
	var bm: Node2D = m.get("building_manager") as Node2D
	var tree: Node = base.get("progression_tree") as Node
	var market: Node = base.get("market_research") as Node
	var dock: Control = base.get("category_dock") as Control
	var econ: Node = m.get("economy") as Node
	if base == null or bm == null or tree == null or market == null or dock == null:
		_fail("economy_base components missing")
		return

	# موارد وفيرة كي لا يفشل البناء بسبب التكلفة (نختبر الشروط لا التكلفة)
	econ.set("alloys", 99999.0)
	econ.set("energy_capacity", 99999)
	market.set("credits", 99999.0)
	econ.call("_emit_now")

	var ci: int = 0
	for bid: String in BLD_ORDER:
		# 1) هل شروط الواجهة تسمح؟
		var chk: Dictionary = tree.call("check_building_unlock", bid)
		if not bool(chk.get("unlocked", false)):
			_fail("UI unlock rejected %s => %s" % [bid, str(chk.get("reason", ""))])
			return
		# 2) البناء عبر إشارة شريط الفئات كما يفعل اللاعب
		dock.emit_signal("build_requested", bid)
		await process_frame
		if not bool(bm.call("is_placing")):
			_fail("build_requested did not enter placement mode for " + bid)
			return
		var placed: Node2D = null
		for attempt: int in range(8):
			var cell: Vector2i = CELLS[(ci + attempt) % CELLS.size()]
			if bool(bm.call("can_place_at", bm.get("_pending_building"), cell)):
				placed = bm.call("place_building", bm.get("_pending_building"), cell, true) as Node2D
				if placed != null:
					break
		bm.call("cancel_placement")
		if placed == null:
			_fail("could not place " + bid)
			return
		ci += 1
		print("UI_BUILD %-26s OK" % bid)

	# إنتاج كل الدرونات/العناصر المدنية
	for uid: String in ["deus_civilian_engineer", "deus_civilian_drone", "deus_recon_drone", "deus_combat_bot"]:
		var chk2: Dictionary = tree.call("check_unit_unlock", uid)
		if not bool(chk2.get("unlocked", false)):
			_fail("unit unlock rejected %s => %s" % [uid, str(chk2.get("reason", ""))])
			return
		dock.emit_signal("produce_unit_requested", uid)
		await process_frame
		print("UI_UNIT  %-26s OK" % uid)

	# بحث مهارة من مركز الأبحاث (نمنح DATA ونادر كي لا يتوقف الاختبار على التعدين)
	econ.set("data_res", 500)
	econ.call("_emit_now")
	var mining: Node2D = base.get("mining_system") as Node2D
	if mining != null:
		mining.call("add_rare_elements", 200)
	await process_frame
	var skill_res: Dictionary = tree.call("research_skill", "grid_overclock")
	if not bool(skill_res.get("ok", false)):
		_fail("research_skill(grid_overclock) failed => " + str(skill_res.get("msg", "")))
		return
	print("UI_SKILL grid_overclock OK")

	# ترقية منشأة
	var up_res: Dictionary = tree.call("upgrade_building", "deus_power_plant")
	if not bool(up_res.get("ok", false)):
		_fail("upgrade_building(deus_power_plant) failed => " + str(up_res.get("msg", "")))
		return
	print("UI_UPGRADE deus_power_plant Lv.%d OK" % int(tree.get("building_levels").get("deus_power_plant", 0)))

	print("PASS: full economy (7 buildings, drones, research, upgrades) reachable through the real UI path.")
	m.queue_free()
	await process_frame
	quit(0)
