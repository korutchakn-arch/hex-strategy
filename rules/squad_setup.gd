class_name SquadSetup
extends RefCounted
## Слой 3, правила. Стартовый состав отряда на карте мира.
## Всё зависит только от seed карты: одинаковый seed = те же бойцы и имена.

## С кем отряд начинает партию. Позже состав будет зависеть от фракции и лидера.
const STARTING_UNITS: Array[UnitDef] = [
	preload("res://data/units/test_swordsman.tres"),
	preload("res://data/units/test_swordsman.tres"),
	preload("res://data/units/test_swordsman.tres"),
]

## Какую долю здоровья раненый восстанавливает за ночь.
const NIGHT_HEAL := 1.0 / 3.0


static func add_starting_units(squad: Squad, map_seed: int) -> void:
	# Свой генератор: имена не сдвигают случайные числа остальной карты.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map_seed, "squad", squad.owner])
	for def in STARTING_UNITS:
		var unit := Unit.new(def, Vector2i.ZERO, squad.group.units.size())
		unit.unit_name = pick_name(rng, squad.group)
		squad.group.add(unit)


## Новый отряд вместо погибшего целиком. Временно, пока в замке нет найма.
static func replace_fallen_squad(squad: Squad, map_seed: int, day: int) -> void:
	squad.group.units.clear()
	add_starting_units(squad, hash([map_seed, day]))


## Утро: погибшие уходят из списка отряда, раненые за ночь лечатся
## на NIGHT_HEAL от полного здоровья.
static func new_day(map: WorldMap) -> void:
	for squad in map.squads:
		squad.group.units.assign(squad.group.alive_units())
		for unit in squad.group.units:
			unit.hp = mini(unit.def.max_hp, unit.hp + ceili(unit.def.max_hp * NIGHT_HEAL))


## Случайное имя, которого ещё нет в группе. Если заняты все, имя повторится.
static func pick_name(rng: RandomNumberGenerator, group: UnitGroup) -> String:
	var free: Array[String] = []
	for candidate in HumanNames.ALL:
		if not group.units.any(func(u: Unit) -> bool: return u.unit_name == candidate):
			free.append(candidate)
	if free.is_empty():
		return HumanNames.ALL[rng.randi_range(0, HumanNames.ALL.size() - 1)]
	return free[rng.randi_range(0, free.size() - 1)]
