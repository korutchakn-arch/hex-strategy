class_name FightAI
extends RefCounted
## ИИ боевой системы. Перебирает ходы (клетка, приём, цель, отход), проигрывает
## каждый на копии боя теми же правилами и берёт лучший по оценке положения.

const T := FightMoves.Technique
## Во сколько очков здоровья ИИ ценит единицу брони и прочности щита.
const ARMOR_WORTH := 0.5
const SHIELD_WORTH := 0.4


## Полный ход активного бойца: список команд, последняя всегда END.
static func choose_turn(fight: Fight) -> Array[FightCommand]:
	var best: Array[FightCommand] = [FightCommand.end()]
	var best_score := -INF
	for plan in _plans(fight):
		var sim := fight.copy()
		var me := sim.active()
		var ok := true
		for cmd in plan:
			if sim.active() != me:
				break  # погиб по дороге: дальше команды не нужны
			if FightingSystem.execute(sim, cmd)["error"] != "":
				ok = false
				break
		if not ok:
			continue
		if sim.active() == me:
			var look := FightCommand.turn(_best_facing(sim, me))
			FightingSystem.execute(sim, look)
			plan.append(look)
			FightingSystem.execute(sim, FightCommand.end())
			plan.append(FightCommand.end())
		var score := _score(sim, me)
		if score > best_score + 0.0001:
			best_score = score
			best = plan
	return best


static func _plans(fight: Fight) -> Array:
	var plans := []
	var me := fight.active()
	var cells := FightingSystem.reachable(fight)
	cells[me.coord] = {"steps": 0}
	for spot: Vector2i in cells:
		var walk: Array[FightCommand] = []
		if spot != me.coord:
			walk.append(FightCommand.move(spot))
		plans.append(walk)
		for technique: int in FightMoves.TECHNIQUES:
			if technique == T.RETREAT or not FightMoves.gear_allows(technique, me.def) \
					or (technique == T.THROW and me.throws <= 0) \
					or (technique == T.AIM and spot != me.coord) \
					or FightMoves.cost(technique, FightStats.BALANCE) > me.stamina:
				continue
			if not FightMoves.needs_target(technique):
				if cells[spot]["steps"] < FightStats.BALANCE.run_steps:
					plans.append(_with(walk, FightCommand.act(technique)))
				continue
			if technique == T.CHARGE:
				if spot == me.coord:
					for enemy in FightingSystem.targets(fight, T.CHARGE):
						_add_strike(plans, fight, walk, technique, enemy, FightingSystem.charge_cell(fight, enemy))
				continue
			for enemy in fight.enemies_of(me):
				if FightingSystem.in_range(fight, me, technique, spot, enemy):
					_add_strike(plans, fight, walk, technique, enemy, spot)
	return plans


## Удар, а с перком ещё и удар с отходом на каждую доступную клетку.
static func _add_strike(plans: Array, fight: Fight, walk: Array[FightCommand], technique: int,
		enemy: Fighter, spot: Vector2i) -> void:
	var hit := _with(walk, FightCommand.act(technique, enemy.id))
	plans.append(hit)
	var me := fight.active()
	if not me.def.hit_and_run or technique in FightMoves.HARMLESS \
			or FightStats.gear_for(me.def, technique).ranged:
		return
	var retreat := _with(hit, FightCommand.act(T.RETREAT))
	for cell: Vector2i in FightingSystem.paths_from(fight, me, spot, FightStats.BALANCE.retreat_steps, false):
		plans.append(_with(retreat, FightCommand.move(cell)))


static func _with(plan: Array[FightCommand], cmd: FightCommand) -> Array[FightCommand]:
	var longer := plan.duplicate()
	longer.append(cmd)
	return longer


## Куда смотреть в конце хода: чтобы за спиной никого не было, ближние важнее.
static func _best_facing(fight: Fight, me: Fighter) -> int:
	var best := me.facing
	var best_cost := INF
	for direction in 6:
		var cost := 0.0
		for enemy in fight.enemies_of(me):
			var turn := absi(FightingSystem.direction_to(me.coord, enemy.coord) - direction)
			cost += pow(mini(turn, 6 - turn), 2) / Hex.distance(me.coord, enemy.coord)
		if cost < best_cost - 0.0001:
			best_cost = cost
			best = direction
	return best


