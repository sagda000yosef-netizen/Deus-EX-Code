class_name RTSMiningSystem
extends Node2D

## نظام تعدين العناصر النادرة (Rare Elements Mining System) لـ DEUS EX CODE.
## يدير كهوف التعدين، ويشغّل درون نقل آلي (DRN-Q02_recon_quad.png) يتحرك بين الكهف ومركز القيادة
## لتسليم شحنات العناصر النادرة (RARE ELEMENTS / CORE) مع دعم ترقية حفّار العمق.

signal rare_elements_changed(total_rare: int, last_shipment: int)
signal shipment_delivered(amount: int, cave_node: Node2D)

const DRONE_TEX_PATH: String = "res://assets/cyberforge/assets/DRN-Q02_recon_quad.png"
const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")

var rare_elements: int = 0
var shipment_size: int = 12
var drone_speed: float = 135.0
var yield_multiplier: float = 1.0

var _hq_node: Node2D = null
var _caves: Array[Node2D] = []
var _shuttles: Array[Dictionary] = [] # {"sprite": Sprite2D, "cave": Node2D, "to_hq": bool, "carry": int}


func _ready() -> void:
	z_index = 12


func set_hq_node(hq: Node2D) -> void:
	_hq_node = hq


func register_mining_cave(cave: Node2D) -> void:
	if cave == null or cave in _caves:
		return
	_caves.append(cave)
	_spawn_shuttle_drone(cave)


func set_yield_multiplier(mult: float) -> void:
	yield_multiplier = maxf(0.5, mult)


func spend_rare_elements(amount: int) -> bool:
	if rare_elements < amount:
		return false
	rare_elements -= amount
	rare_elements_changed.emit(rare_elements, -amount)
	return true


func add_rare_elements(amount: int) -> void:
	if amount <= 0:
		return
	rare_elements += amount
	rare_elements_changed.emit(rare_elements, amount)


func get_active_cave_count() -> int:
	return _caves.size()


func _spawn_shuttle_drone(cave: Node2D) -> void:
	var sp := Sprite2D.new()
	sp.name = "MiningShuttle_%d" % _shuttles.size()
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(DRONE_TEX_PATH):
		var tex: Texture2D = load(DRONE_TEX_PATH) as Texture2D
		if tex != null:
			sp.texture = tex
			var max_d: float = float(maxi(tex.get_width(), tex.get_height()))
			var sc: float = 46.0 / maxf(max_d, 1.0)
			sp.scale = Vector2(sc, sc)
	sp.position = cave.global_position + Vector2(0.0, -24.0)
	sp.modulate = Color("#FDE047")
	add_child(sp)
	_shuttles.append({
		"sprite": sp,
		"cave": cave,
		"to_hq": true,
		"carry": roundi(float(shipment_size) * yield_multiplier),
	})


func _process(delta: float) -> void:
	if _hq_node == null or not is_instance_valid(_hq_node):
		return

	var hq_pos: Vector2 = _hq_node.global_position + Vector2(0.0, -28.0)
	for sh: Dictionary in _shuttles:
		var sp: Sprite2D = sh["sprite"] as Sprite2D
		var cave: Node2D = sh["cave"] as Node2D
		if not is_instance_valid(sp) or not is_instance_valid(cave):
			continue
		var cave_pos: Vector2 = cave.global_position + Vector2(0.0, -20.0)
		var target: Vector2 = hq_pos if bool(sh["to_hq"]) else cave_pos
		var to_t: Vector2 = target - sp.position
		var dist: float = to_t.length()
		if dist <= 10.0:
			if bool(sh["to_hq"]):
				var delivered: int = int(sh["carry"])
				rare_elements += delivered
				rare_elements_changed.emit(rare_elements, delivered)
				shipment_delivered.emit(delivered, cave)
				sh["to_hq"] = false
				sh["carry"] = 0
				sp.modulate = Color("#38BDF8")
			else:
				sh["to_hq"] = true
				sh["carry"] = roundi(float(shipment_size) * yield_multiplier)
				sp.modulate = Color("#FDE047")
		else:
			sp.position += to_t.normalized() * drone_speed * delta
			sp.flip_h = to_t.x < -1.0
			var base_sc: float = 46.0 / maxf(float(maxi(sp.texture.get_width(), sp.texture.get_height())), 1.0) if sp.texture != null else 0.1
			DEPTH_PERSP.apply_to_visual(sp, base_sc, sp.global_position.y)
