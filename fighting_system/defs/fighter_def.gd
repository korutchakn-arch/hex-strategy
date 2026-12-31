class_name FighterDef
extends Resource
## Описание бойца: три атрибута, перк и снаряжение.

## Имя берётся из data/texts.tres, поле fighter_<id>.
@export var id: String = ""
## Могучесть.
@export_range(1, 20) var strength: int = 10
## Прудкость.
@export_range(1, 20) var agility: int = 10
## Телосложение.
@export_range(1, 20) var constitution: int = 10
## Перк «Атака на бегу»: после удара можно отойти за выносливость.
@export var hit_and_run: bool = false
@export var gear: Array[FightGear] = []


func title() -> String:
	return FightTexts.of("fighter_" + id)
