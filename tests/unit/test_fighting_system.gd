extends GutTest
## Тесты модуля fighting_system: атрибуты, вес, движение, расчёт удара, приёмы, ИИ.

const T := FightMoves.Technique
const DODGER := preload("res://fighting_system/data/fighters/dodger.tres")
const BRUTE := preload("res://fighting_system/data/fighters/brute.tres")
const ARCHER := preload("res://fighting_system/data/fighters/archer.tres")
const STALWART := preload("res://fighting_system/data/fighters/stalwart.tres")

var b: FightBalance = FightStats.BALANCE


func _gear(props: Dictionary) -> FightGear:
	var g := FightGear.new()
	for key: String in props:
		g.set(key, props[key])
	return g


## Тяжёлый боец (20 кг) с оружием на 20 урона, без брони и щита.
func _def(props := {}, gear: Array[FightGear] = []) -> FighterDef:
	var d := FighterDef.new()
	if gear.is_empty():
		gear = [_gear({"damage": 20, "heavy": true, "weight": 20.0})]
	d.gear = gear
	for key: String in props:
		d.set(key, props[key])
	return d


func _light(props := {}) -> FighterDef:
	return _def(props, [_gear({"damage": 20, "heavy": true})])


## Первый ходит, второй стоит на distance клеток и смотрит на него.
func _duel(first: FighterDef, second: FighterDef, distance := 1) -> Fight:
	var fight := Fight.new()
	for cell in Hex.cells_in_radius(6):
		fight.cells[cell] = true
	fight.add(Fighter.new(first, 0, Vector2i.ZERO, 0))
	fight.add(Fighter.new(second, 1, Vector2i(distance, 0), 3))
	FightingSystem.start(fight)
	while fight.active().id != 0:
		_do(fight, FightCommand.end())
	return fight


func _add(fight: Fight, d: FighterDef, side: int, at: Vector2i, look := 0) -> Fighter:
	fight.add(Fighter.new(d, side, at, look))
	fight.queue.append(fight.fighters.size() - 1)
	return fight.fighters[-1]


func _do(fight: Fight, cmd: FightCommand) -> Array[Dictionary]:
	var result := FightingSystem.execute(fight, cmd)
	assert_eq(result["error"], "")
	return result["events"]


func _hits(events: Array[Dictionary]) -> Array[Dictionary]:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == "hit")


func _hit(fight: Fight, technique: int = T.STRIKE) -> Dictionary:
	return _hits(_do(fight, FightCommand.act(technique, 1)))[0]


# --- Атрибуты и вес ---

func test_each_attribute_gives_its_own_numbers() -> void:
	var base := _light()
	var strong := _light({"strength": 14})
	assert_eq(FightStats.damage(strong), FightStats.damage(base) + 4)
	assert_eq(FightStats.armor_break(strong), 4 * b.break_per_strength)
	var quick := _light({"agility": 14})
	assert_gt(FightStats.initiative(quick), FightStats.initiative(base))
	assert_gt(FightStats.defense_charges(quick), FightStats.defense_charges(base))
	assert_eq(FightStats.damage(quick), FightStats.damage(base), "тяжёлое оружие не от прудкости")
	quick.gear = [_gear({"damage": 20})]
	assert_eq(FightStats.damage(quick), 24, "лёгкое оружие от прудкости")
	var tough := _light({"constitution": 15})
	assert_gt(FightStats.max_hp(tough), FightStats.max_hp(base))
	assert_gt(FightStats.max_stamina(tough), FightStats.max_stamina(base))
	assert_gt(FightStats.regen(tough), FightStats.regen(base))


func test_weight_limit_splits_light_and_heavy() -> void:
	var at_limit := _def({"agility": 16}, [_gear({"damage": 5, "weight": b.light_limit_kg})])
	var over := _def({"agility": 16}, [_gear({"damage": 5, "weight": b.light_limit_kg + 0.5})])
	assert_true(FightStats.can_dodge(at_limit))
	assert_false(FightStats.can_dodge(over))
	assert_eq(FightStats.move(at_limit), b.light_move + 1)
	assert_eq(FightStats.move(over), b.heavy_move)
	assert_eq(FightStats.defense_charges(over), b.defense_charges)


