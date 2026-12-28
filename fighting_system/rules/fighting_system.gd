class_name FightingSystem
extends RefCounted
## Вход в боевую систему. Остальная игра должна обращаться только сюда:
## start, execute, validate, forecast, reachable, route, targets (и FightAI за ходом ИИ).
## Как устроены правила внутри, снаружи знать не нужно, поэтому их можно переделать.

const T := FightMoves.Technique

const NOWHERE := Vector2i(999, 999)


static func start(fight: Fight) -> void:
	fight.round_number = 1
	_fill_queue(fight)
	_begin_turn(fight)


# --- Направление взгляда ---

## Направление (индекс в Hex.DIRECTIONS), ближайшее к пути from -> to.
static func direction_to(from: Vector2i, to: Vector2i) -> int:
	var want := Hex.to_pixel(to - from, 1.0).normalized()
	var best := 0
	var best_dot := -INF
	for i in 6:
		var dot := Hex.to_pixel(Hex.DIRECTIONS[i], 1.0).normalized().dot(want)
		if dot > best_dot + 0.0001:
			best_dot = dot
			best = i
	return best


## Лежит ли клетка за спиной бойца (одна клетка из шести).
static func is_behind(fighter: Fighter, cell: Vector2i) -> bool:
	return absi(direction_to(fighter.coord, cell) - fighter.facing) == 3


## Придётся ли удар в спину. Враг, который начал ход не за спиной, за спину за один
## ход не забежит: цель его видит и доворачивается.
static func strikes_from_behind(attacker: Fighter, target: Fighter) -> bool:
	return is_behind(target, attacker.coord) and is_behind(target, attacker.turn_start)


# --- Что доступно ---

static func move_range(fight: Fight, f: Fighter) -> int:
	if fight.acted >= 0:
		return fight.retreat_left
	return FightStats.move(f.def) - fight.move_spent


## Клетки, куда активный боец может перейти. На каждую — путь: {"cost": очки хода,
## "steps": число клеток, "from": предыдущая клетка}.
static func reachable(fight: Fight) -> Dictionary:
	var f := fight.active()
	return {} if f == null else paths_from(fight, f, f.coord, move_range(fight, f), fight.acted < 0)


## Все самые дешёвые пути длиной до points очков. Шаг стоит 1, а из клетки рядом
## с врагом (zones) дороже: пробежать мимо врага трудно. Удара вдогонку нет.
static func paths_from(fight: Fight, f: Fighter, start: Vector2i, points: int, zones := true) -> Dictionary:
	var obstacles := fight.obstacles(f)
	var near_enemy := {}
	if zones:
		for enemy in fight.enemies_of(f):
			for cell in Hex.neighbors(enemy.coord):
				near_enemy[cell] = true
	var found := {start: {"cost": 0, "steps": 0, "from": start}}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_front()
		var here: Dictionary = found[cell]
		var cost: int = here["cost"] + 1
		if near_enemy.has(cell):
			cost += FightStats.BALANCE.zone_step_cost
		if cost > points:
			continue
		for next in Hex.neighbors(cell):
			if not fight.cells.has(next) or obstacles.has(next):
				continue
			var steps: int = here["steps"] + 1
			if found.has(next) and (found[next]["cost"] < cost
					or (found[next]["cost"] == cost and found[next]["steps"] <= steps)):
				continue
			found[next] = {"cost": cost, "steps": steps, "from": cell}
			frontier.append(next)
	found.erase(start)
	return found


## Точный путь активного бойца до клетки, без его собственной клетки.
static func route(fight: Fight, to: Vector2i) -> Array[Vector2i]:
	var cells := reachable(fight)
	var path: Array[Vector2i] = []
	while cells.has(to):
		path.push_front(to)
		to = cells[to]["from"]
	return path


## Клетка рядом с целью, куда боец сам прибежит в натиске. NOWHERE — не добежать.
static func charge_cell(fight: Fight, target: Fighter) -> Vector2i:
	var f := fight.active()
	if fight.steps > 0:
		return NOWHERE
	var cells := reachable(fight)
	var best := NOWHERE
	for cell: Vector2i in cells:
		if Hex.distance(cell, target.coord) == 1 and (best == NOWHERE or cells[cell]["steps"] < cells[best]["steps"]):
			best = cell
	# Ближе бежать незачем: на 1 клетку подходят и так.
	if best == NOWHERE or Hex.distance(f.coord, target.coord) == 1 \
			or cells[best]["steps"] < 2 or cells[best]["steps"] > FightStats.BALANCE.charge_steps:
		return NOWHERE
	return best


