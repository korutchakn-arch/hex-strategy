class_name FightBalance
extends Resource
## Все числа боевой системы в одном месте. Правятся в редакторе:
## fighting_system/data/balance.tres. Формулы, где они работают, в fight_stats.gd.

@export_group("Атрибуты")
## Среднее значение атрибута: от него считаются прибавки и штрафы.
@export var attribute_base: int = 10
## Здоровья за единицу телосложения.
@export var hp_per_constitution: int = 4
## Сколько телосложения нужно на одно очко выносливости.
@export var constitution_per_stamina: int = 2
## Защита = ловкость минус это число.
@export var guard_offset: int = 6

@export_group("Нагрузка")
## Порог первой ступени = сила * это число (кг). Вторая ступень вдвое, третья втрое.
@export var load_step_per_strength: float = 1.5
@export var guard_per_load: int = 1
@export var attack_per_load: int = 1
@export var initiative_per_load: int = 2
@export var base_move: int = 4

@export_group("Манёвры")
@export var all_out_attack_bonus: int = 3
@export var all_out_defense_bonus: int = 6
@export var rest_stamina: int = 3

@export_group("Приёмы за выносливость")
@export var rush_cost: int = 2
@export var power_cost: int = 2
@export var power_bonus: int = 5
@export var flurry_cost: int = 4
@export var desperate_cost: int = 2
@export var desperate_bonus: int = 6
@export var dodge_cost: int = 1

@export_group("Стили")
## Ловкач уворачивается, только если броня не тяжелее; стойкому нужна броня тяжелее.
@export var armor_limit_kg: float = 15.0
## На сколько стойкий ослабляет первый пропущенный удар за раунд.
@export var stalwart_reduction: int = 3
