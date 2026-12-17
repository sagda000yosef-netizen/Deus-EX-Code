class_name RTSMiningSystem
extends Node2D

## نظام تعدين العناصر النادرة (Rare Elements Mining System) لـ DEUS EX CODE.
## يدير كهوف التعدين، ويشغّل درون نقل آلي (DRN-Q02_recon_quad.png) يتحرك بين الكهف ومركز القيادة
## لتسليم شحنات العناصر النادرة (RARE ELEMENTS / CORE) مع دعم ترقية حفّار العمق.

signal rare_elements_changed(total_rare: int, last_shipment: int)
signal shipment_delivered(amount: int, cave_node: Node2D)

const DRONE_TEX_PATH: String = "res://assets/cyberforge/assets/DRN-Q02_recon_quad.png"
const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")
const FACTION_ROUTE_COLORS: Dictionary = {
	"deus": Color(0.0, 0.85, 1.0, 0.28),
	"ares": Color(0.98, 0.57, 0.24, 0.30),
	"gaia": Color(0.0, 1.0, 0.64, 0.34),
	"oracle": Color(0.70, 0.53, 1.0, 0.30),
	"prometheus": Color(0.98, 0.75, 0.14, 0.30),
}

var rare_elements: int = 0
var shipment_size: int = 12
var drone_speed: float = 135.0
var yield_multiplier: float = 1.0

var shuttle_texture_path: String = DRONE_TEX_PATH
var shuttle_back_texture_path: String = ""
var shuttle_target_size_px: float = 46.0
var shuttle_carry_tint: Color = Color("#FDE047")
var shuttle_return_tint: Color = Color("#38BDF8")
var route_line_color: Color = Color(0.0, 0.85, 1.0, 0.28)
var spawn_own_shuttles: bool = true

var _hq_node: Node2D = null
var _caves: Array[Node2D] = []
var _shuttles: Array[Dictionary] = [] # {"sprite", "cave", "to_hq", "carry", "front_tex", "back_tex"}


func _ready() -> void:
	z_index = 12


func set_hq_node(hq: Node2D) -> void:
	_hq_node = hq


func configure_for_faction(fid: String) -> void:
	var low: String = fid.to_lower()
	var front_p: String = "res://assets/processed/%s/units/%s_maintenance_drone.png" % [low, low]
	var back_p: String = front_p.replace(".png", "_back.png")
	shuttle_texture_path = front_p if ResourceLoader.exists(front_p) else DRONE_TEX_PATH
	shuttle_back_texture_path = back_p if ResourceLoader.exists(back_p) else ""
	route_line_color = FACTION_ROUTE_COLORS.get(low, Color(0.0, 0.85, 1.0, 0.28)) as Color


func reset_system() -> void:
	for sh: Dictionary in _shuttles:
		var sp_v: Variant = sh.get("sprite")
		if is_instance_valid(sp_v) and sp_v is Sprite2D:
			var sp := sp_v as Sprite2D
			if sp.get_parent() == self:
				remove_child(sp)
			sp.queue_free()
	_shuttles.clear()
	_caves.clear()
	rare_elements = 0
	queue_redraw()


func register_mining_cave(cave: Node2D) -> void:
	if cave == null or cave in _caves:
		return
	_caves.append(cave)
	if spawn_own_shuttles:
		_spawn_shuttle_drone(cave)
	queue_redraw()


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


func get_shuttle_count() -> int:
	return _shuttles.size()


func _spawn_shuttle_drone(cave: Node2D) -> void:
	var sp := Sprite2D.new()
	sp.name = "MiningShuttle_%d" % _shuttles.size()
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var front_path: String = (
		shuttle_texture_path
		if (not shuttle_texture_path.is_empty() and ResourceLoader.exists(shuttle_texture_path))
		else DRONE_TEX_PATH
	)
	var front_tex: Texture2D = load(front_path) as Texture2D if ResourceLoader.exists(front_path) else null
	var has_back: bool = not shuttle_back_texture_path.is_empty() and ResourceLoader.exists(shuttle_back_texture_path)
	var back_tex: Texture2D = load(shuttle_back_texture_path) as Texture2D if has_back else null
	if front_tex != null:
		sp.texture = front_tex
		var max_d: float = float(maxi(front_tex.get_width(), front_tex.get_height()))
		var sc: float = shuttle_target_size_px / maxf(max_d, 1.0)
		sp.scale = Vector2(sc, sc)
	sp.position = cave.global_position + Vector2(0.0, -24.0)
	sp.modulate = shuttle_carry_tint
	add_child(sp)
	_shuttles.append({
		"sprite": sp,
		"cave": cave,
		"to_hq": true,
		"carry": roundi(float(shipment_size) * yield_multiplier),
		"front_tex": front_tex,
		"back_tex": back_tex,
	})
	queue_redraw()


func _process(delta: float) -> void:
	if _hq_node == null or not is_instance_valid(_hq_node):
		return

	var hq_pos: Vector2 = _hq_node.global_position + Vector2(0.0, -28.0)
	for sh: Dictionary in _shuttles:
		var sp_v: Variant = sh["sprite"]
		var cave_v: Variant = sh["cave"]
		if not is_instance_valid(sp_v) or not (sp_v is Sprite2D) or not is_instance_valid(cave_v) or not (cave_v is Node2D):
			continue
		var sp: Sprite2D = sp_v as Sprite2D
		var cave: Node2D = cave_v as Node2D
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
				sp.modulate = shuttle_return_tint
			else:
				sh["to_hq"] = true
				sh["carry"] = roundi(float(shipment_size) * yield_multiplier)
				sp.modulate = shuttle_carry_tint
		else:
			sp.position += to_t.normalized() * drone_speed * delta
			sp.flip_h = to_t.x < -1.0
			var front_tex: Texture2D = sh.get("front_tex") as Texture2D
			var back_tex: Texture2D = sh.get("back_tex") as Texture2D
			if back_tex != null and to_t.y < -1.0:
				sp.texture = back_tex
			elif front_tex != null:
				sp.texture = front_tex
			var cur_tex: Texture2D = sp.texture
			var base_sc: float = shuttle_target_size_px / maxf(float(maxi(cur_tex.get_width(), cur_tex.get_height())), 1.0) if cur_tex != null else 0.1
			DEPTH_PERSP.apply_to_visual(sp, base_sc, sp.global_position.y)
	if not _shuttles.is_empty():
		queue_redraw()


func _draw() -> void:
	if _hq_node == null or not is_instance_valid(_hq_node):
		return
	var hq_pos: Vector2 = _hq_node.global_position + Vector2(0.0, -14.0)
	for cave: Node2D in _caves:
		if is_instance_valid(cave):
			draw_dashed_line(cave.global_position + Vector2(0.0, -8.0), hq_pos, route_line_color, 1.8, 7.0)
	for sh: Dictionary in _shuttles:
		if not bool(sh.get("to_hq", false)):
			continue
		var sp: Sprite2D = sh["sprite"] as Sprite2D
		if not is_instance_valid(sp):
			continue
		# جوهرة خامات مضيئة فوق الناقلة أثناء نقل المعادن إلى القلعة
		var gem_c: Vector2 = sp.position + Vector2(0.0, -24.0)
		var pts := PackedVector2Array([
			gem_c + Vector2(0.0, -6.5),
			gem_c + Vector2(5.5, 0.0),
			gem_c + Vector2(0.0, 6.5),
			gem_c + Vector2(-5.5, 0.0),
		])
		draw_colored_polygon(pts, Color("#00FFA3"))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#FDE047"), 1.4)