func test_strength_softens_weight_penalty() -> void:
	var gear: Array[FightGear] = [_gear({"damage": 5, "weight": 27.0})]
	assert_gt(FightStats.weight_penalty(_def({}, gear)), FightStats.weight_penalty(_def({"strength": 14}, gear)))


# --- Движение ---

func test_leaving_enemy_zone_costs_more_and_is_not_punished() -> void:
	var fight := _duel(_def(), _def())
	var away := Vector2i(-1, 0)
	assert_eq(FightingSystem.reachable(fight)[away]["cost"], 1 + b.zone_step_cost)
	assert_eq(_hits(_do(fight, FightCommand.move(away))).size(), 0)
	assert_eq(FightingSystem.move_range(fight, fight.active()), b.heavy_move - 1 - b.zone_step_cost)


func test_shieldbearer_holds_fast_enemy_off_the_archer() -> void:
	# Ловкач упёрся в щитовика, за тем в двух клетках стоит стрелок.
	var fight := _duel(DODGER, STALWART)
	var archer := _add(fight, _light(), 1, Vector2i(3, 0), 3)
	for cell: Vector2i in FightingSystem.reachable(fight):
		assert_gt(Hex.distance(cell, archer.coord), 1)


func test_run_gives_disadvantage_but_one_step_does_not() -> void:
	for run: int in [1, 2]:
		var fight := _duel(_def(), _def(), run + 1)
		fight.fighters[1].defense_ready = false
		_do(fight, FightCommand.move(Vector2i(run, 0)))
		assert_eq(_hit(fight)["damage"], 20 if run == 1 else 20 * b.disadvantage_percent / 100)


func test_charge_runs_and_strikes_in_full() -> void:
	var fight := _duel(_def(), _def(), 4)
	fight.fighters[1].defense_ready = false
	var before := fight.fighters[0].stamina
	assert_eq(_hit(fight, T.CHARGE)["damage"], 20)
	assert_eq(Hex.distance(fight.fighters[0].coord, fight.fighters[1].coord), 1)
	assert_eq(fight.fighters[0].stamina, before - b.charge_cost)
	assert_true(FightingSystem.targets(_duel(_def(), _def(), 2), T.CHARGE).is_empty(), "один шаг не разбег")
	assert_true(FightingSystem.targets(_duel(_def(), _def(), 6), T.CHARGE).is_empty(), "далеко")


func test_only_perk_lets_leave_after_strike() -> void:
	var fight := _duel(_light(), _def())
	_hit(fight)
	assert_true(FightingSystem.reachable(fight).is_empty())
	assert_ne(FightingSystem.validate(fight, FightCommand.act(T.RETREAT)), "")
	fight = _duel(_light({"hit_and_run": true}), _def())
	assert_ne(FightingSystem.validate(fight, FightCommand.act(T.RETREAT)), "", "сначала удар")
	_hit(fight)
	_do(fight, FightCommand.act(T.RETREAT))
	_do(fight, FightCommand.move(Vector2i(-b.retreat_steps, 0)))
	assert_ne(FightingSystem.validate(fight, FightCommand.act(T.RETREAT)), "", "только раз")


# --- Четыре шага удара ---

func test_no_active_defense_when_open() -> void:
	for reason: String in ["behind", "feinted", "exposed"]:
		var fight := _duel(_def(), _def())
		var target := fight.fighters[1]
		match reason:
			"behind": target.facing = 0
			"feinted": target.feinted = true
			"exposed": target.exposed = true
		var hit := _hit(fight)
		assert_eq(hit["open"], reason)
		assert_eq(hit["defense"], "")
		assert_eq(hit["damage"], 20)
	var tired := _duel(_def(), _def())
	tired.fighters[1].stamina = 0
	assert_eq(_hit(tired)["defense"], "")


