extends GutTest
## Тесты создания тестового боя (rules/battle_setup.gd).


func test_two_groups_of_three() -> void:
	var battle := BattleSetup.create_test_battle(42)
	assert_eq(battle.groups.size(), 2)
	for group in battle.groups:
		assert_eq(group.units.size(), 3)
		assert_false(group.is_defeated())


func test_units_inside_field_and_not_overlapping() -> void:
	var battle := BattleSetup.create_test_battle(42)
	var taken := {}
	for unit in battle.all_units():
		assert_true(Hex.distance(unit.coord, Vector2i.ZERO) <= battle.radius,
			"%s вне поля" % unit.coord)
		assert_false(taken.has(unit.coord), "%s занята дважды" % unit.coord)
		taken[unit.coord] = true


func test_units_start_with_full_hp() -> void:
	var battle := BattleSetup.create_test_battle(1)
	for unit in battle.all_units():
		assert_eq(unit.hp, unit.def.max_hp)


func test_same_seed_gives_same_rng() -> void:
	var a := BattleSetup.create_test_battle(7)
	var b := BattleSetup.create_test_battle(7)
	assert_eq(a.rng.randi(), b.rng.randi())
