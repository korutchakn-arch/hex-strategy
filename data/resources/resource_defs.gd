class_name ResourceDefs
extends RefCounted
## Слой 1, определения. Все ресурсы игры в том порядке, в каком их показывает
## панель на карте мира.

const ALL: Array[ResourceDef] = [
	preload("res://data/resources/gold.tres"),
	preload("res://data/resources/wood.tres"),
	preload("res://data/resources/iron.tres"),
	preload("res://data/resources/essence.tres"),
]


static func by_id(id: String) -> ResourceDef:
	for def in ALL:
		if def.id == id:
			return def
	return null


## «+10 дерева, +5 железа» (порядок как на панели). plus = false: без плюсов.
static func format_amounts(amounts: Dictionary, plus: bool = true) -> String:
	var parts := PackedStringArray()
	for def in ALL:
		var n := int(amounts.get(def.id, 0))
		if n != 0:
			parts.append("%s%d %s" % ["+" if plus else "", n, def.genitive])
	return ", ".join(parts)