## Враги, на которых можно применить приём прямо сейчас.
static func targets(fight: Fight, technique: int) -> Array[Fighter]:
	var result: Array[Fighter] = []
	var f := fight.active()
	if f == null or fight.acted >= 0 or not FightMoves.needs_target(technique):
		return result
	for enemy in fight.enemies_of(f):
		var fits := Hex.distance(f.coord, enemy.coord) == 1
		if technique == T.CHARGE:
			fits = charge_cell(fight, enemy) != NOWHERE
		if fits:
			result.append(enemy)
	return result


## Можно ли нажать приём, не глядя на цель. "" — можно, иначе причина для игрока.
static func validate_technique(fight: Fight, technique: int) -> String:
	var f := fight.active()
	if f == null or fight.winner() >= 0:
		return "Бой закончен"
	if not FightMoves.TECHNIQUES.has(technique):
		return "Нет такого приёма"
	if technique == T.RETREAT:
		if not f.def.hit_and_run:
			return "Нужен перк"
		if fight.acted not in [T.STRIKE, T.CHARGE, T.FLURRY, T.ALL_OUT] or fight.retreat_left > 0 \
				or fight.retreated:
			return "Отойти можно один раз и только после удара"
	elif fight.acted >= 0:
		return "За ход можно один приём"
	if technique in [T.TOTAL_DEFENSE, T.COUNTER, T.REST] and fight.steps >= FightStats.BALANCE.run_steps:
		return "После разбега не выйдет"
	if technique == T.CHARGE and fight.steps > 0:
		return "Натиск начинают с места"
	if FightMoves.cost(technique, FightStats.BALANCE) > f.stamina:
		return "Не хватает выносливости"
	return ""


## Проверяет команду. "" — можно, иначе причина для игрока.
static func validate(fight: Fight, cmd: FightCommand) -> String:
	if fight.active() == null or fight.winner() >= 0:
		return "Бой закончен"
	match cmd.kind:
		FightCommand.Kind.MOVE:
			if not reachable(fight).has(cmd.cell):
				return "Сюда не дойти"
		FightCommand.Kind.ACT:
			var error := validate_technique(fight, cmd.value)
			if error != "" or not FightMoves.needs_target(cmd.value):
				return error
			for target in targets(fight, cmd.value):
				if target.id == cmd.target:
					return ""
			return "Эту цель сейчас не достать"
		FightCommand.Kind.TURN:
			if cmd.value < 0 or cmd.value > 5:
				return "Нет такого направления"
	return ""


## Применяет команду. Возвращает {"error": String, "events": Array[Dictionary]};
## события идут по порядку: step, hit, feint, stamina, death, turn, finish.
static func execute(fight: Fight, cmd: FightCommand) -> Dictionary:
	var error := validate(fight, cmd)
	var events: Array[Dictionary] = []
	if error != "":
		return {"error": error, "events": events}
	var f := fight.active()
	match cmd.kind:
		FightCommand.Kind.MOVE:
			_move(fight, f, cmd.cell, events)
		FightCommand.Kind.ACT:
			_act(fight, f, cmd, events)
		FightCommand.Kind.DEFENSE_READY:
			f.defense_ready = cmd.value != 0
		FightCommand.Kind.TURN:
			f.facing = cmd.value
		FightCommand.Kind.END:
			_end_turn(fight, f, events)
	if fight.winner() >= 0:
		fight.queue.clear()
		events.append({"type": "finish", "winner": fight.winner()})
	elif not f.is_alive():
		_next_turn(fight, f, events)
	return {"error": "", "events": events}


# --- Удар ---

