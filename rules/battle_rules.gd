class_name BattleRules
extends RefCounted
## Слой 3, правила. Очередь ходов, проверка и применение команд боя.
## Не знает о сценах и нодах: только мутирует состояние Battle и возвращает результат.


## Инициализирует ID бойцов и очередь ходов первого раунда.
static func start_battle(battle: Battle) -> void:
	_assign_missing_unit_ids(battle)
	battle.round_number = 1
	battle.has_moved = false
	battle.turn_queue.clear()
	battle.winner_side = -1
	battle.visible.clear()
	battle.explored.clear()
	battle.last_seen.clear()
	Vision.update(battle)
	if is_finished(battle):
		battle.winner_side = winner_side(battle)
		return
	_rebuild_turn_queue(battle)


## Список сторон (side), у которых ещё есть живые бойцы.
static func alive_sides(battle: Battle) -> Array[int]:
	var seen: Dictionary = {}
	for group in battle.groups:
		if not group.is_defeated():
			seen[group.side] = true
	var sides: Array[int] = []
	for side_key in seen.keys():
		sides.append(int(side_key))
	sides.sort()
	return sides


static func is_finished(battle: Battle) -> bool:
	return alive_sides(battle).size() <= 1


static func winner_side(battle: Battle) -> int:
	if battle.winner_side >= 0:
		return battle.winner_side
	var sides := alive_sides(battle)
	if sides.size() == 1:
		return sides[0]
	return -1


## Множество занятых живыми бойцами клеток (Vector2i -> true).
static func occupied_cells(battle: Battle, exclude_unit: Unit = null) -> Dictionary:
	var blocked: Dictionary = {}
	for unit in battle.all_units():
		if unit.is_alive() and unit != exclude_unit:
			blocked[unit.coord] = true
	return blocked


## Клетки, куда нельзя встать или пройти: живые бойцы и непроходимые объекты
## (деревья, валуны). Это то, что передаётся в Hex.reachable и Hex.path.
static func blocked_cells(battle: Battle, exclude_unit: Unit = null) -> Dictionary:
	var blocked := battle.blocking_object_cells()
	blocked.merge(occupied_cells(battle, exclude_unit))
	return blocked


## Клетки, доступные для перемещения активному бойцу в этот ход.
static func reachable_cells(battle: Battle, unit: Unit) -> Dictionary:
	if battle == null or unit == null or is_finished(battle):
		return {}
	if battle.has_moved or unit != battle.active_unit() or not unit.is_alive():
		return {}
	return Hex.reachable(unit.coord, unit.def.speed, battle.cells, blocked_cells(battle, unit))


## Соседние вражеские бойцы, которых может атаковать активный боец.
static func attackable_targets(battle: Battle, unit: Unit) -> Array[Unit]:
	var targets: Array[Unit] = []
	if battle == null or unit == null or is_finished(battle):
		return targets
	if unit != battle.active_unit() or not unit.is_alive():
		return targets
	var my_group := battle.group_of(unit)
	if my_group == null:
		return targets
	for other in battle.all_units():
		if not other.is_alive():
			continue
		var other_group := battle.group_of(other)
		if other_group == null or other_group.side == my_group.side:
			continue
		if Hex.distance(unit.coord, other.coord) == 1:
			targets.append(other)
	targets.sort_custom(func(a: Unit, b: Unit) -> bool: return a.id < b.id)
	return targets


## Диапазон возможного урона (Vector2i(min, max)) для подсказки в UI.
static func preview_damage_range(attacker: Unit, defender: Unit) -> Vector2i:
	var mitigation := _defense_mitigation(defender)
	var min_dmg := maxi(1, attacker.def.attack - 1 - mitigation)
	var max_dmg := maxi(1, attacker.def.attack + 1 - mitigation)
	return Vector2i(min_dmg, max_dmg)


