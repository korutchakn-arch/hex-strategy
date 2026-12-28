class_name FightingSystem
extends RefCounted
## Вход в боевую систему. Остальная игра должна обращаться только сюда:
## start, execute, forecast, reachable, strike_targets (и FightAI за ходом ИИ).
## Как устроены правила внутри, снаружи знать не нужно, поэтому их можно переделать.

enum Arc { FRONT, SIDE, REAR }
const ARC_NAMES := ["спереди", "сбоку", "со спины"]

const M := FightMoves.Maneuver
const T := FightMoves.Technique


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


## С какой стороны от fighter лежит клетка: три клетки спереди, две сбоку, одна сзади.
static func arc_of(fighter: Fighter, cell: Vector2i) -> Arc:
	var diff := absi(direction_to(fighter.coord, cell) - fighter.facing)
	match mini(diff, 6 - diff):
		0, 1: return Arc.FRONT
		2: return Arc.SIDE
		_: return Arc.REAR


## С какой стороны придётся удар. Врага, который начал ход перед лицом, цель видит
## и доворачивается: обежав её за один ход, он бьёт сбоку, а не в спину.
static func strike_arc(attacker: Fighter, target: Fighter, reaction := false) -> Arc:
	var arc := arc_of(target, attacker.coord)
	if arc == Arc.REAR and not reaction and arc_of(target, attacker.turn_start) == Arc.FRONT:
		return Arc.SIDE
	return arc


# --- Что доступно ---

static func move_range(fight: Fight, f: Fighter) -> int:
	if fight.moved:
		return 0
	if f.technique == T.RUSH:
		return FightStats.move(f.def)
	match f.maneuver:
		M.ON_THE_MOVE: return FightStats.move(f.def)
		M.ALL_OUT_ATTACK: return mini(2, FightStats.move(f.def))
		M.REST, M.COUNTER: return 0
		_: return 1


## Клетки, куда активный боец может перейти (Vector2i -> число шагов).
static func reachable(fight: Fight) -> Dictionary:
	var f := fight.active()
	if f == null:
		return {}
	return Hex.reachable(f.coord, move_range(fight, f), fight.cells, fight.obstacles(f))


static func strike_targets(fight: Fight) -> Array[Fighter]:
	var result: Array[Fighter] = []
	var f := fight.active()
	if f == null or fight.struck or not FightMoves.can_strike(f.maneuver):
		return result
	for enemy in fight.enemies_of(f):
		if Hex.distance(f.coord, enemy.coord) == 1:
			result.append(enemy)
	return result


## Проверяет команду. "" — можно, иначе причина для игрока.
static func validate(fight: Fight, cmd: FightCommand) -> String:
	var f := fight.active()
	if f == null or fight.winner() >= 0:
		return "Бой закончен"
	match cmd.kind:
		FightCommand.Kind.MANEUVER:
			if fight.moved or fight.struck:
				return "Манёвр выбирают до первого действия"
			if not FightMoves.MANEUVERS.has(cmd.value):
				return "Нет такого манёвра"
		FightCommand.Kind.TECHNIQUE:
			if fight.moved or fight.struck:
				return "Приём выбирают до первого действия"
			if cmd.value != T.NONE and not FightMoves.TECHNIQUES.has(cmd.value):
				return "Нет такого приёма"
			if not FightMoves.allows_technique(f.maneuver, cmd.value):
				return "Этот приём не сочетается с манёвром"
			if FightMoves.technique_cost(cmd.value, FightStats.BALANCE) > f.stamina:
				return "Не хватает выносливости"
		FightCommand.Kind.MOVE:
			if not reachable(fight).has(cmd.cell):
				return "Сюда не дойти"
		FightCommand.Kind.STRIKE:
			for target in strike_targets(fight):
				if target.id == cmd.value:
					if f.maneuver == M.FEINT and feint_power(f, target) <= 0:
						return "Финт не выйдет: атака врага не ниже твоей"
					return ""
			return "Эту цель сейчас не ударить"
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
		FightCommand.Kind.MANEUVER:
			f.maneuver = cmd.value
			_set_technique(f, T.NONE)
		FightCommand.Kind.TECHNIQUE:
			_set_technique(f, cmd.value)
		FightCommand.Kind.DEFENSE_READY:
			f.defense_ready = cmd.value != 0
		FightCommand.Kind.TURN:
			f.facing = cmd.value
		FightCommand.Kind.MOVE:
			_move(fight, f, cmd.cell, events)
		FightCommand.Kind.STRIKE:
			_strike_command(fight, f, fight.fighters[cmd.value], events)
		FightCommand.Kind.END:
			_end_turn(fight, f, events)
	if fight.winner() >= 0:
		fight.queue.clear()
		events.append({"type": "finish", "winner": fight.winner()})
	elif not f.is_alive():
		_next_turn(fight, f, events)
	return {"error": "", "events": events}