static func _worth(f: Fighter) -> float:
	return 15.0 + f.hp + ARMOR_WORTH * f.armor + SHIELD_WORTH * f.shield + 1.2 * f.stamina if f.is_alive() else 0.0


static func _score(fight: Fight, me: Fighter) -> float:
	var score := 0.0
	for f in fight.fighters:
		score += _worth(f) if f.side == me.side else -_worth(f)
	if not me.is_alive() or fight.winner() >= 0:
		return score

	# Чем ответят враги, которые дотянутся до бойца за свой ход.
	var threat := me.copy()
	var nearest := 1000
	var best_next := 0.0
	var mine := FightStats.weapon(me.def)
	# Сколько гексов не хватает до удобной дистанции хотя бы одного врага.
	var misplaced := 1000
	for enemy in fight.enemies_of(me):
		var distance := Hex.distance(me.coord, enemy.coord)
		nearest = mini(nearest, distance)
		var foe := enemy.copy()
		FightingSystem.refresh(foe)
		var theirs := FightStats.weapon(foe.def)
		if distance <= FightStats.move(foe.def) + theirs.far:
			FightingSystem.apply_forecast(threat, FightingSystem.forecast(fight, foe, threat, T.STRIKE,
				distance > theirs.reach + 1 or distance < theirs.good_from - 1))
		# Что даст следующий удар по этому врагу (здесь виден смысл финта).
		if distance <= mine.far + 1:
			best_next = maxf(best_next, _gain(fight, me, foe))
		misplaced = mini(misplaced, maxi(maxi(0, distance - mine.reach), mine.good_from - distance))
		# Крюком полезно держать дистанцию и затаскивать врага в окружение.
		if distance < mine.good_from:
			score -= 2.0
		if fight.surrounded(foe):
			score += 4.0
		if foe.feinted:
			best_next = maxf(best_next, _ally_feint_gain(fight, me, foe))
	# Чем дольше никто не бьёт, тем меньше боец боится ответа.
	var patience := maxi(0, me.idle_turns - 1)
	var caution := 1.0 / (1.0 + patience)
	score -= 0.8 * caution * (_worth(me) - _worth(threat))
	score += 0.6 * best_next
	if me.intercept_ready and nearest > FightStats.reach(me.def) and nearest <= 5:
		score += (0.5 if me.wall else 0.2) * FightStats.damage(me.def) * caution
	return score - 0.6 * misplaced * (1 + patience)


## Сколько потеряет враг от удара бойца, простого или особого.
static func _gain(fight: Fight, striker: Fighter, foe: Fighter) -> float:
	var best := 0.0
	for technique: int in [T.STRIKE, T.GAP, T.CRUSH]:
		if FightMoves.gear_allows(technique, striker.def) \
				and FightMoves.cost(technique, FightStats.BALANCE) <= striker.stamina:
			var hit := FightingSystem.forecast(fight, striker, foe, technique,
				FightingSystem.wrong_distance(striker, foe) and FightStats.weapon(striker.def).ranged)
			best = maxf(best, int(hit["damage"]) + ARMOR_WORTH * int(hit["armor_damage"])
				+ SHIELD_WORTH * int(hit["shield_damage"]) + 1.2 * int(hit["cost"])
				- FightMoves.cost(technique, FightStats.BALANCE))
	return best


## Сколько лишнего потеряет обманутый враг от союзника, который до него дотянется.
static func _ally_feint_gain(fight: Fight, me: Fighter, foe: Fighter) -> float:
	var alert := foe.copy()
	alert.feinted = false
	var best := 0.0
	for ally in fight.fighters:
		if ally != me and ally.side == me.side and ally.is_alive() \
				and Hex.distance(ally.coord, foe.coord) <= FightStats.weapon(ally.def).far + 1:
			best = maxf(best, _gain(fight, ally, foe) - _gain(fight, ally, alert))
	return best