func test_running_around_is_not_a_strike_from_behind() -> void:
	var fight := _duel(_def(), _def())
	var me := fight.fighters[0]
	fight.fighters[1].facing = 0
	assert_true(FightingSystem.strikes_from_behind(me, fight.fighters[1]))
	me.turn_start = Vector2i(2, 0)
	assert_false(FightingSystem.strikes_from_behind(me, fight.fighters[1]))


func test_dodge_costs_grow_within_round_and_reset() -> void:
	var fight := _duel(_def(), _light({"agility": 16, "constitution": 14}))
	var target := fight.fighters[1]
	var before := target.stamina
	var spent := 0
	for cost: int in b.dodge_costs:
		var hit := FightingSystem.forecast(fight, fight.fighters[0], target)
		assert_eq(hit["defense"], "dodge")
		assert_eq(hit["cost"], cost)
		assert_eq(hit["damage"], 0)
		FightingSystem.apply_forecast(target, hit)
		spent += cost
	assert_eq(target.stamina, before - spent)
	assert_eq(FightingSystem.forecast(fight, fight.fighters[0], target)["defense"], "", "заряды кончились")
	FightingSystem.refresh(target)
	assert_eq(target.charges_left(), 3)


func test_block_has_one_charge_and_three_in_total_defense() -> void:
	for total: bool in [false, true]:
		var shield := _def({}, [_gear({"damage": 5, "weight": 20.0}), _gear({"shield": 30})])
		var fight := _duel(_def(), shield)
		var target := fight.fighters[1]
		target.total_defense = total
		var absorb := b.block_absorb + (b.total_defense_absorb if total else 0)
		for i in b.defense_charges + (b.total_defense_charges if total else 0):
			var hit := FightingSystem.forecast(fight, fight.fighters[0], target)
			assert_eq(hit["defense"], "block")
			assert_eq(hit["damage"], 20 - absorb)
			FightingSystem.apply_forecast(target, hit)
		assert_eq(FightingSystem.forecast(fight, fight.fighters[0], target)["defense"], "")
		assert_eq(target.shield, 30, "обычный удар щит не ломает")


func test_block_never_stops_the_whole_hit() -> void:
	var weak := _def({}, [_gear({"damage": 2, "heavy": true})])
	var fight := _duel(weak, STALWART)
	assert_eq(_hit(fight)["force"], 1)


func test_glancing_strike_saves_light_fighter() -> void:
	var fight := _duel(_def(), _light())
	var target := fight.fighters[1]
	target.defense_ready = false
	var glance: int = 20 * b.glance_percent / 100
	assert_eq(FightingSystem.forecast(fight, fight.fighters[0], target)["damage"], glance)
	assert_eq(FightingSystem.forecast(fight, fight.fighters[0], target, T.FLURRY)["damage"], 20, "только одиночный")
	_add(fight, _def(), 0, Vector2i(1, -1))
	_add(fight, _def(), 0, Vector2i(2, -1))
	assert_true(fight.surrounded(target))
	assert_eq(FightingSystem.forecast(fight, fight.fighters[0], target)["damage"], 20, "окружён")


func test_surrounded_fighter_cannot_dodge() -> void:
	var fight := _duel(_def(), _light({"agility": 16}))
	assert_eq(FightingSystem.forecast(fight, fight.fighters[0], fight.fighters[1])["defense"], "dodge")
	_add(fight, _def(), 0, Vector2i(1, -1))
	_add(fight, _def(), 0, Vector2i(2, -1))
	assert_eq(FightingSystem.forecast(fight, fight.fighters[0], fight.fighters[1])["defense"], "parry")


