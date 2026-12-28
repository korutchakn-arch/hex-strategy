class_name Treasury
extends RefCounted
## Слой 2, состояние. Склад игрока: сколько у него каждого ресурса.

## id ресурса -> количество.
var amounts: Dictionary = {}


func amount(id: String) -> int:
	return int(amounts.get(id, 0))


func add(id: String, count: int) -> void:
	amounts[id] = amount(id) + count


func to_dict() -> Dictionary:
	return {"amounts": amounts.duplicate()}


static func from_dict(data: Dictionary) -> Treasury:
	var t := Treasury.new()
	t.amounts = (data.get("amounts", {}) as Dictionary).duplicate()
	return t
