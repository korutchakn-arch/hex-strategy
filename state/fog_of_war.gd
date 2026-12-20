class_name FogOfWar
extends RefCounted
## Слой 2, состояние. Туман войны одного игрока на карте мира.
## explored: регион хоть раз был виден (остаётся в полутьме, видно рельеф
## и постройки). visible: регион виден прямо сейчас (видно чужие отряды).

var player: int
var explored: PackedByteArray
var visible: PackedByteArray


func _init(fog_player: int, region_count: int) -> void:
	player = fog_player
	explored = PackedByteArray()
	explored.resize(region_count)
	visible = PackedByteArray()
	visible.resize(region_count)


func is_explored(region_id: int) -> bool:
	return explored[region_id] != 0


func is_visible(region_id: int) -> bool:
	return visible[region_id] != 0