## Точный исход удара без изменения состояния: из него берут подсказку, ИИ и сами
## правила. Четыре шага сверху вниз: право на защиту, активная защита, скользящий
## удар, броня и здоровье. follow_up — второй удар града.
static func forecast(fight: Fight, attacker: Fighter, target: Fighter, technique: int = T.STRIKE,
		disadvantage := false, follow_up := false) -> Dictionary:
	var b := FightStats.BALANCE
	var raw := FightStats.damage(attacker.def)
	var force := raw
	if technique == T.ALL_OUT:
		force = _percent(force, b.all_out_percent)
	if disadvantage or follow_up:
		force = _percent(force, b.disadvantage_percent)
	var result := {
		"attacker": attacker.id, "target": target.id, "raw": raw,
		"disadvantage": disadvantage or follow_up, "all_out": technique == T.ALL_OUT,
		"open": "", "defense": "", "cost": 0, "absorbed": 0, "glance": false,
		"armor_damage": 0, "damage": 0,
	}

	# 1. Есть ли право на защиту.
	if strikes_from_behind(attacker, target):
		result["open"] = "behind"
	elif target.feinted:
		result["open"] = "feinted"
	elif target.exposed:
		result["open"] = "exposed"
	elif follow_up and not target.total_defense:
		result["open"] = "follow_up"

	# 2. Активная защита за выносливость.
	var surrounded := fight.surrounded(target)
	if result["open"] == "" and target.defense_ready and target.charges_left() > 0:
		var dodge_cost := FightStats.dodge_cost(target.dodges_used)
		if FightStats.can_dodge(target.def) and not surrounded and target.stamina >= dodge_cost:
			result["defense"] = "dodge"
			result["cost"] = dodge_cost
			result["force"] = 0
			return result
		var by_shield := target.shield > 0
		var cost := b.block_cost if by_shield else b.parry_cost
		if target.stamina >= cost and (by_shield or FightStats.weapon(target.def) != null):
			var absorb := b.block_absorb if by_shield else b.parry_absorb
			if target.total_defense:
				absorb += b.total_defense_absorb
			# Хотя бы 1 проходит всегда: удар не бывает безнадёжным.
			result["absorbed"] = mini(absorb, force - 1)
			if result["absorbed"] > 0:
				result["defense"] = "block" if by_shield else "parry"
				result["cost"] = cost
				force -= result["absorbed"]

	# 3. Скользящий удар: лёгкий боец не подставляется под одиночный удар целиком.
	if result["open"] == "" and technique != T.FLURRY and not surrounded \
			and FightStats.is_light(target.def):
		result["glance"] = true
		force = _percent(force, b.glance_percent)

	# 4. Сперва броня, остаток в здоровье.
	var breaking := FightStats.armor_break(attacker.def) if target.armor > 0 else 0
	result["force"] = force
	result["armor_damage"] = mini(target.armor, force + breaking)
	result["damage"] = force - mini(force, maxi(0, target.armor - breaking))
	return result


static func _percent(value: int, percent: int) -> int:
	return maxi(1, roundi(value * percent / 100.0))


## Изменяет цель по прогнозу. ИИ зовёт то же самое для своих прикидок.
static func apply_forecast(target: Fighter, hit: Dictionary) -> void:
	target.stamina -= int(hit["cost"])
	if hit["defense"] == "dodge":
		target.dodges_used += 1
	if hit["defense"] != "" or hit["open"] == "feinted":
		target.charges_used += 1
	target.armor -= int(hit["armor_damage"])
	target.hp = maxi(0, target.hp - int(hit["damage"]))
	_clear_feint(target)


static func _apply_hit(fight: Fight, attacker: Fighter, target: Fighter, hit: Dictionary,
		events: Array[Dictionary], reason := "") -> void:
	attacker.facing = direction_to(attacker.coord, target.coord)
	attacker.idle_turns = 0
	target.idle_turns = 0
	apply_forecast(target, hit)
	hit["type"] = "hit"
	hit["reason"] = reason
	events.append(hit)
	if not target.is_alive():
		fight.queue.erase(target.id)
		for other in fight.fighters:
			if other.feint_by == target.id:
				_clear_feint(other)
		events.append({"type": "death", "id": target.id})


static func _clear_feint(target: Fighter) -> void:
	target.feinted = false
	target.feint_by = -1
	target.feint_turns = 0


# --- Приёмы ---

