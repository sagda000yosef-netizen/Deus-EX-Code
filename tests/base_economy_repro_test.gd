extends SceneTree

## اختبار لقاح (Repro): يبني كل منشآت الاقتصاد في المهمة 4 عبر building_manager الحقيقي
## ليظهر ما إذا كانت القاعدة الكاملة + الدرونات + شجرة الاقتصاد قابلة للإكمال.

const BLD := {
	"deus_power_plant": preload("res://data/buildings/deus_power_plant.tres"),
	"deus_unit_factory": preload("res://data/buildings/deus_unit_factory.tres"),
	"deus_mining_cave": preload("res://data/buildings/deus_mining_cave.tres"),
	"deus_bank": preload("res://data/buildings/deus_bank.tres"),
	"deus_research_center": preload("res://data/buildings/deus_research_center.tres"),
	"deus_financial_market": preload("res://data/buildings/deus_financial_market.tres"),
	"deus_diplomatic_tower": preload("res://data/buildings/deus_diplomatic_tower.tres"),
}

const CELLS: Array[Vector2i] = [
	Vector2i(6, 6), Vector2i(8, 6), Vector2i(10, 6), Vector2i(12, 6),
	Vector2i(6, 8), Vector2i(8, 8), Vector2i(10, 8), Vector2i(12, 8),
	Vector2i(6, 10), Vector2i(8, 10), Vector2i(10, 10), Vector2i(12, 10),
	Vector2i(14, 10), Vector2i(14, 8), Vector2i(14, 6), Vector2i(16, 8),
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var packed: PackedScene = load("res://scenes/battlefield/mission_04_core_factory.tscn") as PackedScene
	var m: Node2D = packed.instantiate() as Node2D
	root.add_child(m)
	await process_frame
	await process_frame

	var bm: Node2D = m.get("building_manager") as Node2D
	var econ: Node = m.get("economy") as Node
	if econ != null:
		econ.set("alloys", 99999.0)
		econ.set("energy_capacity", 9999)
		econ.call("_emit_now")

	var placed: int = 0
	var ci: int = 0
	for bid: String in BLD.keys():
		var res: Resource = BLD[bid] as Resource
		var ok_place: bool = false
		for attempt: int in range(6):
			var cell: Vector2i = CELLS[(ci + attempt) % CELLS.size()]
			var b: Node2D = bm.call("place_building", res, cell, true) as Node2D
			if b != null:
				ok_place = true
				placed += 1
				break
		ci += 1
		print("PLACE %-26s => %s" % [bid, "OK" if ok_place else "FAILED"])

	print("PLACED_TOTAL=%d/%d" % [placed, BLD.size()])

	# هل واجهة البناء تسمح بكل منشأة (نفس شروط الواجهة)؟
	var ui: Control = m.find_child("RTSCategoryDropdownDock", true, false) as Control
	print("CATEGORY_DOCK_PRESENT=%s" % str(ui != null))

	var base: Node2D = m.get("economy_base") as Node2D
	print("ECONOMY_BASE_PRESENT=%s" % str(base != null))
	if base != null:
		print("ECONOMY_FULL=%s" % str(bool(base.call("has_full_economy"))))
		print("CREDITS=%d" % int(base.call("get_credits")))

	# الدرونات: صيانة + نقلة + إسعاف
	var maint: Node = m.find_child("RTSMaintenanceDrone", true, false)
	var medevac: Node = m.find_child("RTSMedevacHelicopter", true, false)
	print("MAINT_DRONE=%s MEDEVAC=%s" % [str(maint != null), str(medevac != null)])

	m.queue_free()
	await process_frame
	quit(0)
