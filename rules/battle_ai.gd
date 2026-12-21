class_name BattleAI
extends RefCounted
## Слой 3, правила. Простой ИИ боя: выбирает ту же BattleCommand, что и игрок.


## Возвращает следующую команду для активного бойца или null, если бой завершён.
static func choose_command(battle: Battle) -> BattleCommand:
	if battle == null or BattleRules.is_finished(battle):
		return null
	var actor := battle.active_unit()
	if actor == null:
		return null

	var targets := BattleRules.attackable_targets(battle, actor)
	if not targets.is_empty():
		var target := _pick_weakest(targets)
		return AttackCommand.new(actor.id, target.id)

	if not battle.has_moved:
		var dest := _choose_move_cell(battle, actor)
		if dest != actor.coord:
			return MoveCommand.new(actor.id, dest)

	return WaitCommand.new(actor.id)


static func _pick_weakest(units: Array[Unit]) -> Unit:
	var best := units[0]
	for u in units:
		if u.hp < best.hp or (u.hp == best.hp and u.id < best.id):
			best = u
	return best


## Враги, которых сторона бойца видит прямо сейчас (туман войны: ИИ не видит всё поле).
static func _visible_enemies(battle: Battle, actor: Unit) -> Array[Unit]:
	return Vision.visible_enemies(battle, battle.group_of(actor).side)


## Куда идти: клетки видимых врагов, а если их нет — где врагов видели последний раз.
## Если о врагах ничего не известно, ИИ идёт к центру поля искать их.
static func _goal_cells(battle: Battle, actor: Unit) -> Array[Vector2i]:
	var goals: Array[Vector2i] = []
	for enemy in _visible_enemies(battle, actor):
		goals.append(enemy.coord)
	if goals.is_empty():
		var memory: Dictionary = battle.last_seen.get(battle.group_of(actor).side, {})
		var ids: Array = memory.keys()
		ids.sort()
		for unit_id in ids:
			goals.append(memory[unit_id])
	if goals.is_empty():
		var center := battle.center_cell()
		if Hex.distance(actor.coord, center) > 1:
			goals.append(center)
	return goals


static func _choose_move_cell(battle: Battle, actor: Unit) -> Vector2i:
	var reachable := BattleRules.reachable_cells(battle, actor)
	if reachable.is_empty():
		return actor.coord
	var reachable_cells: Array[Vector2i] = []
	for cell in reachable.keys():
		reachable_cells.append(cell)
	reachable_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x or (a.x == b.x and a.y < b.y)
	)

	# 1. Если можно сразу подойти к видимому врагу и ударить в этом же ходу.
	var best_engage := actor.coord
	var best_engage_hp := 1_000_000
	var best_engage_steps := 1_000_000
	for cell in reachable_cells:
		var steps: int = reachable[cell]
		for enemy in _visible_enemies(battle, actor):
			if Hex.distance(cell, enemy.coord) != 1:
				continue
			if enemy.hp < best_engage_hp or (enemy.hp == best_engage_hp and steps < best_engage_steps):
				best_engage = cell
				best_engage_hp = enemy.hp
				best_engage_steps = steps
	if best_engage != actor.coord:
		return best_engage

	var goals := _goal_cells(battle, actor)
	if goals.is_empty():
		return actor.coord

	# 2. Кратчайший путь к ближайшей цели, идём по нему до предела speed.
	var blocked := BattleRules.blocked_cells(battle, actor)
	var best_path: Array[Vector2i] = []
	for goal in goals:
		var p := Hex.path(actor.coord, goal, battle.cells, blocked, true)
		if p.is_empty():
			continue
		if best_path.is_empty() or p.size() < best_path.size():
			best_path = p

	if not best_path.is_empty():
		var furthest := actor.coord
		for i in range(best_path.size()):
			var step := best_path[i]
			if reachable.has(step):
				furthest = step
			else:
				break
		if furthest != actor.coord:
			return furthest

	# 3. Запасной вариант (если проходы перекрыты): просто приблизиться по прямой дистанции.
	var best_fallback := actor.coord
	var best_dist := _min_distance(actor.coord, goals)
	for cell in reachable_cells:
		var d := _min_distance(cell, goals)
		if d < best_dist:
			best_dist = d
			best_fallback = cell
	return best_fallback


static func _min_distance(cell: Vector2i, goals: Array[Vector2i]) -> int:
	var min_d := 1_000_000
	for goal in goals:
		min_d = mini(min_d, Hex.distance(cell, goal))
	return min_d
