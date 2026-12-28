class_name FightBalance
extends Resource
## Все числа боевой системы в одном месте. Правятся в редакторе:
## fighting_system/data/balance.tres. Формулы, где они работают, в fight_stats.gd.

@export_group("Атрибуты")
## Среднее значение атрибута: от него считаются прибавки и штрафы.
@export var attribute_base: int = 10
@export var hp_per_constitution: int = 5
@export var stamina_per_constitution: float = 1.0
## Выносливость, которая сама возвращается в начале хода, за единицу телосложения.
@export var regen_per_constitution: float = 0.2

@export_group("Вес и ход")
## Вся надетая экипировка не тяжелее: боец лёгкий (уворот и скользящий удар).
@export var light_limit_kg: float = 15.0
## За каждые столько кг сверх лимита запас выносливости меньше на 1.
@export var kg_per_stamina: float = 4.0
## Столько кг сверх лимита прощает каждая единица могучести выше средней.
@export var kg_forgiven_per_strength: float = 2.0
@export var light_move: int = 4
@export var heavy_move: int = 3
## С такой прудкостью лёгкий боец ходит на клетку дальше.
@export var fast_agility: int = 14
## С таким весом тяжёлый боец ходит на клетку меньше.
@export var slow_weight_kg: float = 30.0
## Шаг из клетки рядом с врагом стоит на столько очков хода дороже.
@export var zone_step_cost: int = 1

@export_group("Удар")
## С разбега в столько клеток удар получает Disadvantage. 1 клетка бесплатна.
@export var run_steps: int = 2
## Урон с Disadvantage, в процентах.
@export var disadvantage_percent: int = 50

@export_group("Активная защита")
## Сколько ударов за раунд можно отбить блоком или парированием.
@export var defense_charges: int = 1
## Сколько зарядов добавляет тотальная защита.
@export var total_defense_charges: int = 2
## С какой прудкости открыт уворот и сколько единиц нужно на каждый следующий.
@export var dodge_agility: int = 12
@export var agility_per_dodge: int = 2
## Цена первого, второго, третьего уворота за раунд. Дальше цена как у последнего.
@export var dodge_costs: Array[int] = [2, 4, 6]
@export var block_cost: int = 2
@export var block_absorb: int = 6
@export var parry_cost: int = 2
@export var parry_absorb: int = 4
## Прибавка к блоку и парированию в тотальной защите.
@export var total_defense_absorb: int = 2
## Столько врагов вплотную считаются окружением (или если шагнуть некуда).
@export var surround_count: int = 3
## Урон скользящего удара, в процентах.
@export var glance_percent: int = 70

@export_group("Приёмы за выносливость")
@export var charge_cost: int = 2
## Самый длинный разбег в натиске.
@export var charge_steps: int = 4
@export var feint_cost: int = 2
@export var flurry_cost: int = 3
@export var all_out_cost: int = 2
@export var all_out_percent: int = 180
@export var gap_cost: int = 2
@export var crush_cost: int = 2
## Прибавка сокрушения по броне и щиту за единицу могучести выше средней.
@export var break_per_strength: int = 2
## Сколько урона сокрушения гасит каждая единица брони, в процентах (обычно 100).
@export var crush_armor_percent: int = 50
@export var wall_cost: int = 2
@export var hook_cost: int = 2
@export var aim_cost: int = 2
@export var throw_cost: int = 0
## Атака на бегу: цена и сколько клеток можно отойти после удара.
@export var retreat_cost: int = 2
@export var retreat_steps: int = 2
@export var rest_stamina: int = 4