func test_armor_goes_first_and_the_rest_wounds() -> void:
	var armored := _def({}, [_gear({"damage": 5, "weight": 20.0}), _gear({"armor": 26})])
	var fight := _duel(_def(), armored)
	var target := fight.fighters[1]
	target.defense_ready = false
	var hp := target.hp
	_hit(fight)
	assert_eq(target.armor, 6)
	assert_eq(target.hp, hp)
	_do(fight, FightCommand.end())
	_do(fight, FightCommand.end())
	_hit(fight)
	assert_eq(target.armor, 0)
	assert_eq(target.hp, hp - 14)


# --- Приёмы ---

func test_one_technique_per_turn() -> void:
	var fight := _duel(_def(), _def())
	_hit(fight)
	assert_ne(FightingSystem.validate(fight, FightCommand.act(T.FLURRY, 1)), "")


func test_feint_opens_one_strike_and_burns_one_charge() -> void:
	var fight := _duel(_def(), _def())
	var target := fight.fighters[1]
	target.total_defense = true
	var ally := _add(fight, _def(), 0, Vector2i(1, -1), 5)
	_do(fight, FightCommand.act(T.FEINT, 1))
	assert_true(target.feinted)
	var charges := target.charges_left()
	var hit := FightingSystem.forecast(fight, ally, target)
	assert_eq(hit["open"], "feinted")
	FightingSystem.apply_forecast(target, hit)
	assert_false(target.feinted)
	assert_eq(target.charges_left(), charges - 1)
	assert_eq(FightingSystem.forecast(fight, ally, target)["defense"], "parry", "остальная защита цела")


func test_feint_lasts_until_end_of_next_own_turn() -> void:
	var fight := _duel(_def(), _def())
	_do(fight, FightCommand.act(T.FEINT, 1))
	for i in 2:
		_do(fight, FightCommand.end())
	assert_true(fight.fighters[1].feinted)
	_do(fight, FightCommand.end())
	assert_false(fight.fighters[1].feinted)


func test_flurry_beats_dodge_except_total_defense() -> void:
	for total: bool in [false, true]:
		var fight := _duel(_def({"agility": 20}), DODGER)
		fight.fighters[1].total_defense = total
		var hits := _hits(_do(fight, FightCommand.act(T.FLURRY, 1)))
		assert_eq(hits[0]["defense"], "dodge")
		assert_eq(hits[1]["defense"], "dodge" if total else "")
		assert_eq(hits[1]["force"], 0 if total else 20 * b.disadvantage_percent / 100)


func test_all_out_attack_exposes_until_own_turn() -> void:
	var fight := _duel(_def(), _def())
	fight.fighters[1].defense_ready = false
	assert_eq(_hit(fight, T.ALL_OUT)["damage"], 20 * b.all_out_percent / 100)
	_do(fight, FightCommand.end())
	assert_eq(FightingSystem.forecast(fight, fight.fighters[1], fight.fighters[0])["open"], "exposed")
	_do(fight, FightCommand.end())
	assert_false(fight.fighters[0].exposed)


func test_counter_strikes_first_enemy_who_comes_close() -> void:
	var fight := _duel(_def(), _def(), 3)
	_do(fight, FightCommand.act(T.COUNTER))
	assert_true(FightingSystem.reachable(fight).is_empty(), "без подшага")
	_do(fight, FightCommand.end())
	var hits := _hits(_do(fight, FightCommand.move(Vector2i(1, 0))))
	assert_eq(hits.size(), 1)
	assert_eq(hits[0]["attacker"], 0)
	assert_false(fight.fighters[0].intercept_ready)


func test_rest_returns_stamina_and_run_forbids_it() -> void:
	var fight := _duel(_def(), _def(), 5)
	var me := fight.fighters[0]
	me.stamina = 1
	_do(fight, FightCommand.act(T.REST))
	assert_eq(me.stamina, 1 + b.rest_stamina)
	fight = _duel(_def(), _def(), 5)
	_do(fight, FightCommand.move(Vector2i(2, 0)))
	for technique: int in [T.REST, T.COUNTER, T.TOTAL_DEFENSE]:
		assert_ne(FightingSystem.validate(fight, FightCommand.act(technique)), "")


