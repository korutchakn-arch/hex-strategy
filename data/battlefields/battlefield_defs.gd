class_name BattlefieldDefs
extends RefCounted
## Слой 1, определения. Какое поле боя у какого ландшафта мировой карты.
## Ключ — id ландшафта клетки мировой карты (строка), значение — BattlefieldDef.
## Пока есть только лес; остальные ландшафты временно получают лес.

const DEFAULT_TERRAIN := "forest"

const BY_TERRAIN := {
	"forest": preload("res://data/battlefields/forest.tres"),
}


static func has_terrain(terrain_id: String) -> bool:
	return BY_TERRAIN.has(terrain_id)


static func for_terrain(terrain_id: String) -> BattlefieldDef:
	if BY_TERRAIN.has(terrain_id):
		return BY_TERRAIN[terrain_id]
	push_warning("Нет поля боя для ландшафта «%s», берём «%s»" % [terrain_id, DEFAULT_TERRAIN])
	return BY_TERRAIN[DEFAULT_TERRAIN]
