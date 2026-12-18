class_name Battle
extends RefCounted
## Слой 2, состояние. Один бой: поле, группы бойцов и генератор случайных
## чисел с известным seed, чтобы бой можно было повторить.

var seed_value: int
var rng := RandomNumberGenerator.new()
## Поле боя: шестиугольник радиуса radius вокруг (0, 0).
var radius: int
var groups: Array[UnitGroup] = []
var round_number: int = 0
var turn_queue: Array[int] = []
var has_moved: bool = false
var winner_side: int = -1


func _init(battle_seed: int, field_radius: int) -> void:
	seed_value = battle_seed
	rng.seed = battle_seed
	radius = field_radius


func all_units() -> Array[Unit]:
	var result: Array[Unit] = []
	for group in groups:
		result.append_array(group.units)
	return result


func unit_by_id(unit_id: int) -> Unit:
	for unit in all_units():
		if unit.id == unit_id:
			return unit
	return null


func active_unit() -> Unit:
	if turn_queue.is_empty():
		return null
	var unit := unit_by_id(turn_queue[0])
	if unit != null and unit.is_alive():
		return unit
	return null


func unit_at(coord: Vector2i) -> Unit:
	for unit in all_units():
		if unit.is_alive() and unit.coord == coord:
			return unit
	return null


func group_of(unit: Unit) -> UnitGroup:
	for group in groups:
		if unit in group.units:
			return group
	return null
