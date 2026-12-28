extends GutTest
## Тесты стартового отряда (rules/squad_setup.gd) и панели отряда на карте мира.

const SquadPanel := preload("res://scenes/world_map/squad_panel.gd")

var map: WorldMap


func before_each() -> void:
	map = WorldMapGenerator.generate(42)


func _names(squad: Squad) -> Array:
	return squad.group.units.map(func(u: Unit) -> String: return u.unit_name)


func test_every_squad_starts_with_three_named_fighters() -> void:
	for squad in map.squads:
		assert_eq(squad.group.units.size(), 3)
		assert_eq(squad.group.side, squad.owner)
		var names := _names(squad)
		for i in names.size():
			assert_ne(names[i], "")
			assert_eq(names.count(names[i]), 1, "имена в отряде не повторяются")


func test_same_seed_gives_same_names() -> void:
	var again := WorldMapGenerator.generate(42)
	assert_eq(_names(again.squads[0]), _names(map.squads[0]))


func test_name_repeats_only_when_list_is_used_up() -> void:
	var rng := RandomNumberGenerator.new()
	var group := UnitGroup.new(0, UnitGroup.Controller.PLAYER)
	for i in HumanNames.ALL.size() + 1:
		var unit := Unit.new(SquadSetup.STARTING_UNITS[0])
		unit.unit_name = SquadSetup.pick_name(rng, group)
		assert_ne(unit.unit_name, "")
		group.add(unit)


func test_title_joins_name_and_class() -> void:
	var unit := Unit.new(SquadSetup.STARTING_UNITS[0])
	assert_eq(unit.title(), "Мечник")
	unit.unit_name = "Ганс"
	assert_eq(unit.title(), "Ганс, мечник")


func _make_panel() -> SquadPanel:
	var root := Control.new()
	add_child_autofree(root)
	var panel := SquadPanel.new()
	root.add_child(panel)
	await wait_process_frames(2)
	panel.show_squad(map.squads[0])
	return panel


func test_panel_follows_wounds_and_roster() -> void:
	var panel := await _make_panel()
	var units := map.squads[0].group.units
	assert_eq(panel._cards.size(), 3)
	units[0].hp = 7
	units[1].hp = 0
	await wait_process_frames(2)
	assert_eq(panel._cards[0]._hp_label.text, "7/30")
	assert_eq(panel._cards[1]._hp_label.text, "погиб")
	assert_eq(panel._count_label.text, "в строю: 2 из 3")
	units.remove_at(1)
	await wait_process_frames(2)
	assert_eq(panel._cards.size(), 2)


func test_card_click_opens_and_closes_window() -> void:
	var panel := await _make_panel()
	var units := map.squads[0].group.units
	panel._cards[0].pressed.emit()
	assert_true(panel.window.visible)
	assert_eq(panel.window.unit, units[0])
	panel._cards[2].pressed.emit()
	assert_eq(panel.window.unit, units[2])
	assert_false(panel._cards[0].button_pressed)
	panel._cards[2].pressed.emit()
	assert_false(panel.window.visible)


func test_window_closes_when_its_fighter_leaves() -> void:
	var panel := await _make_panel()
	panel._cards[0].pressed.emit()
	map.squads[0].group.units.remove_at(0)
	await wait_process_frames(2)
	assert_false(panel.window.visible)
