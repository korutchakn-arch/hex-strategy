class_name TerrainObjectDef
extends Resource
## Слой 1, определения. Объект на поле боя: дерево, камень, ветки, бурьян.
## Только данные. Как объект выглядит, решает отображение по полю look,
## а куда его ставить — генератор арены (rules/arena_generator.gd).

@export var id: String = ""
@export var display_name: String = ""
## true — клетку нельзя занять и через неё нельзя пройти (деревья, валуны).
## false — объект просто лежит на клетке, на неё можно встать (ветки, трава).
@export var blocks_movement: bool = false
## true — сквозь объект не видно (туман войны): деревья, валуны.
@export var blocks_sight: bool = false
## Каким рисунком показывать объект (см. scenes/battle/terrain_object_view.gd).
@export var look: String = ""
@export_multiline var description: String = ""