func test_techniques_need_stamina() -> void:
	var fight := _duel(_def(), _def())
	fight.fighters[0].stamina = 0
	assert_ne(FightingSystem.validate(fight, FightCommand.act(T.FLURRY, 1)), "")
	assert_eq(FightingSystem.validate(fight, FightCommand.act(T.STRIKE, 1)), "")


func test_death_on_own_turn_passes_the_turn() -> void:
	var fight := _duel(_def(), _def(), 3)
	_add(fight, _def(), 0, Vector2i(-3, 0))
	fight.fighters[1].intercept_ready = true
	fight.fighters[0].hp = 1
	fight.fighters[0].defense_ready = false
	_do(fight, FightCommand.move(Vector2i(2, 0)))
	assert_false(fight.fighters[0].is_alive())
	assert_ne(fight.active().id, 0)


# --- Приёмы оружия ---

func _armed(trick: FightGear.Trick, reach := 1, props := {}) -> FighterDef:
	return _def(props, [_gear({"damage": 20, "heavy": true, "weight": 20.0,
		"trick": trick, "good_from": reach, "reach": reach, "far": reach})])


func _protected(shield := 0) -> FighterDef:
	return _def({}, [_gear({"damage": 5, "weight": 20.0}), _gear({"armor": 60, "shield": shield})])


func test_weapon_techniques_need_their_weapon() -> void:
	var fight := _duel(_def(), _def())
	for technique: int in FightMoves.TRICKS:
		assert_ne(FightingSystem.validate_technique(fight, technique), "")
	for technique: int in FightMoves.TRICKS:
		if technique == T.AIM:
			continue
		fight = _duel(_armed(FightMoves.TRICKS[technique], 2), _def(), 2)
		assert_eq(FightingSystem.validate(fight, FightCommand.act(technique, 1)), "")


func test_gap_goes_past_armor_unless_defended() -> void:
	for ready: bool in [true, false]:
		var fight := _duel(_armed(FightGear.Trick.GAP), _protected(30))
		var target := fight.fighters[1]
		target.defense_ready = ready
		var hp := target.hp
		_hit(fight, T.GAP)
		assert_eq(target.hp, hp if ready else hp - 20)
		assert_eq(target.armor, 60, "доспех цел")
		assert_eq(target.shield, 30)


func test_gap_is_impossible_after_run() -> void:
	var fight := _duel(_armed(FightGear.Trick.GAP), _def(), 3)
	_do(fight, FightCommand.move(Vector2i(2, 0)))
	assert_ne(FightingSystem.validate(fight, FightCommand.act(T.GAP, 1)), "")


func test_crush_breaks_shield_then_armor() -> void:
	var fight := _duel(_armed(FightGear.Trick.CRUSH, 1, {"strength": 12}), _protected(30))
	var target := fight.fighters[1]
	var hp := target.hp
	var hit := _hit(fight, T.CRUSH)  # урон 22, по щиту ещё 4
	assert_eq(target.shield, 4)
	assert_eq(hit["armor_damage"], 0)
	target.defense_ready = false
	hit = FightingSystem.forecast(fight, fight.fighters[0], target, T.CRUSH)
	assert_eq(hit["armor_damage"], 48)
	target.armor = 20
	hit = FightingSystem.forecast(fight, fight.fighters[0], target, T.CRUSH)
	assert_eq(hit["armor_damage"], 20)
	assert_eq(hit["damage"], 12)
	assert_eq(target.hp, hp)


func test_crush_through_nearly_broken_shield_carries_on() -> void:
	var fight := _duel(_armed(FightGear.Trick.CRUSH), _protected(5))
	var hit := _hit(fight, T.CRUSH)
	assert_eq(hit["shield_damage"], 5)
	assert_eq(hit["force"], 15)
	assert_eq(fight.fighters[1].shield, 0)


