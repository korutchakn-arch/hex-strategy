class_name FightAI
extends RefCounted
## ИИ боевой системы. Перебирает ходы (манёвр, приём, клетка, цель), проигрывает
## каждый на копии боя теми же правилами и берёт лучший по оценке положения.

const M := FightMoves.Maneuver
const T := FightMoves.Technique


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
	for maneuver: int in FightMoves.MANEUVER_NAMES:
		var techniques := [T.NONE]
		techniques.append_array(FightMoves.TECHNIQUE_NAMES.keys().filter(
			func(t: int) -> bool: return t != T.NONE and FightMoves.allows_technique(maneuver, t)))
		for technique: int in techniques:
			var setup: Array[FightCommand] = [FightCommand.maneuver(maneuver), FightCommand.technique(technique)]
			var sim := fight.copy()
			if FightingSystem.execute(sim, setup[0])["error"] != "" \
					or FightingSystem.execute(sim, setup[1])["error"] != "":
				continue
			var spots: Array = [me.coord]
			spots.append_array(FightingSystem.reachable(sim).keys())
			for spot: Vector2i in spots:
				var walk := setup.duplicate()
				if spot != me.coord:
					walk.append(FightCommand.move(spot))
				if technique == T.NONE:
					plans.append(walk)
				if not FightMoves.can_strike(maneuver):
					continue
				for enemy in fight.enemies_of(me):
					if Hex.distance(spot, enemy.coord) == 1:
						var hit := walk.duplicate()
						hit.append(FightCommand.strike(enemy.id))
						plans.append(hit)
	return plans


## Куда смотреть в конце хода: чтобы враги были спереди, ближние важнее.
static func _best_facing(fight: Fight, me: Fighter) -> int:
	var probe := me.copy()
	var best := me.facing
	var best_cost := INF
	for direction in 6:
		probe.facing = direction
		var cost := 0.0
		for enemy in fight.enemies_of(me):
			cost += FightingSystem.arc_of(probe, enemy.coord) / float(Hex.distance(me.coord, enemy.coord))
		if cost < best_cost - 0.0001:
			best_cost = cost
			best = direction
	return best


static func _score(fight: Fight, me: Fighter) -> float:
	var score := 0.0
	for f in fight.fighters:
		var value := 0.0
		if f.is_alive():
			value = 15.0 + f.hp + f.stamina * 1.2
		score += value if f.side == me.side else -value
	if not me.is_alive() or fight.winner() >= 0:
		return score

	# Чем ответят враги, которые дотянутся до бойца за свой ход.
	var threat := me.copy()
	var nearest := 1000
	var best_next := 0.0
	for enemy in fight.enemies_of(me):
		var distance := Hex.distance(me.coord, enemy.coord)
		nearest = mini(nearest, distance)
		var foe := enemy.copy()
		FightingSystem.refresh(foe)
		if distance > FightStats.move(foe.def) + 1:
			continue
		if distance > 2:
			foe.maneuver = M.ON_THE_MOVE
		var hit := FightingSystem.forecast(foe, threat)
		threat.hp -= int(hit["damage"])
		threat.stamina -= int(hit["defense_cost"])
		threat.guard = maxi(0, threat.guard - int(hit["guard"]))
		threat.block -= int(hit["block"])
		threat.defense_used = threat.defense_used or hit["defense"] != ""
		threat.feint_penalty = 0  # финт работает на один удар
		if foe.feint_penalty > 0:
			best_next = maxf(best_next, _ally_feint_gain(fight, me, foe))
		if distance == 1 and me.waiting:
			continue
		# Что даст следующий удар по этому врагу (здесь виден смысл финта).
		if distance <= 2:
			var next_me := me.copy()
			next_me.maneuver = M.ATTACK
			next_me.technique = T.NONE
			var next_hit := FightingSystem.forecast(next_me, foe)
			best_next = maxf(best_next, int(next_hit["damage"]) + 1.2 * int(next_hit["defense_cost"]))
	# Чем дольше все стоят и ждут, тем меньше боец боится ответа.
	var caution := 1.0 / (1.0 + me.idle_waits)
	score -= caution * (0.8 * (me.hp - threat.hp) + 1.0 * (me.stamina - threat.stamina))
	if threat.hp <= 0:
		score -= 10.0 * caution
	score += 0.6 * best_next
	if me.waiting and nearest > 1 and nearest <= 5:
		score += 0.3 * FightStats.damage(me.def) * caution - 1.5 * me.idle_waits
	return score - 0.6 * nearest * (1 + me.idle_waits)


## Сколько лишнего урона нанесёт по обманутому врагу союзник, который до него дотянется.
static func _ally_feint_gain(fight: Fight, me: Fighter, foe: Fighter) -> float:
	var alert := foe.copy()
	alert.feint_penalty = 0
	var best := 0.0
	for ally in fight.fighters:
		if ally == me or ally.side != me.side or not ally.is_alive() \
				or Hex.distance(ally.coord, foe.coord) > 2:
			continue
		var striker := ally.copy()
		FightingSystem.refresh(striker)
		best = maxf(best, int(FightingSystem.forecast(striker, foe)["damage"])
			- int(FightingSystem.forecast(striker, alert)["damage"]))
	return best
