class_name UnitDef
extends Resource
## Слой 1, определения. Описание типа бойца: только данные, без логики.
## Конкретные бойцы лежат в data/units/*.tres и создаются в редакторе.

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
## Тип атаки. MELEE создаёт зону контроля на соседних клетках.
@export var attack_kind: AttackKind = AttackKind.MELEE
## Сколько атак по возможности боец может провести за раунд.
@export var opportunity_attacks: int = 1


## Создаёт ли боец зону контроля (ЗК): соседние гексы. Враг, который уходит
## из ЗК, получает атаку по возможности.
func exerts_zone_of_control() -> bool:
	return attack_kind == AttackKind.MELEE
