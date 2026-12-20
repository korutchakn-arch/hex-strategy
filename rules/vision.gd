class_name Vision
extends RefCounted
## Слой 3, правила. Туман войны в бою.
##
## Каждая сторона видит только то, что видят её живые бойцы: клетки в радиусе
## UnitDef.vision, до которых прямая линия не перекрыта объектами с
## blocks_sight (деревья, валуны). Правила одинаковые для игрока и для ИИ:
## ИИ не видит всё поле, а действует по своей карте видимости и по памяти
## о том, где последний раз видел врагов (Battle.last_seen).


## Клетки, которые видит один боец (Vector2i -> true), включая его собственную.
static func visible_from(battle: Battle, unit: Unit) -> Dictionary:
	var result: Dictionary = {}
	if unit == null or not unit.is_alive():
		return result
	for c in Hex.cells_in_radius(unit.def.vision, unit.coord):
		if battle.has_cell(c) and has_line_of_sight(battle, unit.coord, c):
			result[c] = true
	return result


## Видно ли клетку to из клетки from: ни одна клетка между ними (не считая
## концов) не закрывает обзор. Само дерево видно, то, что за ним, — нет.
static func has_line_of_sight(battle: Battle, from: Vector2i, to: Vector2i) -> bool:
	var cells := Hex.line(from, to)
	for i in range(1, cells.size() - 1):
		var obj := battle.object_at(cells[i])
		if obj != null and obj.blocks_sight:
			return false
	return true


## Пересчитывает видимость всех сторон, разведанные клетки и память о врагах.
## Вызывается правилами после каждого изменения позиций (BattleRules).
static func update(battle: Battle) -> void:
	var sides: Dictionary = {}
	for group in battle.groups:
		sides[group.side] = true
	for side: int in sides:
		var seen: Dictionary = {}
		for group in battle.groups:
			if group.side != side:
				continue
			for unit in group.alive_units():
				seen.merge(visible_from(battle, unit))
		battle.visible[side] = seen
		var explored: Dictionary = battle.explored.get(side, {})
		explored.merge(seen)
		battle.explored[side] = explored
		_update_memory(battle, side, seen)


static func can_see(battle: Battle, side: int, coord: Vector2i) -> bool:
	var seen: Dictionary = battle.visible.get(side, {})
	return seen.has(coord)


## Живые вражеские бойцы, которых сторона side видит прямо сейчас.
static func visible_enemies(battle: Battle, side: int) -> Array[Unit]:
	var result: Array[Unit] = []
	for unit in battle.all_units():
		if not unit.is_alive():
			continue
		var group := battle.group_of(unit)
		if group != null and group.side != side and can_see(battle, side, unit.coord):
			result.append(unit)
	result.sort_custom(func(a: Unit, b: Unit) -> bool: return a.id < b.id)
	return result


## Видна ли стороне side фигурка этого бойца (свои видны всегда).
static func is_unit_visible_to(battle: Battle, side: int, unit: Unit) -> bool:
	var group := battle.group_of(unit)
	if group != null and group.side == side:
		return true
	return can_see(battle, side, unit.coord)


## Запоминаем, где видели врагов; забываем, если пришли на место, а там пусто.
static func _update_memory(battle: Battle, side: int, seen: Dictionary) -> void:
	var memory: Dictionary = battle.last_seen.get(side, {})
	for unit in battle.all_units():
		var group := battle.group_of(unit)
		if group == null or group.side == side:
			continue
		if not unit.is_alive():
			memory.erase(unit.id)
		elif seen.has(unit.coord):
			memory[unit.id] = unit.coord
	for unit_id: int in memory.keys():
		var coord: Vector2i = memory[unit_id]
		var unit := battle.unit_by_id(unit_id)
		if seen.has(coord) and (unit == null or unit.coord != coord):
			memory.erase(unit_id)
	battle.last_seen[side] = memory
