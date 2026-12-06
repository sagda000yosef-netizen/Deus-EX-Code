class_name RTSEconomyManager
extends Node

# cspell:disable
## مدير اقتصاد الموارد للنسخة الأولى (ENERGY + ALLOYS) مع دعم التوسع لـ DATA و CORE FRAGMENTS.

signal resources_changed(energy_used: int, energy_capacity: int, alloys: int, data_res: int, core_fragments: int)

const PROGRESSION := preload("res://ui/hud/deus_progression_panel.gd")
const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")

var energy_capacity: int = 40
var energy_used: int = 0
var alloys: float = 400.0
var data_res: int = 0
var core_fragments: int = 0
var alloy_income_per_sec: float = 0.0
var data_income_per_sec: float = 0.0

var _last_emitted_alloys: int = -1
var _data_accum: float = 0.0


func setup_initial(start_energy_cap: int, start_alloys: int, apply_perks: bool = true, start_data: int = 0) -> void:
	energy_capacity = start_energy_cap
	energy_used = 0
	alloys = roundf(float(start_alloys) * DIFFICULTY.get_player_resource_mult()) if apply_perks else float(start_alloys)
	if apply_perks and PROGRESSION.is_perk_unlocked("start_resources"):
		energy_capacity += 200
		alloys += 150.0
	data_res = maxi(0, start_data)
	core_fragments = 0
	alloy_income_per_sec = 0.0
	_data_accum = 0.0
	_emit_now()


func register_building(energy_out: int, energy_in: int, income_per_sec: float) -> void:
	energy_capacity += energy_out
	energy_used += energy_in
	alloy_income_per_sec += income_per_sec
	_emit_now()


## يعكس تأثير register_building عند تدمير/إزالة منشأة حتى لا تبقى القدرة والدخل والعبء زائدة.
func unregister_building(energy_out: int, energy_in: int, income_per_sec: float) -> void:
	energy_capacity = maxi(0, energy_capacity - energy_out)
	energy_used = maxi(0, energy_used - energy_in)
	alloy_income_per_sec = maxf(0.0, alloy_income_per_sec - income_per_sec)
	_emit_now()


func can_afford(alloy_cost: int, extra_energy_needed: int = 0) -> bool:
	if int(alloys) < alloy_cost:
		return false
	if extra_energy_needed > 0 and (energy_used + extra_energy_needed) > energy_capacity:
		return false
	return true


func spend_alloys(amount: int) -> bool:
	if int(alloys) < amount:
		return false
	alloys -= float(amount)
	_emit_now()
	return true


func add_energy_upkeep(amount: int) -> void:
	energy_used += amount
	_emit_now()


func is_low_power() -> bool:
	return energy_used > energy_capacity


func get_alloys_int() -> int:
	return int(alloys)


func add_salvage_resources(alloy_amount: int, data_amount: int) -> void:
	if alloy_amount > 0:
		alloys += float(alloy_amount)
	if data_amount > 0:
		data_res += data_amount
	_emit_now()


func can_afford_data(amount: int) -> bool:
	return data_res >= maxi(0, amount)


func spend_data(amount: int) -> bool:
	var cost: int = maxi(0, amount)
	if data_res < cost:
		return false
	data_res -= cost
	_emit_now()
	return true


func add_data(amount: int) -> void:
	if amount > 0:
		data_res += amount
		_emit_now()


func set_data_income(rate: float) -> void:
	data_income_per_sec = maxf(0.0, rate)


func _process(delta: float) -> void:
	var dirty: bool = false
	if alloy_income_per_sec > 0.0:
		var mult: float = 0.5 if is_low_power() else 1.0
		alloys += alloy_income_per_sec * mult * delta
		if int(alloys) != _last_emitted_alloys:
			dirty = true
	if data_income_per_sec > 0.0:
		_data_accum += data_income_per_sec * delta
		if _data_accum >= 1.0:
			var whole: int = floori(_data_accum)
			_data_accum -= float(whole)
			data_res += whole
			dirty = true
	if dirty:
		_emit_now()


func _emit_now() -> void:
	_last_emitted_alloys = int(alloys)
	resources_changed.emit(energy_used, energy_capacity, _last_emitted_alloys, data_res, core_fragments)
