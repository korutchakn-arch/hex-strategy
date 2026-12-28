class_name Caravan
extends Squad
## Слой 2, состояние. Караван везёт добычу захваченного объекта в замок
## владельца. Движется по тем же правилам, что и отряд (MovementRules),
## но лежит отдельно, в WorldMap.caravans: командовать им нельзя.

## Объект, из которого вышел караван.
var object_id: int
## Груз: id ресурса -> количество.
var cargo: Dictionary = {}
## Дошёл до замка, груз сдан на склад.
var arrived: bool = false


func _init(caravan_id: int, caravan_owner: int, region: MapRegion, from_object: int, load: Dictionary) -> void:
	super(caravan_id, caravan_owner, region)
	object_id = from_object
	cargo = load
	speed = 36.0  # гружёная повозка медленнее отряда
