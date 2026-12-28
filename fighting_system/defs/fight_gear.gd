class_name FightGear
extends Resource
## Предмет глазами боевой системы: вес и боевые числа.
## Внешний вид берётся из обычного предмета игры (item).

@export var display_name: String = ""
@export var weight: float = 1.0
## Урон оружия до прибавки от атрибута. 0 — не оружие.
@export var damage: int = 0
@export var two_handed: bool = false
## Лёгкое оружие: прибавка к урону от ловкости, а не от силы.
@export var finesse: bool = false
## Броня снимает столько урона с каждого удара.
@export var armor: int = 0
## Щит: столько урона отбивает за раунд спереди и сбоку.
@export var block: int = 0
@export var item: ItemDef


## Входит ли в «вес брони» для стилей: доспех, шлем, щит.
func is_armor() -> bool:
	return armor > 0 or block > 0