func test_polearm_strikes_at_two_and_is_weak_up_close() -> void:
	for distance: int in [1, 2]:
		var fight := _duel(_armed(FightGear.Trick.HOOK, 2), _def(), distance)
		fight.fighters[1].defense_ready = false
		assert_eq(_hit(fight)["damage"], 20 if distance == 2 else 20 * b.disadvantage_percent / 100)


func test_spear_wall_strikes_and_stops_everyone() -> void:
	var fight := _duel(_armed(FightGear.Trick.WALL, 2), _def(), 4)
	_add(fight, _def(), 1, Vector2i(4, -1), 3)
	_do(fight, FightCommand.act(T.WALL))
	_do(fight, FightCommand.end())
	for id: int in [1, 2]:
		assert_eq(fight.active().id, id)
		var from := fight.active().coord
		var goal := Vector2i(1, 0) if id == 1 else Vector2i(1, -1)
		assert_eq(_hits(_do(fight, FightCommand.move(goal))).size(), 1)
		assert_ne(fight.active().coord, from)
		assert_eq(Hex.distance(fight.active().coord, Vector2i.ZERO), 2)
		assert_true(FightingSystem.reachable(fight).is_empty(), "остановлен")
		_do(fight, FightCommand.end())


func test_spear_wall_breaks_charge() -> void:
	var fight := _duel(_def({"agility": 12}), _armed(FightGear.Trick.WALL, 2), 4)
	fight.fighters[1].intercept_ready = true
	fight.fighters[1].wall = true
	var hits := _hits(_do(fight, FightCommand.act(T.CHARGE, 1)))
	assert_eq(hits.size(), 1)
	assert_eq(hits[0]["attacker"], 1)
	assert_ne(FightingSystem.validate(fight, FightCommand.act(T.STRIKE, 1)), "")


func test_hook_pulls_and_pushes_one_hex() -> void:
	for technique: int in [T.PULL, T.PUSH]:
		var fight := _duel(_armed(FightGear.Trick.HOOK, 2), _def(), 2)
		_hit(fight, technique)
		assert_eq(fight.fighters[1].coord, Vector2i(1 if technique == T.PULL else 3, 0))


func test_hook_does_not_move_dodger_or_push_into_busy_cells() -> void:
	var fight := _duel(_armed(FightGear.Trick.HOOK, 2, {"agility": 20}), DODGER, 2)
	assert_eq(_hit(fight, T.PULL)["defense"], "dodge")
	assert_eq(fight.fighters[1].coord, Vector2i(2, 0))
	fight = _duel(_armed(FightGear.Trick.HOOK, 2), _def(), 2)
	for cell: Vector2i in [Vector2i(3, 0), Vector2i(3, -1), Vector2i(2, 1)]:
		fight.blocked[cell] = true
	_hit(fight, T.PUSH)
	assert_eq(fight.fighters[1].coord, Vector2i(2, 0))


# --- Лук, метательное, смена оружия ---

func _bow(props := {}) -> FighterDef:
	return _def(props, [_gear({"damage": 20, "weight": 20.0, "trick": FightGear.Trick.AIM, "ranged": true,
		"near": 2, "good_from": 4, "reach": 6, "far": 9}), _gear({"damage": 7, "heavy": true})])


func _thrower(heavy: bool) -> FighterDef:
	return _def({}, [_gear({"damage": 5, "weight": 20.0}), _gear({"damage": 20, "heavy": heavy,
		"ranged": true, "near": 2, "good_from": 2, "reach": 3, "far": 3, "throws": 2})])


func test_bow_distances() -> void:
	for distance in range(1, 10):
		var fight := _duel(_bow(), _def())
		for cell in Hex.cells_in_radius(12):
			fight.cells[cell] = true
		fight.fighters[1].coord = Vector2i(distance, 0)
		fight.fighters[1].defense_ready = false
		if distance == 1:
			assert_true(FightingSystem.targets(fight, T.STRIKE).is_empty(), "вплотную не стреляют")
		else:
			assert_eq(_hit(fight)["damage"], 20 if distance in [4, 5, 6] else 10, str(distance))


