class_name BattleSetup
extends RefCounted
## Слой 3, правила. Создание боя. Сейчас только тестовый бой:
## два отряда по три бойца на противоположных краях поля.

const SWORDSMAN := preload("res://data/units/test_swordsman.tres")
const SKELETON := preload("res://data/units/test_skeleton.tres")

const SIDE_PLAYER := 0
const SIDE_ENEMY := 1
const TEST_RADIUS := 5


static func create_test_battle(battle_seed: int) -> Battle:
	var battle := Battle.new(battle_seed, TEST_RADIUS)
	var r := TEST_RADIUS

	var player := UnitGroup.new(SIDE_PLAYER, UnitGroup.Controller.PLAYER)
	for row in [-2, 0, 2]:
		player.add(Unit.new(SWORDSMAN, _row_edge(r, row, false)))

	var enemy := UnitGroup.new(SIDE_ENEMY, UnitGroup.Controller.AI)
	for row in [-2, 0, 2]:
		enemy.add(Unit.new(SKELETON, _row_edge(r, row, true)))

	battle.groups.append(player)
	battle.groups.append(enemy)
	BattleRules.start_battle(battle)
	return battle


## Крайняя клетка ряда row: левая или правая.
static func _row_edge(radius: int, row: int, right: bool) -> Vector2i:
	if right:
		return Vector2i(mini(radius, radius - row), row)
	return Vector2i(maxi(-radius, -radius - row), row)
