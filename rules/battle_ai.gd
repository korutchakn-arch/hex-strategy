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


static func _alive_enemies(battle: Battle, actor: Unit) -> Array[Unit]:
	var my_side := battle.group_of(actor).side
	var enemies: Array[Unit] = []
	for u in battle.all_units():
		if u.is_alive() and battle.group_of(u).side != my_side:
			enemies.append(u)
	enemies.sort_custom(func(a: Unit, b: Unit) -> bool: return a.id < b.id)
	return enemies


static func _choose_move_cell(battle: Battle, actor: Unit) -> Vector2i:
	var reachable := BattleRules.reachable_cells(battle, actor)
	if reachable.is_empty():
		return actor.coord
	var enemies := _alive_enemies(battle, actor)
	if enemies.is_empty():
		return actor.coord

	# 1. Если можно сразу подойти на соседнюю клетку и ударить в этом же ходу.
	var best_engage := actor.coord
	var best_engage_hp := 1_000_000
	var best_engage_steps := 1_000_000
	var reachable_cells: Array[Vector2i] = []
	for cell in reachable.keys():
		reachable_cells.append(cell)
	reachable_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x or (a.x == b.x and a.y < b.y)
	)
	for cell in reachable_cells:
		var steps: int = reachable[cell]
		for enemy in enemies:
			if Hex.distance(cell, enemy.coord) != 1:
				continue
			if enemy.hp < best_engage_hp or (enemy.hp == best_engage_hp and steps < best_engage_steps):
				best_engage = cell
				best_engage_hp = enemy.hp
				best_engage_steps = steps
	if best_engage != actor.coord:
		return best_engage

	# 2. Иначе ищем кратчайший путь к ближайшему врагу и идём по нему до предела speed.
	var blocked := BattleRules.occupied_cells(battle, actor)
	var best_path: Array[Vector2i] = []
	var best_enemy_hp := 1_000_000
	for enemy in enemies:
		var p := Hex.path(actor.coord, enemy.coord, battle.radius, blocked, true)
		if p.is_empty():
			continue
		if best_path.is_empty() or p.size() < best_path.size() or (
				p.size() == best_path.size() and enemy.hp < best_enemy_hp):
			best_path = p
			best_enemy_hp = enemy.hp

	if not best_path.is_empty():
		var furthest := actor.coord
		for i in range(best_path.size() - 1):
			var step := best_path[i]
			if reachable.has(step):
				furthest = step
			else:
				break
		if furthest != actor.coord:
			return furthest

	# 3. Запасной вариант (если проходы перекрыты): просто приблизиться по прямой дистанции.
	var best_fallback := actor.coord
	var best_dist := _min_enemy_distance(actor.coord, enemies)
	for cell in reachable_cells:
		var d := _min_enemy_distance(cell, enemies)
		if d < best_dist:
			best_dist = d
			best_fallback = cell
	return best_fallback


static func _min_enemy_distance(cell: Vector2i, enemies: Array[Unit]) -> int:
	var min_d := 1_000_000
	for enemy in enemies:
		min_d = mini(min_d, Hex.distance(cell, enemy.coord))
	return min_d
