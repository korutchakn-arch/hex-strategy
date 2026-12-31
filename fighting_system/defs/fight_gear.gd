class_name FightGear
extends Resource
## Предмет глазами боевой системы: вес и боевые числа.
## Внешний вид берётся из обычного предмета игры (item).

## Имя берётся из data/texts.tres, поле gear_<id>.
@export var id: String = ""
@export var weight: float = 1.0
## Урон оружия до прибавки от атрибута. 0 — не оружие.
@export var damage: int = 0
## Тяжёлое оружие бьёт от могучести и сильнее ломает броню, лёгкое бьёт от прудкости.
@export var heavy: bool = false
## Сколько добавляет к общей полоске брони.
@export var armor: int = 0
## Прочность щита. 0 — не щит.
@export var shield: int = 0
@export var item: ItemDef


func title() -> String:
	return FightTexts.of("gear_" + id)
