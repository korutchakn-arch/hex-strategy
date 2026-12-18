extends GutTest
## Тесты очерёдности ходов (rules/turn_order.gd).


func _make_battle(player_inits: Array, enemy_inits: Array) -> Battle:
	var battle := Battle.new(1, 5)
	var sides := [player_inits, enemy_inits]
	for side in 2:
		var controller := UnitGroup.Controller.PLAYER if side == 0 else UnitGroup.Controller.AI
		var group := UnitGroup.new(side, controller)
		for i in sides[side].size():
			var def := UnitDef.new()
			def.id = "u%d_%d" % [side, i]
			def.max_hp = 10
			def.initiative = sides[side][i]
			group.add(Unit.new(def, Vector2i(i, side)))
		battle.groups.append(group)
	TurnOrder.start(battle)
	return battle


func _ids(units: Array) -> Array:
	var result := []
	for unit in units:
		result.append(unit.def.id)
	return result


func test_higher_initiative_goes_first() -> void:
	var battle := _make_battle([5, 9], [7])
	assert_eq(_ids(TurnOrder.round_order(battle)), ["u0_1", "u1_0", "u0_0"])
	assert_eq(TurnOrder.current_unit(battle).def.id, "u0_1")
	assert_eq(battle.round_number, 1)


func test_tie_player_first_then_group_order() -> void:
	var battle := _make_battle([8, 8], [8, 8])
	assert_eq(_ids(TurnOrder.round_order(battle)), ["u0_0", "u0_1", "u1_0", "u1_1"])


func test_end_turn_advances_and_starts_new_round() -> void:
	var battle := _make_battle([5], [7])
	assert_eq(TurnOrder.current_unit(battle).def.id, "u1_0")
	TurnOrder.end_turn(battle)
	assert_eq(TurnOrder.current_unit(battle).def.id, "u0_0")
	assert_eq(battle.round_number, 1)
	TurnOrder.end_turn(battle)
	assert_eq(TurnOrder.current_unit(battle).def.id, "u1_0")
	assert_eq(battle.round_number, 2)


func test_dead_units_are_skipped() -> void:
	var battle := _make_battle([5, 3], [7])
	battle.groups[0].units[0].hp = 0
	TurnOrder.end_turn(battle)
	assert_eq(TurnOrder.current_unit(battle).def.id, "u0_1")
	for entry in TurnOrder.preview(battle, 6):
		assert_true(entry.unit.is_alive())


func test_preview_spans_rounds() -> void:
	var battle := _make_battle([5], [7])
	TurnOrder.end_turn(battle)
	var preview := TurnOrder.preview(battle, 5)
	assert_eq(preview.size(), 5)
	assert_eq(_ids(preview.map(func(e): return e.unit)), ["u0_0", "u1_0", "u0_0", "u1_0", "u0_0"])
	assert_eq(preview.map(func(e): return e.round), [1, 2, 2, 3, 3])


func test_no_units_no_turns() -> void:
	var battle := _make_battle([], [])
	assert_null(TurnOrder.current_unit(battle))
	assert_eq(TurnOrder.preview(battle, 5).size(), 0)


func test_test_battle_has_turn_order() -> void:
	var battle := BattleSetup.create_test_battle(3)
	assert_eq(battle.round_number, 1)
	assert_eq(battle.turn_queue.size(), 6)
	# Скелеты (инициатива 12) ходят раньше мечников (10).
	assert_eq(TurnOrder.current_unit(battle).def.id, "test_skeleton")
