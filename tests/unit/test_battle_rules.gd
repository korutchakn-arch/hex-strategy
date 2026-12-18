extends GutTest
## Тесты правил боя: очередь инициативы, команды и детерминизм (rules/battle_rules.gd).


func _make_def(unit_name: String, hp: int, atk: int, def_val: int, init_val: int, spd: int) -> UnitDef:
	var d := UnitDef.new()
	d.id = unit_name
	d.display_name = unit_name
	d.max_hp = hp
	d.attack = atk
	d.defense = def_val
	d.initiative = init_val
	d.speed = spd
	return d


func _make_duel(battle_seed: int = 10, dist: int = 2,
		player_hp: int = 20, enemy_hp: int = 20) -> Battle:
	var battle := Battle.new(battle_seed, 4)
	var p_def := _make_def("hero", player_hp, 6, 2, 10, 3)
	var e_def := _make_def("foe", enemy_hp, 5, 2, 12, 3)
	var p_group := UnitGroup.new(0, UnitGroup.Controller.PLAYER)
	p_group.add(Unit.new(p_def, Vector2i.ZERO))
	var e_group := UnitGroup.new(1, UnitGroup.Controller.AI)
	e_group.add(Unit.new(e_def, Vector2i(dist, 0)))
	battle.groups.append(p_group)
	battle.groups.append(e_group)
	BattleRules.start_battle(battle)
	return battle


func test_turn_order_by_initiative_and_round_advance() -> void:
	var battle := _make_duel()
	assert_eq(battle.round_number, 1)
	var first := battle.active_unit()
	assert_eq(first.def.id, "foe")  # initiative 12 > 10

	assert_true(BattleRules.execute(battle, WaitCommand.new(first.id))["ok"])
	var second := battle.active_unit()
	assert_eq(second.def.id, "hero")

	assert_true(BattleRules.execute(battle, WaitCommand.new(second.id))["ok"])
	assert_eq(battle.round_number, 2)
	assert_eq(battle.active_unit().id, first.id)


func test_move_command_rules() -> void:
	var battle := _make_duel(10, 3)
	var actor := battle.active_unit()
	var wrong_actor := battle.groups[0].units[0]

	# Чужой ход запрещён.
	assert_false(BattleRules.can_execute(battle, MoveCommand.new(wrong_actor.id, Vector2i(1, 0))))
	# Клетка за пределами скорости запрещена (dist > 3).
	assert_false(BattleRules.can_execute(battle, MoveCommand.new(actor.id, Vector2i(-1, 0))))
	# Клетка, занятая врагом, запрещена.
	assert_false(BattleRules.can_execute(battle, MoveCommand.new(actor.id, Vector2i.ZERO)))

	var res := BattleRules.execute(battle, MoveCommand.new(actor.id, Vector2i(1, 0)))
	assert_true(res["ok"])
	assert_eq(actor.coord, Vector2i(1, 0))
	assert_true(battle.has_moved)
	# Нельзя ходить второй раз за один ход.
	assert_false(BattleRules.can_execute(battle, MoveCommand.new(actor.id, Vector2i(2, 0))))


func test_attack_after_move_and_victory() -> void:
	var battle := _make_duel(5, 2, 2, 20)
	var foe := battle.active_unit()
	var hero := battle.groups[0].units[0]

	# Атака на дистанции 2 невозможна.
	assert_false(BattleRules.can_execute(battle, AttackCommand.new(foe.id, hero.id)))
	# Подходим на соседнюю клетку и добиваем (у hero 2 ОЗ, у foe атака 5).
	assert_true(BattleRules.execute(battle, MoveCommand.new(foe.id, Vector2i(1, 0)))["ok"])
	var res := BattleRules.execute(battle, AttackCommand.new(foe.id, hero.id))
	assert_true(res["ok"])
	assert_true(res["killed"])
	assert_true(res["finished"])
	assert_eq(hero.hp, 0)
	assert_true(BattleRules.is_finished(battle))
	assert_eq(BattleRules.winner_side(battle), 1)
	assert_null(battle.active_unit())


func test_killed_unit_is_removed_from_current_round_queue() -> void:
	var battle := Battle.new(1, 4)
	var fast_weak := Unit.new(_make_def("fast", 2, 2, 0, 20, 3), Vector2i.ZERO)
	var medium_strong := Unit.new(_make_def("killer", 20, 8, 0, 15, 3), Vector2i(1, 0))
	var slow_ally := Unit.new(_make_def("slow", 2, 2, 0, 5, 3), Vector2i(0, 1))
	var g0 := UnitGroup.new(0, UnitGroup.Controller.PLAYER)
	g0.add(medium_strong)
	var g1 := UnitGroup.new(1, UnitGroup.Controller.AI)
	g1.add(fast_weak)
	g1.add(slow_ally)
	battle.groups.append(g0)
	battle.groups.append(g1)
	BattleRules.start_battle(battle)

	assert_eq(battle.active_unit().id, fast_weak.id)
	BattleRules.execute(battle, WaitCommand.new(fast_weak.id))
	# Ход medium_strong: убивает slow_ally, который должен был ходить третьим.
	assert_eq(battle.active_unit().id, medium_strong.id)
	var res := BattleRules.execute(battle, AttackCommand.new(medium_strong.id, slow_ally.id))
	assert_true(res["killed"])
	assert_false(res["finished"])
	# После гибели slow_ally раунд сразу переходит к 2 и активным снова становится fast_weak.
	assert_eq(battle.round_number, 2)
	assert_eq(battle.active_unit().id, fast_weak.id)


func test_deterministic_command_replay() -> void:
	var a := BattleSetup.create_test_battle(99)
	var b := BattleSetup.create_test_battle(99)

	for sim: Battle in [a, b]:
		var u0: Unit = sim.active_unit()
		BattleRules.execute(sim, MoveCommand.new(u0.id, u0.coord + Vector2i(-2, 0)))
		BattleRules.execute(sim, WaitCommand.new(u0.id))
		var u1: Unit = sim.active_unit()
		BattleRules.execute(sim, WaitCommand.new(u1.id))

	assert_eq(a.round_number, b.round_number)
	assert_eq(a.turn_queue, b.turn_queue)
	assert_eq(a.rng.randi(), b.rng.randi())
	for i in a.all_units().size():
		assert_eq(a.all_units()[i].coord, b.all_units()[i].coord)
		assert_eq(a.all_units()[i].hp, b.all_units()[i].hp)
