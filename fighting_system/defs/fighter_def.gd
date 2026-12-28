class_name FighterDef
extends Resource
## Описание бойца: три атрибута, отдельно атака и защита, стиль (первый бесплатный перк) и снаряжение.

enum Style {
	NONE,
	DODGER,  ## ловкач: гарантированный уворот
	BRUTE,   ## силач: мощный удар пробивает щит
	STALWART ## стойкий: первый пропущенный удар за раунд слабее
}

## Имя берётся из data/texts.tres, поле fighter_<id>.
@export var id: String = ""
@export_range(1, 20) var strength: int = 10
@export_range(1, 20) var agility: int = 10
@export_range(1, 20) var constitution: int = 10
## Боевые характеристики не зависят от атрибутов (как в Battle Brothers):
## растут сами, позже от класса и прокачки.
@export_range(1, 25) var attack: int = 10
@export_range(1, 25) var defense: int = 6
@export var style: Style = Style.NONE
@export var gear: Array[FightGear] = []


func title() -> String:
	return FightTexts.of("fighter_" + id)
