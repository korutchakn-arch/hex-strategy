class_name ItemDef
extends Resource
## Слой 1, определения. Предмет экипировки: шлем, доспех, оружие, щит.
## Только данные. Как предмет выглядит на пешке, решает отображение по полю look
## (scenes/battle/pawn_looks.gd). Новый предмет = новый .tres в data/items/.

## Куда надевается предмет. Одна вещь на слот.
enum Slot {
	HEAD,       ## шлем, капюшон
	BODY,       ## доспех, стёганка, накидка
	MAIN_HAND,  ## оружие в правой руке
	OFF_HAND,   ## щит или второе оружие в левой руке
}

@export var id: String = ""
@export var display_name: String = ""
@export var slot: Slot = Slot.MAIN_HAND
## Тип оружия: "sword", "axe", "mace", "bow"... Пусто — не оружие.
## Сюда позже привяжутся перки класса за владение оружием (см. README).
@export var weapon_type: String = ""
## Каким рисунком показывать предмет (см. scenes/battle/pawn_looks.gd).
@export var look: String = ""
## Основной цвет (металл, дерево, ткань) и цвет отделки.
@export var color: Color = Color(0.6, 0.62, 0.65)
@export var trim_color: Color = Color(0.4, 0.3, 0.2)
## true — часть предмета красится в цвет стороны (поле щита, накидка),
## чтобы свои и чужие различались с первого взгляда.
@export var shows_side_color: bool = false
@export_multiline var description: String = ""

@export_group("Спрайт PVGames")
## Папка части пака PVGames, которая рисуется на персонаже (см. CharacterSheet).
@export var sprite_front: String = ""
## Часть предмета за спиной персонажа (щит на спине, ножны): рисуется под телом.
@export var sprite_back: String = ""
## Шлем закрывает волосы.
@export var hides_hair: bool = false
