extends GutTest
## Тесты тумана войны в бою (rules/vision.gd) и того, что ИИ играет по тем же правилам.

const TREE := preload("res://data/terrain_objects/rotten_tree.tres")
const BRANCHES := preload("res://data/terrain_objects/fallen_branches.tres")


func _def(vision: int, init_val: int = 10) -> UnitDef:
	var d := UnitDef.new()
	d.id = "u"
	d.display_name = "u"
	d.max_hp = 20
	d.attack = 5
	d.initiative = init_val
	d.speed = 3
	d.vision = vision
	return d


func _duel(player_at: Vector2i, enemy_at: Vector2i, radius: int = 10) -> Battle:
	var battle := Battle.new(1, radius)
	var p := UnitGroup.new(0, UnitGroup.Controller.PLAYER)
	p.add(Unit.new(_def(5, 5), player_at))
	var e := UnitGroup.new(1, UnitGroup.Controller.AI)
	e.add(Unit.new(_def(5, 15), enemy_at))
	battle.groups.append(p)
	battle.groups.append(e)
	return battle


func test_swordsman_sees_five_cells() -> void:
	var swordsman: UnitDef = load("res://data/units/test_swordsman.tres")
	assert_eq(swordsman.vision, 5)


func test_vision_radius() -> void:
	var battle := _duel(Vector2i.ZERO, Vector2i(9, 0))
	BattleRules.start_battle(battle)
	assert_true(Vision.can_see(battle, 0, Vector2i(5, 0)))
	assert_false(Vision.can_see(battle, 0, Vector2i(6, 0)))
	assert_eq(Vision.visible_enemies(battle, 0).size(), 0, "враг дальше обзора не виден")


func test_tree_blocks_sight_branches_do_not() -> void:
	var battle := _duel(Vector2i.ZERO, Vector2i(9, 0))
	battle.objects[Vector2i(2, 0)] = TREE
	battle.objects[Vector2i(0, 2)] = BRANCHES
	BattleRules.start_battle(battle)
	assert_true(Vision.can_see(battle, 0, Vector2i(2, 0)), "само дерево видно")
	assert_false(Vision.can_see(battle, 0, Vector2i(3, 0)), "за деревом не видно")
	assert_true(Vision.can_see(battle, 0, Vector2i(0, 3)), "ветки обзор не закрывают")


func test_explored_cells_are_remembered() -> void:
	var battle := _duel(Vector2i.ZERO, Vector2i(9, 0))
	BattleRules.start_battle(battle)
	var player := battle.groups[0].units[0]
	player.coord = Vector2i(-5, 0)
	Vision.update(battle)
	assert_false(Vision.can_see(battle, 0, Vector2i(4, 0)))
	assert_true(battle.explored[0].has(Vector2i(4, 0)))


func test_ai_does_not_see_hidden_enemy() -> void:
	# Враг ИИ стоит за деревом в 3 клетках: ИИ его не видит и не идёт прямо к нему.
	var battle := _duel(Vector2i(3, 0), Vector2i.ZERO)
	battle.objects[Vector2i(1, 0)] = TREE
	battle.objects[Vector2i(2, -1)] = TREE
	battle.objects[Vector2i(1, 1)] = TREE
	BattleRules.start_battle(battle)
	assert_eq(Vision.visible_enemies(battle, 1).size(), 0)
	assert_true(battle.last_seen.get(1, {}).is_empty())


func test_ai_remembers_last_seen_position() -> void:
	var battle := _duel(Vector2i(4, 0), Vector2i.ZERO)
	BattleRules.start_battle(battle)
	var player := battle.groups[0].units[0]
	assert_eq(battle.last_seen[1][player.id], Vector2i(4, 0))
	# Игрок ушёл из обзора, а ИИ отошёл так, что старую клетку не видно:
	# ИИ помнит, где видел врага.
	player.coord = Vector2i(-2, 9)
	battle.groups[1].units[0].coord = Vector2i(-4, 0)
	Vision.update(battle)
	assert_false(Vision.can_see(battle, 1, player.coord))
	assert_eq(battle.last_seen[1][player.id], Vector2i(4, 0))
	# ИИ идёт к последнему месту, где видел врага.
	var cmd := BattleAI.choose_command(battle)
	assert_true(cmd is MoveCommand)
	var target := (cmd as MoveCommand).target
	assert_lt(Hex.distance(target, Vector2i(4, 0)), Hex.distance(Vector2i(-4, 0), Vector2i(4, 0)))


func test_forest_ai_vs_ai_finishes_with_fog() -> void:
	for s in [1, 2, 3, 4, 5]:
		var battle := BattleSetup.create_battle(s)
		for group in battle.groups:
			group.controller = UnitGroup.Controller.AI
		var steps := 0
		while not BattleRules.is_finished(battle) and steps < 600:
			var res := BattleRules.execute(battle, BattleAI.choose_command(battle))
			assert_true(res["ok"])
			steps += 1
		assert_true(BattleRules.is_finished(battle), "seed %d: бой в тумане не закончился" % s)
