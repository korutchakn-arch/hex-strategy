class_name UnitGroup
extends RefCounted
## Слой 2, состояние. Группа бойцов: отряд игрока, гарнизон или патруль.
## Отряд и гарнизон устроены одинаково, отличаются только владельцем.

enum Controller { PLAYER, AI }

var side: int
var controller: Controller
var units: Array[Unit] = []


func _init(group_side: int, group_controller: Controller) -> void:
	side = group_side
	controller = group_controller


func add(unit: Unit) -> void:
	units.append(unit)


func alive_units() -> Array[Unit]:
	var result: Array[Unit] = []
	for unit in units:
		if unit.is_alive():
			result.append(unit)
	return result


func is_defeated() -> bool:
	return alive_units().is_empty()