static func _act(fight: Fight, f: Fighter, cmd: FightCommand, events: Array[Dictionary]) -> void:
	var b := FightStats.BALANCE
	f.stamina -= FightMoves.cost(cmd.value, b)
	if cmd.value == T.RETREAT:
		fight.retreat_left = b.retreat_steps
		fight.retreated = true
		return
	var target: Fighter = fight.fighters[cmd.target] if cmd.target >= 0 else null
	if cmd.value == T.CHARGE:
		_move(fight, f, charge_cell(fight, target), events)
		if not f.is_alive():
			return
	fight.acted = cmd.value
	match cmd.value:
		T.TOTAL_DEFENSE:
			f.total_defense = true
		T.COUNTER:
			f.intercept_ready = true
		T.REST:
			var before := f.stamina
			f.stamina = mini(FightStats.max_stamina(f.def), before + b.rest_stamina)
			events.append({"type": "stamina", "id": f.id, "amount": f.stamina - before})
		T.FEINT:
			f.facing = direction_to(f.coord, target.coord)
			target.feinted = true
			target.feint_by = f.id
			target.feint_turns = 2  # до конца следующего хода обманувшего
			events.append({"type": "feint", "id": f.id, "target": target.id})
		_:
			f.exposed = cmd.value == T.ALL_OUT
			var running := fight.steps >= b.run_steps and cmd.value != T.CHARGE
			_apply_hit(fight, f, target, forecast(fight, f, target, cmd.value, running), events)
			if cmd.value == T.FLURRY and target.is_alive():
				_apply_hit(fight, f, target, forecast(fight, f, target, cmd.value, running, true), events)


# --- Перемещение ---

static func _move(fight: Fight, f: Fighter, to: Vector2i, events: Array[Dictionary]) -> void:
	# Путь берём до траты очков: от них зависит, что достижимо.
	var path := route(fight, to)
	if fight.acted < 0:
		fight.move_spent += int(reachable(fight)[to]["cost"])
	for step in path:
		var from := f.coord
		f.facing = direction_to(from, step)
		f.coord = step
		if fight.acted >= 0:
			fight.retreat_left -= 1
		else:
			fight.steps += 1
		events.append({"type": "step", "id": f.id, "from": from, "to": step})
		for enemy in fight.enemies_of(f):
			if enemy.intercept_ready and Hex.distance(enemy.coord, step) == 1 \
					and Hex.distance(enemy.coord, from) != 1 and not is_behind(enemy, step):
				enemy.intercept_ready = false
				_apply_hit(fight, enemy, f, forecast(fight, enemy, f), events, "навстречу")
				if not f.is_alive():
					return


# --- Очередь ходов ---

static func _end_turn(fight: Fight, f: Fighter, events: Array[Dictionary]) -> void:
	for other in fight.fighters:
		if other.feint_by == f.id:
			other.feint_turns -= 1
			if other.feint_turns <= 0:
				_clear_feint(other)
	_next_turn(fight, f, events)


static func _next_turn(fight: Fight, ended: Fighter, events: Array[Dictionary]) -> void:
	# Погибшего в свой ход из очереди уже убрал _apply_hit.
	if not fight.queue.is_empty() and fight.queue[0] == ended.id:
		fight.queue.pop_front()
	if fight.queue.is_empty():
		fight.round_number += 1
		_fill_queue(fight)
	_begin_turn(fight)
	events.append({"type": "turn", "id": fight.active().id})


static func _fill_queue(fight: Fight) -> void:
	var alive := fight.fighters.filter(func(f: Fighter) -> bool: return f.is_alive())
	alive.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		var ia := FightStats.initiative(a.def)
		var ib := FightStats.initiative(b.def)
		return ia > ib if ia != ib else a.id < b.id)
	fight.queue.clear()
	for f: Fighter in alive:
		fight.queue.append(f.id)


static func _begin_turn(fight: Fight) -> void:
	fight.steps = 0
	fight.move_spent = 0
	fight.acted = -1
	fight.retreat_left = 0
	fight.retreated = false
	refresh(fight.active())


## Начало своего хода: часть выносливости вернулась, увороты и защита снова доступны.
static func refresh(f: Fighter) -> void:
	f.turn_start = f.coord
	f.idle_turns += 1
	f.stamina = mini(FightStats.max_stamina(f.def), f.stamina + FightStats.regen(f.def))
	f.charges_used = 0
	f.dodges_used = 0
	f.total_defense = false
	f.intercept_ready = false
	f.exposed = false