func test_bow_is_silent_while_any_enemy_is_adjacent() -> void:
	var fight := _duel(_bow(), _def(), 5)
	_add(fight, _def(), 1, Vector2i(0, 1), 3)
	assert_true(FightingSystem.targets(fight, T.STRIKE).is_empty())


func test_aim_removes_long_range_penalty_and_cannot_be_dodged() -> void:
	var fight := _duel(_bow({"agility": 20}), DODGER, 6)
	for cell in Hex.cells_in_radius(12):
		fight.cells[cell] = true
	fight.fighters[1].coord = Vector2i(8, 0)
	var hit := _hit(fight, T.AIM)
	assert_false(hit["disadvantage"])
	assert_ne(hit["defense"], "dodge")
	fight = _duel(_bow(), _def(), 6)
	_do(fight, FightCommand.move(Vector2i(1, 0)))
	assert_ne(FightingSystem.validate(fight, FightCommand.act(T.AIM, 1)), "", "только с места")


func test_bow_forbids_melee_techniques() -> void:
	var fight := _duel(_bow(), _def(), 5)
	for technique: int in FightMoves.MELEE_ONLY:
		assert_ne(FightingSystem.validate_technique(fight, technique), "")


func test_projectile_is_blocked_but_not_parried() -> void:
	assert_eq(_hit(_duel(_bow(), _def(), 5))["defense"], "")
	assert_eq(_hit(_duel(_bow(), _protected(30), 5))["defense"], "block")


func test_throws_run_out_and_reach_two_or_three() -> void:
	for distance: int in [1, 4]:
		assert_true(FightingSystem.targets(_duel(_thrower(false), _def(), distance), T.THROW).is_empty())
	var fight := _duel(_thrower(false), _def(), 3)
	fight.fighters[1].hp = 100
	for i in 2:
		assert_eq(_hit(fight, T.THROW)["damage"], 20)
		_do(fight, FightCommand.end())
		_do(fight, FightCommand.end())
	assert_ne(FightingSystem.validate(fight, FightCommand.act(T.THROW, 1)), "")


func test_only_throwing_axe_splits_shield() -> void:
	for heavy: bool in [false, true]:
		var fight := _duel(_thrower(heavy), _protected(30), 2)
		_hit(fight, T.THROW)
		assert_eq(fight.fighters[1].shield, 10 if heavy else 30)


func test_swap_takes_spare_weapon_and_the_turn() -> void:
	var original := _bow()
	var fight := _duel(original, _def())
	_do(fight, FightCommand.act(T.SWAP))
	var me := fight.fighters[0]
	assert_eq(FightStats.damage(me.def), 7)
	assert_eq(FightStats.weight(me.def), FightStats.weight(original))
	assert_true(FightStats.weapon(original).ranged, "описание бойца не меняется")
	assert_ne(FightingSystem.validate(fight, FightCommand.act(T.STRIKE, 1)), "")
	_do(fight, FightCommand.end())
	_do(fight, FightCommand.end())
	assert_eq(FightingSystem.validate(fight, FightCommand.act(T.STRIKE, 1)), "")


# --- ИИ и тексты ---

func _auto_fight() -> Fight:
	var fight := Fight.new()
	for cell in Hex.cells_in_radius(4):
		fight.cells[cell] = true
	var defs: Array[FighterDef] = [DODGER, BRUTE, STALWART, ARCHER]
	for side in 2:
		for i in 4:
			fight.add(Fighter.new(defs[i], side, Vector2i(-2 if side == 0 else 2, i - 1), side * 3))
	FightingSystem.start(fight)
	return fight


