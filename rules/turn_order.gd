class_name TurnOrder
extends RefCounted
## Слой 3, правила. Очерёдность ходов в бою.
## Каждый раунд все живые бойцы ходят по одному разу, по убыванию инициативы.
## При равной инициативе первым ходит боец игрока (сторона с меньшим номером),
## дальше по порядку в отряде. Так порядок не зависит от случая и его легко
## предсказать по шкале внизу экрана.


## Начать бой с первого раунда.
static func start(battle: Battle) -> void:
	battle.round_number = 1
	battle.turn_queue = round_order(battle)
	_skip_dead(battle)


## Боец, который ходит сейчас, или null, если ходить некому.
static func current_unit(battle: Battle) -> Unit:
	if battle.turn_queue.is_empty():
		return null
	return battle.turn_queue[0]


## Текущий боец закончил ход: очередь сдвигается, при необходимости
## начинается новый раунд.
static func end_turn(battle: Battle) -> void:
	if not battle.turn_queue.is_empty():
		battle.turn_queue.pop_front()
	_skip_dead(battle)


## Порядок ходов на целый раунд для всех живых бойцов.
static func round_order(battle: Battle) -> Array[Unit]:
	var units: Array[Unit] = []
	var place := {}
	for group in battle.groups:
		for unit in group.alive_units():
			place[unit] = Vector2i(group.side, units.size())
			units.append(unit)
	units.sort_custom(func(a: Unit, b: Unit) -> bool:
		if a.def.initiative != b.def.initiative:
			return a.def.initiative > b.def.initiative
		# Сравнение Vector2i: сначала сторона, потом порядок в списке.
		return place[a] < place[b])
	return units


## Ближайшие count ходов для шкалы: остаток текущего раунда, потом следующие.
## Каждый элемент: {"unit": Unit, "round": int}. Мёртвые не попадают.
## Будущие раунды считаются по нынешним бойцам: если кто-то погибнет,
## шкала просто пересчитается.
static func preview(battle: Battle, count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for unit in battle.turn_queue:
		if result.size() >= count:
			return result
		if unit.is_alive():
			result.append({"unit": unit, "round": battle.round_number})
	var full_round := round_order(battle)
	if full_round.is_empty():
		return result
	var next_round := battle.round_number + 1
	while result.size() < count:
		for unit in full_round:
			if result.size() >= count:
				break
			result.append({"unit": unit, "round": next_round})
		next_round += 1
	return result


## Убрать погибших из начала очереди; если раунд кончился, начать новый.
static func _skip_dead(battle: Battle) -> void:
	while true:
		while not battle.turn_queue.is_empty() and not battle.turn_queue[0].is_alive():
			battle.turn_queue.pop_front()
		if not battle.turn_queue.is_empty():
			return
		var next := round_order(battle)
		if next.is_empty():
			return  # Живых не осталось: бой окончен, очереди нет.
		battle.round_number += 1
		battle.turn_queue = next