## Проверяет команду без изменения состояния. Возвращает "" если всё ок.
static func validate(battle: Battle, cmd: BattleCommand) -> String:
	if battle == null or cmd == null:
		return "Некорректная команда"
	if is_finished(battle):
		return "Бой уже завершён"
	var actor := battle.active_unit()
	if actor == null or cmd.unit_id != actor.id:
		return "Сейчас ход другого бойца"

	if cmd is MoveCommand:
		if battle.has_moved:
			return "Боец уже перемещался в этот ход"
		var move_cmd := cmd as MoveCommand
		if not reachable_cells(battle, actor).has(move_cmd.target):
			return "Клетка недостижима"
		return ""

	if cmd is AttackCommand:
		var atk_cmd := cmd as AttackCommand
		var target := battle.unit_by_id(atk_cmd.target_id)
		if target == null or not target.is_alive():
			return "Цель не найдена или уже побеждена"
		var actor_group := battle.group_of(actor)
		var target_group := battle.group_of(target)
		if actor_group == null or target_group == null or actor_group.side == target_group.side:
			return "Нельзя атаковать союзника"
		if Hex.distance(actor.coord, target.coord) != 1:
			return "Цель слишком далеко"
		return ""

	if cmd is WaitCommand:
		return ""

	return "Неизвестная команда"


static func can_execute(battle: Battle, cmd: BattleCommand) -> bool:
	return validate(battle, cmd).is_empty()


## Проверяет и применяет команду к состоянию Battle.
static func execute(battle: Battle, cmd: BattleCommand) -> Dictionary:
	var err := validate(battle, cmd)
	if not err.is_empty():
		return {"ok": false, "error": err}

	var actor := battle.active_unit()
	if cmd is MoveCommand:
		return _apply_move(battle, actor, cmd as MoveCommand)
	if cmd is AttackCommand:
		return _apply_attack(battle, actor, cmd as AttackCommand)
	return _apply_wait(battle, actor)


static func _apply_move(battle: Battle, actor: Unit, cmd: MoveCommand) -> Dictionary:
	var from := actor.coord
	actor.coord = cmd.target
	battle.has_moved = true
	Vision.update(battle)
	return {
		"ok": true,
		"type": "move",
		"unit_id": actor.id,
		"from": from,
		"to": cmd.target,
		"finished": false,
		"winner_side": -1,
	}


static func _apply_attack(battle: Battle, actor: Unit, cmd: AttackCommand) -> Dictionary:
	var target := battle.unit_by_id(cmd.target_id)
	var roll := battle.rng.randi_range(-1, 1)
	var damage := maxi(1, actor.def.attack + roll - _defense_mitigation(target))
	target.hp = maxi(0, target.hp - damage)
	var killed := not target.is_alive()
	if killed:
		battle.turn_queue.erase(target.id)
		Vision.update(battle)
	_advance_turn(battle)
	return {
		"ok": true,
		"type": "attack",
		"unit_id": actor.id,
		"target_id": target.id,
		"damage": damage,
		"killed": killed,
		"finished": is_finished(battle),
		"winner_side": winner_side(battle),
	}


static func _apply_wait(battle: Battle, actor: Unit) -> Dictionary:
	_advance_turn(battle)
	return {
		"ok": true,
		"type": "wait",
		"unit_id": actor.id,
		"finished": is_finished(battle),
		"winner_side": winner_side(battle),
	}


static func _defense_mitigation(defender: Unit) -> int:
	return int(floor(float(maxi(0, defender.def.defense)) * 0.5))


static func _assign_missing_unit_ids(battle: Battle) -> void:
	var next_id := 0
	for unit in battle.all_units():
		if unit.id >= next_id:
			next_id = unit.id + 1
	for unit in battle.all_units():
		if unit.id < 0:
			unit.id = next_id
			next_id += 1


static func _rebuild_turn_queue(battle: Battle) -> void:
	var alive: Array[Unit] = []
	for unit in battle.all_units():
		if unit.is_alive():
			alive.append(unit)
	alive.sort_custom(func(a: Unit, b: Unit) -> bool:
		if a.def.initiative != b.def.initiative:
			return a.def.initiative > b.def.initiative
		var side_a := battle.group_of(a).side
		var side_b := battle.group_of(b).side
		if side_a != side_b:
			return side_a < side_b
		return a.id < b.id
	)
	battle.turn_queue.clear()
	for unit in alive:
		battle.turn_queue.append(unit.id)


static func _advance_turn(battle: Battle) -> void:
	if not battle.turn_queue.is_empty():
		battle.turn_queue.pop_front()
	while not battle.turn_queue.is_empty():
		var head := battle.unit_by_id(battle.turn_queue[0])
		if head != null and head.is_alive():
			break
		battle.turn_queue.pop_front()

	if is_finished(battle):
		battle.turn_queue.clear()
		battle.winner_side = winner_side(battle)
		battle.has_moved = false
		return

	if battle.turn_queue.is_empty():
		battle.round_number += 1
		_rebuild_turn_queue(battle)
	battle.has_moved = false
