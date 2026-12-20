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


## Клетки, доступные для перемещения активному бойцу в этот ход.
static func reachable_cells(battle: Battle, unit: Unit) -> Dictionary:
	if battle == null or unit == null or is_finished(battle):
		return {}
	if battle.has_moved or unit != battle.active_unit() or not unit.is_alive():
		return {}
	return Hex.reachable(unit.coord, unit.def.speed, battle.radius, occupied_cells(battle, unit))


## Вражеские бойцы ближнего боя, чья зона контроля (соседний гекс) касается клетки cell.
static func zone_controllers(battle: Battle, unit: Unit, cell: Vector2i) -> Array[Unit]:
	var result: Array[Unit] = []
	var my_group := battle.group_of(unit)
	if my_group == null:
		return result
	for other in battle.all_units():
		if other == unit or not other.is_alive() or not other.def.exerts_zone_of_control():
			continue
		var other_group := battle.group_of(other)
		if other_group == null or other_group.side == my_group.side:
			continue
		if Hex.distance(other.coord, cell) == 1:
			result.append(other)
	result.sort_custom(func(a: Unit, b: Unit) -> bool: return a.id < b.id)
	return result


## Вражеская зона контроля для бойца unit (Vector2i -> true): все клетки поля
## рядом с живыми вражескими бойцами ближнего боя. Для подсветки в UI.
static func enemy_zone_of_control(battle: Battle, unit: Unit) -> Dictionary:
	var zone: Dictionary = {}
	if battle == null or unit == null:
		return zone
	var my_group := battle.group_of(unit)
	if my_group == null:
		return zone
	for other in battle.all_units():
		if not other.is_alive() or not other.def.exerts_zone_of_control():
			continue
		var other_group := battle.group_of(other)
		if other_group == null or other_group.side == my_group.side:
			continue
		for n in Hex.neighbors(other.coord):
			if Hex.in_bounds(n, battle.radius):
				zone[n] = true
	return zone


## Враги, которые проведут атаку по возможности, если unit шагнёт из from в to:
## боец уходит из их зоны контроля (был рядом, а после шага уже нет), и у них
## ещё осталась атака по возможности в этом раунде. already_used: id тех, кто
## уже ударил по ходу этого перемещения (Vector2i не нужен, только id -> true).
static func opportunity_attackers(battle: Battle, unit: Unit, from: Vector2i, to: Vector2i,
		already_used: Dictionary = {}) -> Array[Unit]:
	var result: Array[Unit] = []
	for enemy in zone_controllers(battle, unit, from):
		if Hex.distance(enemy.coord, to) == 1:
			continue
		if enemy.opportunity_attacks_left - int(already_used.get(enemy.id, 0)) <= 0:
			continue
		result.append(enemy)
	return result


## Маршрут бойца до клетки target: из путей не длиннее его скорости выбирается тот,
## что провоцирует меньше атак по возможности, а при равенстве — самый короткий.
## Возвращает клетки пути без стартовой; пустой массив, если клетка недостижима.
static func move_path(battle: Battle, unit: Unit, target: Vector2i) -> Array[Vector2i]:
	var empty: Array[Vector2i] = []
	if battle == null or unit == null or target == unit.coord:
		return empty
	var blocked := occupied_cells(battle, unit)
	if blocked.has(target) or not Hex.in_bounds(target, battle.radius):
		return empty
	var max_steps: int = unit.def.speed
	# Слои по числу шагов: best[cell] = {"cost": провокаций, "prev": клетка, "used": {id: n}}.
	var layers: Array[Dictionary] = [{unit.coord: {"cost": 0, "prev": null, "used": {}}}]
	for step in max_steps:
		var next: Dictionary = {}
		var cur: Dictionary = layers[step]
		var keys := cur.keys()
		keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.x < b.x or (a.x == b.x and a.y < b.y))
		for cell in keys:
			var entry: Dictionary = cur[cell]
			for n in Hex.neighbors(cell):
				if not Hex.in_bounds(n, battle.radius) or blocked.has(n):
					continue
				var hitters := opportunity_attackers(battle, unit, cell, n, entry["used"])
				var cost: int = entry["cost"] + hitters.size()
				if next.has(n) and int(next[n]["cost"]) <= cost:
					continue
				var used: Dictionary = (entry["used"] as Dictionary).duplicate()
				for h in hitters:
					used[h.id] = int(used.get(h.id, 0)) + 1
				next[n] = {"cost": cost, "prev": cell, "used": used}
		layers.append(next)

	var best_step := -1
	var best_cost := 1_000_000
	for step in range(1, layers.size()):
		if layers[step].has(target) and int(layers[step][target]["cost"]) < best_cost:
			best_cost = int(layers[step][target]["cost"])
			best_step = step
	if best_step < 0:
		return empty
	var result: Array[Vector2i] = []
	var cell_at := target
	for step in range(best_step, 0, -1):
		result.append(cell_at)
		cell_at = layers[step][cell_at]["prev"]
	result.reverse()
	return result


## Кто ударит по бойцу при перемещении по маршруту path (для подсказки в UI).
static func preview_opportunity_attackers(battle: Battle, unit: Unit, path: Array[Vector2i]) -> Array[Unit]:
	var result: Array[Unit] = []
	var used: Dictionary = {}
	var from := unit.coord
	for to in path:
		for h in opportunity_attackers(battle, unit, from, to, used):
			used[h.id] = int(used.get(h.id, 0)) + 1
			result.append(h)
		from = to
	return result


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
	var path := move_path(battle, actor, cmd.target)
	var strikes: Array[Dictionary] = []
	battle.has_moved = true
	# Идём по маршруту шаг за шагом: уход из зоны контроля врага провоцирует его удар.
	for to in path:
		for enemy in opportunity_attackers(battle, actor, actor.coord, to):
			enemy.opportunity_attacks_left -= 1
			var damage := _roll_damage(battle, enemy, actor)
			actor.hp = maxi(0, actor.hp - damage)
			strikes.append({"attacker_id": enemy.id, "damage": damage, "killed": not actor.is_alive()})
			if not actor.is_alive():
				break
		if not actor.is_alive():
			break
		actor.coord = to

	var killed := not actor.is_alive()
	if killed:
		# Боец погиб, не успев уйти: его ход окончен.
		_advance_turn(battle)
	return {
		"ok": true,
		"type": "move",
		"unit_id": actor.id,
		"from": from,
		"to": actor.coord,
		"path": path,
		"opportunity_attacks": strikes,
		"killed": killed,
		"finished": is_finished(battle),
		"winner_side": winner_side(battle) if is_finished(battle) else -1,
	}


static func _apply_attack(battle: Battle, actor: Unit, cmd: AttackCommand) -> Dictionary:
	var target := battle.unit_by_id(cmd.target_id)
	var damage := _roll_damage(battle, actor, target)
	target.hp = maxi(0, target.hp - damage)
	var killed := not target.is_alive()
	if killed:
		battle.turn_queue.erase(target.id)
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


static func _roll_damage(battle: Battle, attacker: Unit, defender: Unit) -> int:
	var roll := battle.rng.randi_range(-1, 1)
	return maxi(1, attacker.def.attack + roll - _defense_mitigation(defender))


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
	# Новый раунд: каждый боец снова может провести свои атаки по возможности.
	for unit in alive:
		unit.opportunity_attacks_left = unit.def.opportunity_attacks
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
