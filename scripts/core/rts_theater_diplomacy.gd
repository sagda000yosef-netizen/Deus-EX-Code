extends Node

## مصفوفة الدبلوماسية والعلاقات متعددة الفصائل للمسرح الخماسي (DEUS / ARES / GAIA / ORACLE / PROMETHEUS).
## تدير العلاقات الزوجية بين جميع الفصائل الخمسة وتدعم الهدنة والتحالف ومشاركة الرؤية والأزمات الحية.

signal relation_changed(fac_a: String, fac_b: String, new_state: String, standing: int)
signal diplomatic_flashpoint(payload: Dictionary)

const FACTION_ORDER: Array[String] = ["deus", "ares", "gaia", "oracle", "prometheus"]

const STATE_HOSTILE: String = "hostile"
const STATE_CONTESTED: String = "contested"
const STATE_CEASEFIRE: String = "ceasefire"
const STATE_ALLIED: String = "allied"

const THRESHOLD_HOSTILE_MAX: int = -15
const THRESHOLD_CONTESTED_MAX: int = 24
const THRESHOLD_CEASEFIRE_MAX: int = 59

var player_faction_id: String = "deus"
var primary_rival_id: String = "ares"
var _standings: Dictionary = {} # "a|b" sorted key -> int (-100..100)


func _ready() -> void:
	add_to_group("rts_theater_diplomacy")


static func _pair_key(fac_a: String, fac_b: String) -> String:
	var a: String = fac_a.to_lower()
	var b: String = fac_b.to_lower()
	return "%s|%s" % [a, b] if a <= b else "%s|%s" % [b, a]


static func state_from_standing(val: int) -> String:
	if val <= THRESHOLD_HOSTILE_MAX:
		return STATE_HOSTILE
	if val <= THRESHOLD_CONTESTED_MAX:
		return STATE_CONTESTED
	if val <= THRESHOLD_CEASEFIRE_MAX:
		return STATE_CEASEFIRE
	return STATE_ALLIED


static func state_label_ar(state_id: String) -> String:
	match state_id:
		STATE_HOSTILE: return "عدائي"
		STATE_CONTESTED: return "تنافس متوتر"
		STATE_CEASEFIRE: return "هدنة تكتيكية"
		STATE_ALLIED: return "تحالف كامل"
	return "تنافس"


static func are_factions_hostile_in_tree(tree: SceneTree, fac_a: String, fac_b: String) -> bool:
	var a: String = fac_a.to_lower()
	var b: String = fac_b.to_lower()
	if a.is_empty() or b.is_empty() or a == b:
		return false
	if tree != null:
		var node: Node = tree.get_first_node_in_group("rts_theater_diplomacy")
		if node != null and node.has_method("are_hostile"):
			return bool(node.call("are_hostile", a, b))
	return true


func reset_pentagon_defaults(scenario_id: String, p_fid: String, r_fid: String) -> void:
	player_faction_id = p_fid.to_lower()
	primary_rival_id = r_fid.to_lower()
	_standings.clear()

	# تهيئة أساسية متوازنة (تنافس محايد متوتر كأرضية عامة)
	for i: int in range(FACTION_ORDER.size()):
		for j: int in range(i + 1, FACTION_ORDER.size()):
			var fa: String = FACTION_ORDER[i]
			var fb: String = FACTION_ORDER[j]
			_standings[_pair_key(fa, fb)] = 0

	# الخصم الرئيسي يبدأ في عداء صريح مع اللاعب
	set_standing(player_faction_id, primary_rival_id, -65)

	# علاقات أيديولوجية متداخلة بين الفصائل الخمسة كي تقاتل بعضها أيضًا وليس اللاعب فقط
	set_standing("ares", "gaia", -60)
	set_standing("ares", "deus", -50)
	set_standing("oracle", "prometheus", -45)
	set_standing("deus", "prometheus", -35)
	set_standing("gaia", "oracle", 15)
	set_standing("oracle", "deus", 20)

	# تلوين خاص بكل سيناريو دون كسر العداوة الأساسية للخصم الرئيسي
	if scenario_id == "prophecy_vs_forest":
		if primary_rival_id != "ares":
			set_standing(player_faction_id, "ares", -40)
	elif scenario_id == "unbound_cloud":
		set_standing("prometheus", "deus", -65)
		set_standing("gaia", "prometheus", 28)
	elif scenario_id == "flame_roots":
		set_standing("ares", "gaia", -75)
		set_standing("oracle", "ares", -45)

	# إعادة تثبيت عداوة الخصم الرئيسي لو تداخلت مع قاعدة عامة
	set_standing(player_faction_id, primary_rival_id, -65)


func get_standing(fac_a: String, fac_b: String) -> int:
	var a: String = fac_a.to_lower()
	var b: String = fac_b.to_lower()
	if a == b:
		return 100
	return int(_standings.get(_pair_key(a, b), 0))


func set_standing(fac_a: String, fac_b: String, val: int) -> void:
	var a: String = fac_a.to_lower()
	var b: String = fac_b.to_lower()
	if a == b:
		return
	var clamped: int = clampi(val, -100, 100)
	var key: String = _pair_key(a, b)
	_standings[key] = clamped
	var st: String = state_from_standing(clamped)
	relation_changed.emit(a, b, st, clamped)


func adjust_standing(fac_a: String, fac_b: String, delta: int) -> String:
	var next_val: int = clampi(get_standing(fac_a, fac_b) + delta, -100, 100)
	set_standing(fac_a, fac_b, next_val)
	return get_relation_state(fac_a, fac_b)


func get_relation_state(fac_a: String, fac_b: String) -> String:
	if fac_a.to_lower() == fac_b.to_lower():
		return STATE_ALLIED
	return state_from_standing(get_standing(fac_a, fac_b))


func are_hostile(fac_a: String, fac_b: String) -> bool:
	var a: String = fac_a.to_lower()
	var b: String = fac_b.to_lower()
	if a.is_empty() or b.is_empty() or a == b:
		return false
	var st: String = get_relation_state(a, b)
	return st == STATE_HOSTILE or st == STATE_CONTESTED


func are_allied(fac_a: String, fac_b: String) -> bool:
	var a: String = fac_a.to_lower()
	var b: String = fac_b.to_lower()
	if a == b:
		return true
	return get_relation_state(a, b) == STATE_ALLIED


func form_ceasefire(fac_a: String, fac_b: String) -> void:
	if get_standing(fac_a, fac_b) < 35:
		set_standing(fac_a, fac_b, 35)


func form_alliance(fac_a: String, fac_b: String) -> void:
	if get_standing(fac_a, fac_b) < 70:
		set_standing(fac_a, fac_b, 70)


func declare_rivalry(fac_a: String, fac_b: String) -> void:
	set_standing(fac_a, fac_b, -65)


func count_allies_for(fac_id: String) -> int:
	var f: String = fac_id.to_lower()
	var cnt: int = 0
	for other: String in FACTION_ORDER:
		if other != f and are_allied(f, other):
			cnt += 1
	return cnt


func get_hostile_factions_for(fac_id: String) -> Array[String]:
	var f: String = fac_id.to_lower()
	var out: Array[String] = []
	for other: String in FACTION_ORDER:
		if other != f and are_hostile(f, other):
			out.append(other)
	return out
