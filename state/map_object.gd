class_name MapObject
extends RefCounted
## Слой 2, состояние. Объект на карте мира: город, рудник, логово...
## Патрули добавятся компонентом позже.

var id: int
var def: MapObjectDef
var region_id: int
var position: Vector2
## Индекс игрока-владельца, -1 = ничей.
var owner: int = -1
## Охрана внутри объекта. Пустая = объект можно занять без боя.
var garrison: UnitGroup


func _init(object_id: int, object_def: MapObjectDef, region: MapRegion, object_owner: int = -1) -> void:
	id = object_id
	def = object_def
	region_id = region.id
	position = region.center
	owner = object_owner
	garrison = UnitGroup.new(-1, UnitGroup.Controller.AI)
	if owner < 0:
		for guard in def.guards:
			garrison.add(Unit.new(guard))