# --- Удар ---

## Насколько финт снизит защиту цели: разница атак. 0 — цель не обмануть.
static func feint_power(attacker: Fighter, target: Fighter) -> int:
	return maxi(0, FightStats.attack(attacker.def) - FightStats.attack(target.def))


static func _clear_feint(target: Fighter) -> void:
	target.feint_penalty = 0
	target.feint_by = -1
	target.feint_turns = 0


## Защита бойца от удара с этой стороны. Со спины и после тотальной атаки её нет,
## сбоку действует половина.
static func defense_against(target: Fighter, arc: Arc, ignore_shield := false, bonus := 0) -> int:
	if arc == Arc.REAR or target.maneuver == M.ALL_OUT_ATTACK:
		return 0
	var b := FightStats.BALANCE
	var value := FightStats.defense(target.def) + bonus - target.feint_penalty \
		- target.hits_taken * b.defense_per_hit_taken
	if not ignore_shield:
		value += FightStats.shield(target.def)
	if target.bracing:
		value += b.all_out_defense_bonus
	value = maxi(0, value)
	@warning_ignore("integer_division")
	return value / 2 if arc == Arc.SIDE else value


## Точный исход удара без изменения состояния: из него берут подсказку, ИИ и сами
## правила. Разница атаки и защиты меняет урон в процентах, затем вычитаются броня
## и стойкость. Удар всегда ранит; уйти от него совсем можно только уворотом.
static func forecast(attacker: Fighter, target: Fighter, reaction := false) -> Dictionary:
	var b := FightStats.BALANCE
	var arc := strike_arc(attacker, target, reaction)
	var raw := FightStats.damage(attacker.def)
	var power := false
	if not reaction:
		match attacker.maneuver:
			M.ON_THE_MOVE: raw = ceili(raw / 2.0)
			M.ALL_OUT_ATTACK: raw += b.all_out_attack_bonus
		if attacker.technique == T.POWER:
			raw += b.power_bonus
			power = true
	var exposed := target.maneuver == M.ALL_OUT_ATTACK
	var ignore_shield := power and FightStats.has_style(attacker.def, FighterDef.Style.BRUTE)
	var result := {
		"attacker": attacker.id, "target": target.id, "arc": arc, "raw": raw,
		"attack": FightStats.attack(attacker.def), "feint": target.feint_penalty,
		"exposed": exposed, "reaction": "", "reaction_cost": 0,
	}
	_wound(result, target, defense_against(target, arc, ignore_shield))

	# Защита за выносливость: раз в раунд, не со спины и не после тотальной атаки.
	if exposed or arc == Arc.REAR or not target.defense_ready or target.defense_used:
		return result
	if FightStats.has_style(target.def, FighterDef.Style.DODGER):
		# Обманутый финтом ловкач уворачивается не туда.
		if target.feint_penalty == 0 and target.spare_stamina() >= b.dodge_cost:
			result.merge({"reaction": "dodge", "reaction_cost": b.dodge_cost,
				"toughness": 0, "damage": 0}, true)
	elif target.spare_stamina() >= b.desperate_cost:
		var helped := result.duplicate()
		_wound(helped, target, defense_against(target, arc, ignore_shield, b.desperate_bonus))
		if helped["damage"] < result["damage"]:
			result = helped
			result["reaction"] = "desperate"
			result["reaction_cost"] = b.desperate_cost
	return result


## Урон по цели с защитой defense: процент, броня, стойкость и нижняя граница.
static func _wound(result: Dictionary, target: Fighter, defense: int) -> void:
	var b := FightStats.BALANCE
	var percent := clampi(100 + (int(result["attack"]) - defense) * b.percent_per_point,
		b.min_percent, b.max_percent)
	var force := roundi(int(result["raw"]) * percent / 100.0)
	var least := maxi(1, ceili(force * b.min_wound_percent / 100.0))
	var armor := FightStats.armor(target.def)
	var toughness := 0
	if not target.stalwart_used and FightStats.has_style(target.def, FighterDef.Style.STALWART):
		toughness = b.stalwart_reduction
	result.merge({"defense": defense, "percent": percent, "force": force, "armor": armor,
		"toughness": toughness, "damage": maxi(least, force - armor - toughness)}, true)


