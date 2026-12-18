extends GutTest
## Тесты простого ИИ боя (rules/battle_ai.gd).


func test_ai_attacks_adjacent_weakest_enemy() -> void:
	var battle := Battle.new(3, 4)
	var ai_def := UnitDef.new()
	ai_def.id = "ai"
	ai_def.max_hp = 20
	ai_def.attack = 5
	ai_def.initiative = 15
	ai_def.speed = 3

	var target_def := UnitDef.new()
	target_def.id = "target"
	target_def.max_hp = 20
	target_def.initiative = 5

	var actor := Unit.new(ai_def, Vector2i.ZERO)
	var healthy := Unit.new(target_def, Vector2i(1, 0))
	var wounded := Unit.new(target_def, Vector2i(-1, 0))
	wounded.hp = 4

	var g0 := UnitGroup.new(0, UnitGroup.Controller.PLAYER)
	g0.add(healthy)
	g0.add(wounded)
	var g1 := UnitGroup.new(1, UnitGroup.Controller.AI)
	g1.add(actor)
	battle.groups.append(g0)
	battle.groups.append(g1)
	BattleRules.start_battle(battle)

	var cmd := BattleAI.choose_command(battle)
	assert_true(cmd is AttackCommand)
	assert_eq((cmd as AttackCommand).target_id, wounded.id)


func test_ai_vs_ai_full_battle_completes_cleanly() -> void:
	var battle := BattleSetup.create_test_battle(123)
	for group in battle.groups:
		group.controller = UnitGroup.Controller.AI

	var steps := 0
	while not BattleRules.is_finished(battle) and steps < 200:
		var cmd := BattleAI.choose_command(battle)
		assert_not_null(cmd)
		var res := BattleRules.execute(battle, cmd)
		assert_true(res["ok"], str(res.get("error", "")))
		steps += 1

	assert_true(BattleRules.is_finished(battle), "Бой должен завершиться за 200 команд")
	assert_true(BattleRules.winner_side(battle) in [0, 1])
