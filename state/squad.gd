class_name Squad
extends RefCounted
## Слой 2, состояние. Отряд на карте мира. Движется непрерывно (не по клеткам):
## позиция в координатах карты, маршрут = список точек.

var id: int
## Индекс игрока-владельца, -1 = нейтралы.
var owner: int
## Бойцы отряда. Это те же Unit, что выходят в бой: раны и экипировка
## остаются на них между боями. Стартовый состав собирает SquadSetup.
var group: UnitGroup
var position: Vector2
## Регион, в котором отряд сейчас стоит.
var region_id: int
## Оставшиеся точки маршрута и регионы, к которым они относятся.
var waypoints: PackedVector2Array = []
var waypoint_regions: PackedInt32Array = []
## Куда смотрит отряд (единичный вектор в координатах карты).
## От него зависит конус обзора.
var facing: Vector2 = Vector2(1, 1).normalized()
## Обзор: дальность конуса, полный угол конуса и круг ближнего обзора
## (видно всё вокруг себя, даже за спиной).
var vision_range: float = 360.0
var vision_angle_deg: float = 100.0
var vision_near: float = 80.0
## Базовая скорость в единицах карты за игровой час (по местности со
## стоимостью 1). За сутки по равнине отряд проходит speed * 24 единиц.
var speed: float = 45.0


func _init(squad_id: int, squad_owner: int, region: MapRegion) -> void:
	id = squad_id
	owner = squad_owner
	group = UnitGroup.new(owner, UnitGroup.Controller.PLAYER if owner == 0 else UnitGroup.Controller.AI)
	region_id = region.id
	position = region.center


func is_moving() -> bool:
	return not waypoints.is_empty()
