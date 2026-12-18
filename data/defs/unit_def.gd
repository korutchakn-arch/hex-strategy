class_name UnitDef
extends Resource
## Слой 1, определения. Описание типа бойца: только данные, без логики.
## Конкретные бойцы лежат в data/units/*.tres и создаются в редакторе.

@export var id: String = ""
@export var display_name: String = ""
@export var max_hp: int = 10
@export var attack: int = 1
@export var defense: int = 0
@export var initiative: int = 10
## Сколько шестиугольников боец проходит за ход.
@export var speed: int = 3
