class_name BiomeDef
extends Resource
## Слой 1, определения. Тип местности на карте мира: только данные.
## Сами биомы лежат в data/biomes/*.tres.

@export var id: String = ""
@export var display_name: String = ""
## Базовый цвет региона на карте (пока вместо текстур).
@export var color: Color = Color.GRAY
## Вода: по ней отряд не ходит, объекты не ставятся.
@export var is_water: bool = false
## Базовая стоимость перехода через регион (дорога = 0.5, равнина = 1).
## Пригодится для MovementRules.cost() и поиска пути.
@export var move_cost: float = 1.0
## Теги для условий перков и расстановки объектов: "forest", "mountain"...
@export var tags: PackedStringArray = []