func test_ai_finishes_fight_by_the_rules_and_replay_matches() -> void:
	var fight := _auto_fight()
	var replay := _auto_fight()
	while fight.winner() < 0 and fight.round_number < 40:
		var me := fight.active()
		for cmd in FightAI.choose_turn(fight):
			var result := FightingSystem.execute(fight, cmd)
			assert_eq(result["error"], "")
			assert_eq(str(FightingSystem.execute(replay, cmd)), str(result))
			for f in fight.fighters:
				assert_between(f.stamina, 0, FightStats.max_stamina(f.def))
				assert_gte(f.armor, 0)
			if fight.winner() >= 0 or fight.active() != me:
				break
	assert_gte(fight.winner(), 0)


func test_forecast_changes_nothing() -> void:
	var fight := _duel(BRUTE, STALWART)
	var target := fight.fighters[1]
	var before := [target.hp, target.armor, target.stamina, target.charges_used]
	FightingSystem.forecast(fight, fight.fighters[0], target, T.ALL_OUT)
	assert_eq([target.hp, target.armor, target.stamina, target.charges_used], before)


func test_all_texts_are_filled_and_used() -> void:
	var texts: FightTexts = load(FightTexts.PATH)
	for property in texts.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["type"] == TYPE_STRING:
			assert_ne(texts.get(property["name"]), "", property["name"])
	for id: int in FightMoves.TECHNIQUES:
		assert_ne(FightMoves.title(id), "")
		assert_false("{" in FightMoves.hint(id, b), "число подставлено")
	for d: FighterDef in [DODGER, BRUTE, STALWART, ARCHER]:
		assert_not_null(texts.get("fighter_" + d.id))
	var files := DirAccess.get_files_at("res://fighting_system/data/gear")
	assert_gt(files.size(), 0)
	for file in files:
		var gear: FightGear = load("res://fighting_system/data/gear/" + file.trim_suffix(".remap"))
		assert_not_null(texts.get("gear_" + gear.id), gear.id)


func test_every_gear_item_has_a_sprite_part_on_the_trial_board() -> void:
	for d in ["dodger", "brute", "stalwart", "archer"]:
		var def: FighterDef = load("res://fighting_system/data/fighters/%s.tres" % d)
		var parts := FightTrialBoard.parts_for(def)
		assert_has(parts, FightTrialBoard.SWORDSMAN.sprite_body[0], d + ": тело мечника")
		assert_has(parts, FightStats.weapon(def).sprite_front, d + ": оружие в руках")
		for g in def.gear:
			if g.damage == 0:
				assert_has(parts, g.sprite_front, d + ": " + g.id)


func test_swapped_weapon_changes_the_sprite() -> void:
	var def: FighterDef = load("res://fighting_system/data/fighters/archer.tres")
	var bow := FightStats.weapon(def)
	var parts := FightTrialBoard.parts_for(FightStats.swapped(def))
	assert_does_not_have(parts, bow.sprite_front)
	assert_does_not_have(parts, bow.sprite_back)


func test_helm_hides_hair() -> void:
	var hair := FightTrialBoard.SWORDSMAN.sprite_hair
	assert_does_not_have(FightTrialBoard.parts_for(load("res://fighting_system/data/fighters/stalwart.tres")), hair)
	assert_has(FightTrialBoard.parts_for(load("res://fighting_system/data/fighters/brute.tres")), hair)


func test_atlas_cut_from_a_whole_sheet_takes_the_right_frames() -> void:
	var sheet := Image.create_empty(3840, 4000, false, Image.FORMAT_RGBA8)
	var f := CharacterSheet.sheet_frame("attack", CharacterSheet.Dir.E, 4)
	@warning_ignore("integer_division")
	sheet.set_pixel((f % 24) * 160 + 5, (f / 24) * 160 + 7, Color.RED)
	var at := CharacterSheet.region("attack", CharacterSheet.Dir.E, 4).position
	assert_eq(CharacterSheet.cut_atlas(sheet).get_pixel(int(at.x) + 5, int(at.y) + 7), Color.RED)
