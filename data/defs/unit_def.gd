class_name UnitDef
extends Resource
## Слой 1, определения. Описание типа бойца: только данные, без логики.
## Конкретные бойцы лежат в data/units/*.tres и создаются в редакторе.
##
## display_name — это класс бойца («Мечник»), а не его имя. Класс не привязан
## к оружию: мечник может взять лук или булаву (см. README, «Классы и экипировка»).

## Как боец атакует. Бойцы ближнего боя создают зону контроля вокруг себя.
enum AttackKind { MELEE, RANGED }

@export var id: String = ""
@export var display_name: String = ""
@export var max_hp: int = 10
@export var attack: int = 1
@export var defense: int = 0
@export var initiative: int = 10
## Сколько шестиугольников боец проходит за ход.
@export var speed: int = 3
## Дальность обзора в клетках (туман войны в бою). Деревья и валуны закрывают обзор.
@export var vision: int = 5
## Основа фигурки, на которую надевается экипировка: "human", "skeleton".
## Рисунки — в scenes/battle/pawn_looks.gd.
@export var body: String = "human"

@export_group("Спрайт PVGames")
## Папки частей пака PVGames под доспехом, снизу вверх (тело, штаны).
## Пусто — фигурка рисуется по body, как раньше. См. CharacterSheet.
@export var sprite_body: PackedStringArray = []
## Части лица поверх доспеха (борода).
@export var sprite_face: PackedStringArray = []
## Волосы: не рисуются, если шлем их закрывает (ItemDef.hides_hair).
@export var sprite_hair: String = ""
## Временная графика (прототип): заменить перед релизом, см. AI_CONTENT.md.
## Тест test_placeholder_art следит, чтобы каждый такой боец был в списке.
@export var placeholder_art: bool = false
@export_group("")

## С чем боец выходит в бой. Сейчас набор фиксированный для класса;
## позже экипировку будет выбирать игрок. По одному предмету на слот.
@export var starting_equipment: Array[ItemDef] = []
## Тип атаки. MELEE создаёт зону контроля на соседних гексах.
@export var attack_kind: AttackKind = AttackKind.MELEE
## Сколько атак по возможности боец может провести за раунд.
@export var opportunity_attacks: int = 1


## Создаёт ли боец зону контроля (ЗК): соседние гексы. Враг, который уходит
## из ЗК, получает атаку по возможности.
func exerts_zone_of_control() -> bool:
	return attack_kind == AttackKind.MELEE
