extends GutTest
## Тесты зоны контроля и атак по возможности (rules/battle_rules.gd).
## ЗК бойца ближнего боя: соседние гексы. Уход из ЗК провоцирует удар,
## по умолчанию одна атака по возможности на бойца за раунд.


func _make_def(unit_name: String, init_val: int, spd: int, atk: int = 5,
		kind: UnitDef.AttackKind = UnitDef.AttackKind.MELEE) -> UnitDef:
	var d := UnitDef.new()
	d.id = unit_name
	d.display_name = unit_name
	d.max_hp = 20
	d.attack = atk
	d.defense = 0
	d.initiative = init_val
	d.speed = spd
	d.attack_kind = kind
	return d


## Мечник игрока (ходит первым) в (0, 0), враги из enemies: Array[UnitDef] по координатам.
func _make_battle(enemy_coords: Array[Vector2i],
		enemy_kind: UnitDef.AttackKind = UnitDef.AttackKind.MELEE) -> Battle:
	var battle := Battle.new(7, 5)
	var p_group := UnitGroup.new(0, UnitGroup.Controller.PLAYER)
	p_group.add(Unit.new(_make_def("hero", 20, 4), Vector2i.ZERO))
	var e_group := UnitGroup.new(1, UnitGroup.Controller.AI)
	var i := 0
	for c in enemy_coords:
		e_group.add(Unit.new(_make_def("foe%d" % i, 5 - i, 3, 4, enemy_kind), c))
		i += 1
	battle.groups.append(p_group)
	battle.groups.append(e_group)
	BattleRules.start_battle(battle)
	return battle


func test_zone_is_neighbor_hexes_of_melee_enemy() -> void:
	var battle := _make_battle([Vector2i(3, 0)])
	var zone := BattleRules.enemy_zone_of_control(battle, battle.active_unit())
	assert_eq(zone.size(), 6)
	for n in Hex.neighbors(Vector2i(3, 0)):
		assert_true(zone.has(n))


func test_ranged_unit_has_no_zone() -> void:
	var battle := _make_battle([Vector2i(1, 0)], UnitDef.AttackKind.RANGED)
	var hero := battle.active_unit()
	assert_true(BattleRules.enemy_zone_of_control(battle, hero).is_empty())
	var res := BattleRules.execute(battle, MoveCommand.new(hero.id, Vector2i(-2, 0)))
	assert_true(res["ok"])
	assert_eq((res["opportunity_attacks"] as Array).size(), 0)
	assert_eq(hero.hp, 20)


func test_leaving_zone_provokes_opportunity_attack() -> void:
	var battle := _make_battle([Vector2i(1, 0)])
	var hero := battle.active_unit()
	var foe := battle.groups[1].units[0]
	assert_eq(foe.opportunity_attacks_left, 1)

	var res := BattleRules.execute(battle, MoveCommand.new(hero.id, Vector2i(-2, 0)))
	assert_true(res["ok"])
	var strikes: Array = res["opportunity_attacks"]
	assert_eq(strikes.size(), 1)
	assert_eq(int(strikes[0]["attacker_id"]), foe.id)
	assert_eq(hero.hp, 20 - int(strikes[0]["damage"]))
	assert_eq(hero.coord, Vector2i(-2, 0))
	assert_eq(foe.opportunity_attacks_left, 0)
	# Ход не прерывается: после шага боец может ждать/атаковать.
	assert_eq(battle.active_unit(), hero)


func test_moving_inside_zone_does_not_provoke() -> void:
	# Из (0,0) в (1,-1): обе клетки рядом с врагом в (1,0) — из ЗК не выходим.
	var battle := _make_battle([Vector2i(1, 0)])
	var hero := battle.active_unit()
	var res := BattleRules.execute(battle, MoveCommand.new(hero.id, Vector2i(1, -1)))
	assert_true(res["ok"])
	assert_eq((res["opportunity_attacks"] as Array).size(), 0)
	assert_eq(hero.hp, 20)


