class_name FightGear
extends Resource
## Предмет глазами боевой системы: вес и боевые числа.
## Внешний вид берётся из обычного предмета игры (item).

## Особый приём, который даёт оружие.
enum Trick {
	NONE,
	GAP,   ## рапира, кинжал: укол в зазор
	CRUSH, ## молот, булава: сокрушение
	WALL,  ## копьё: стена копий
	HOOK,  ## алебарда: крюк
	AIM    ## лук: прицеливание
}

## Имя берётся из data/texts.tres, поле gear_<id>.
@export var id: String = ""
@export var weight: float = 1.0
## Урон оружия до прибавки от атрибута. 0 — не оружие.
@export var damage: int = 0
## Тяжёлое оружие бьёт от могучести и сильнее ломает броню, лёгкое бьёт от прудкости.
@export var heavy: bool = false
## Полный урон на расстоянии от good_from до reach гексов. Ближе (до near)
## и дальше (до far) удар идёт с Disadvantage, за этими границами его нет.
@export var near: int = 1
@export var good_from: int = 1
@export var reach: int = 1
@export var far: int = 1
## Стрелковое и метательное: парировать нельзя, вплотную к врагу из лука не стреляют.
@export var ranged: bool = false
## Сколько бросков на поясе. 0 — не метательное.
@export var throws: int = 0
@export var trick: Trick = Trick.NONE
## Сколько добавляет к общей полоске брони.
@export var armor: int = 0
## Прочность щита. 0 — не щит.
@export var shield: int = 0
@export var item: ItemDef

@export_group("Спрайт PVGames")
## Папка части пака, которая рисуется на бойце, и часть за его спиной.
@export var sprite_front: String = ""
@export var sprite_back: String = ""
## Шлем закрывает волосы.
@export var hides_hair: bool = false


func hits_at(distance: int) -> bool:
	return distance >= near and distance <= far


func weak_at(distance: int) -> bool:
	return distance < good_from or distance > reach


func title() -> String:
	return FightTexts.of("gear_" + id)
