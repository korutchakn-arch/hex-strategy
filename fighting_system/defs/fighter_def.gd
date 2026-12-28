class_name FighterDef
extends Resource
## Описание бойца: три атрибута, стиль (первый бесплатный перк) и снаряжение.

enum Style {
	NONE,
	DODGER,  ## ловкач: гарантированный уворот
	BRUTE,   ## силач: мощный удар пробивает щит
	STALWART ## стойкий: первый пропущенный удар за раунд слабее
}

@export var display_name: String = ""
@export_range(1, 20) var strength: int = 10
@export_range(1, 20) var agility: int = 10
@export_range(1, 20) var constitution: int = 10
## Владение оружием: прибавка к атаке. Позже придёт от класса и прокачки.
@export var weapon_skill: int = 0
@export var style: Style = Style.NONE
@export var gear: Array[FightGear] = []