func test_entering_zone_does_not_provoke() -> void:
	var battle := _make_battle([Vector2i(3, 0)])
	var hero := battle.active_unit()
	var res := BattleRules.execute(battle, MoveCommand.new(hero.id, Vector2i(2, 0)))
	assert_eq((res["opportunity_attacks"] as Array).size(), 0)
	assert_eq(hero.hp, 20)


func test_path_prefers_route_without_provoking() -> void:
	# Враг в (1, 1), цель (3, 0): все пути в 3 шага проходят через ЗК врага и выходят
	# из неё (удар). Скорость 4 позволяет обойти — выбирается обход без удара.
	var battle := _make_battle([Vector2i(1, 1)])
	var hero := battle.active_unit()
	var path := BattleRules.move_path(battle, hero, Vector2i(3, 0))
	assert_eq(BattleRules.preview_opportunity_attackers(battle, hero, path).size(), 0)
	assert_eq(path.size(), 4, "обход на шаг длиннее, зато без удара")
	var res := BattleRules.execute(battle, MoveCommand.new(hero.id, Vector2i(3, 0)))
	assert_eq((res["opportunity_attacks"] as Array).size(), 0)
	assert_eq(hero.hp, 20)


func test_one_opportunity_attack_per_round() -> void:
	var battle := _make_battle([Vector2i(1, 0)])
	var hero := battle.active_unit()
	var foe := battle.groups[1].units[0]
	foe.opportunity_attacks_left = 0
	var res := BattleRules.execute(battle, MoveCommand.new(hero.id, Vector2i(-2, 0)))
	assert_eq((res["opportunity_attacks"] as Array).size(), 0, "атака уже потрачена")
	assert_eq(hero.hp, 20)


func test_opportunity_attacks_reset_each_round() -> void:
	var battle := _make_battle([Vector2i(4, 0)])
	var foe := battle.groups[1].units[0]
	foe.opportunity_attacks_left = 0
	var hero := battle.active_unit()
	BattleRules.execute(battle, WaitCommand.new(hero.id))
	BattleRules.execute(battle, WaitCommand.new(foe.id))
	assert_eq(battle.round_number, 2)
	assert_eq(foe.opportunity_attacks_left, 1)


func test_def_can_grant_more_opportunity_attacks() -> void:
	var battle := _make_battle([Vector2i(1, 0)])
	var foe := battle.groups[1].units[0]
	foe.def.opportunity_attacks = 2
	BattleRules.start_battle(battle)
	assert_eq(foe.opportunity_attacks_left, 2)


func test_two_enemies_both_strike() -> void:
	var battle := _make_battle([Vector2i(1, 0), Vector2i(0, 1)])
	var hero := battle.active_unit()
	var res := BattleRules.execute(battle, MoveCommand.new(hero.id, Vector2i(0, -3)))
	assert_true(res["ok"])
	assert_eq((res["opportunity_attacks"] as Array).size(), 2)


func test_mover_killed_by_opportunity_attack_ends_turn() -> void:
	var battle := _make_battle([Vector2i(1, 0)])
	var hero := battle.active_unit()
	hero.hp = 1
	var res := BattleRules.execute(battle, MoveCommand.new(hero.id, Vector2i(-2, 0)))
	assert_true(res["ok"])
	assert_true(res["killed"])
	assert_eq(hero.coord, Vector2i.ZERO, "погиб, не успев уйти")
	assert_true(res["finished"])
	assert_eq(int(res["winner_side"]), 1)


func test_default_units_are_melee_with_one_opportunity_attack() -> void:
	var d := UnitDef.new()
	assert_true(d.exerts_zone_of_control())
	assert_eq(d.opportunity_attacks, 1)
	var skeleton := load("res://data/units/test_skeleton.tres") as UnitDef
	assert_true(skeleton.exerts_zone_of_control())