static func _apply_hit(fight: Fight, attacker: Fighter, target: Fighter, events: Array[Dictionary],
		reason := "", reaction := false) -> void:
	attacker.facing = direction_to(attacker.coord, target.coord)
	var hit := forecast(attacker, target, reaction)
	target.stamina -= int(hit["reaction_cost"])
	if hit["reaction"] != "":
		target.defense_used = true
	target.hits_taken += 1
	attacker.idle_turns = 0
	target.idle_turns = 0
	if hit["toughness"] > 0:
		target.stalwart_used = true
	_clear_feint(target)
	target.hp = maxi(0, target.hp - int(hit["damage"]))
	hit["type"] = "hit"
	hit["reason"] = reason
	events.append(hit)
	if not target.is_alive():
		fight.queue.erase(target.id)
		for other in fight.fighters:
			if other.feint_by == target.id:
				_clear_feint(other)
		events.append({"type": "death", "id": target.id})


static func _strike_command(fight: Fight, f: Fighter, target: Fighter, events: Array[Dictionary]) -> void:
	fight.struck = true
	if f.maneuver == M.FEINT:
		f.facing = direction_to(f.coord, target.coord)
		var power := feint_power(f, target)
		if power >= target.feint_penalty:
			target.feint_penalty = power
			target.feint_by = f.id
			target.feint_turns = 2  # до конца следующего хода обманувшего
		events.append({"type": "feint", "id": f.id, "target": target.id, "penalty": power})
		return
	if f.technique in [T.POWER, T.FLURRY]:
		_pay_technique(f)
	_apply_hit(fight, f, target, events)
	if f.technique == T.FLURRY and target.is_alive():
		_apply_hit(fight, f, target, events)


static func _set_technique(f: Fighter, technique: int) -> void:
	f.technique = technique
	f.reserved = FightMoves.technique_cost(technique, FightStats.BALANCE)


static func _pay_technique(f: Fighter) -> void:
	f.stamina -= f.reserved
	f.reserved = 0


# --- Перемещение ---

## Осторожный шаг на 1 клетку сохраняет взгляд и не даёт ударить вдогонку.
static func _is_careful(f: Fighter) -> bool:
	return f.technique != T.RUSH and f.maneuver not in [M.ON_THE_MOVE, M.ALL_OUT_ATTACK]


static func _move(fight: Fight, f: Fighter, to: Vector2i, events: Array[Dictionary]) -> void:
	fight.moved = true
	var path := Hex.path(f.coord, to, fight.cells, fight.obstacles(f))
	var careful := _is_careful(f)
	if f.technique == T.RUSH:
		_pay_technique(f)
	for step in path:
		var from := f.coord
		if not careful:
			f.facing = direction_to(from, step)
			for enemy in fight.enemies_of(f):
				if enemy.pursuit_left <= 0 or enemy.maneuver == M.ALL_OUT_ATTACK:
					continue
				if Hex.distance(enemy.coord, from) != 1 or Hex.distance(enemy.coord, step) == 1:
					continue
				if arc_of(enemy, from) != Arc.FRONT:
					continue
				enemy.pursuit_left -= 1
				_apply_hit(fight, enemy, f, events, "вдогонку", true)
				if not f.is_alive():
					return
		f.coord = step
		events.append({"type": "step", "id": f.id, "from": from, "to": step})
		for enemy in fight.enemies_of(f):
			if enemy.countering and Hex.distance(enemy.coord, step) == 1 \
					and Hex.distance(enemy.coord, from) != 1 and arc_of(enemy, step) == Arc.FRONT:
				enemy.countering = false
				_apply_hit(fight, enemy, f, events, "навстречу", true)
				if not f.is_alive():
					return


# --- Очередь ходов ---

static func _end_turn(fight: Fight, f: Fighter, events: Array[Dictionary]) -> void:
	match f.maneuver:
		M.ALL_OUT_DEFENSE:
			f.bracing = true
		M.COUNTER:
			f.countering = true
		M.REST:
			var before := f.stamina
			f.stamina = mini(FightStats.max_stamina(f.def), before + FightStats.BALANCE.rest_stamina)
			events.append({"type": "stamina", "id": f.id, "amount": f.stamina - before})
	_set_technique(f, T.NONE)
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
	fight.moved = false
	fight.struck = false
	refresh(fight.active())


## Начало своего хода: защита снова полная, прошлый манёвр больше не действует.
static func refresh(f: Fighter) -> void:
	f.turn_start = f.coord
	f.idle_turns += 1
	f.hits_taken = 0
	f.bracing = false
	f.countering = false
	f.maneuver = M.ATTACK
	_set_technique(f, T.NONE)
	f.defense_used = false
	f.stalwart_used = false
	f.pursuit_left = 1
