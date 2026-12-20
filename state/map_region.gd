class_name MapRegion
extends RefCounted
## Слой 2, состояние. Один регион карты мира (ячейка диаграммы Вороного).

var id: int
## Точка, вокруг которой построена ячейка Вороного.
var site: Vector2
## Центр масс многоугольника: сюда ставятся объекты и иконки.
var center: Vector2
var polygon: PackedVector2Array
## id соседних регионов (есть общая граница).
var neighbors: PackedInt32Array
## Высота и влажность 0..1 (ранги по всей карте, а не сырой шум).
var height: float = 0.0
var moisture: float = 0.0
var biome: BiomeDef
## Касается края карты.
var on_edge: bool = false
## Часть основного материка (на нём стоят старты и объекты).
var on_mainland: bool = false
## Зона: индекс игрока для стартовой зоны, -1 = нейтральная.
var zone: int = -1


func _init(region_id: int, region_site: Vector2) -> void:
	id = region_id
	site = region_site


func is_water() -> bool:
	return biome != null and biome.is_water
