class_name FightGear
extends Resource
## Предмет глазами боевой системы: вес и боевые числа.
## Внешний вид берётся из обычного предмета игры (item).

## Имя берётся из data/texts.tres, поле gear_<id>.
@export var id: String = ""
@export var weight: float = 1.0
## Урон оружия до прибавки от силы. 0 — не оружие.
@export var damage: int = 0
@export var two_handed: bool = false
## Броня снимает столько урона с каждого удара.
@export var armor: int = 0
## Щит: прибавка к защите спереди и сбоку.
@export var shield: int = 0
@export var item: ItemDef


## Входит ли в «вес брони» для стилей: доспех, шлем, щит.
func is_armor() -> bool:
	return armor > 0 or shield > 0


func title() -> String:
	return FightTexts.of("gear_" + id)
