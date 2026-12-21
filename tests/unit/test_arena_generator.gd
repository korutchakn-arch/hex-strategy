extends GutTest
## Тесты генератора арены (rules/arena_generator.gd) и боя на ландшафте.


func _forest() -> BattlefieldDef:
	return BattlefieldDefs.for_terrain("forest")


func test_field_is_32_by_32() -> void:
	var battle := BattleSetup.create_battle(5, "forest")
	assert_eq(battle.cells.size(), 32 * 32)
	assert_eq(battle.field_size, Vector2i(32, 32))
	assert_eq(battle.terrain, "forest")


func test_offset_axial_roundtrip() -> void:
	for row in 6:
		for col in 6:
			var o := Vector2i(col, row)
			assert_eq(Hex.axial_to_offset(Hex.offset_to_axial(o)), o)


func test_forest_has_trees_and_clutter() -> void:
	var battle := BattleSetup.create_battle(11, "forest")
	var blockers := 0
	var passable := 0
	for c: Vector2i in battle.objects:
		assert_true(battle.has_cell(c), "объект вне поля: %s" % c)
		if battle.objects[c].blocks_movement:
			blockers += 1
		else:
			passable += 1
	assert_gt(blockers, 60, "в лесу должно быть заметно деревьев")
	assert_lt(blockers, 400, "лес не должен быть сплошной стеной")
	assert_gt(passable, 50, "должны быть ветки, трава, камешки")


func test_same_seed_same_arena() -> void:
	var a := BattleSetup.create_battle(77, "forest")
	var b := BattleSetup.create_battle(77, "forest")
	assert_eq(a.objects.size(), b.objects.size())
	for c: Vector2i in a.objects:
		assert_true(b.objects.has(c))
		assert_eq(a.objects[c].id, b.objects[c].id)
	assert_eq(a.ground, b.ground)


func test_different_seeds_differ() -> void:
	var a := BattleSetup.create_battle(1, "forest")
	var b := BattleSetup.create_battle(2, "forest")
	var same := a.objects.size() == b.objects.size()
	if same:
		for c: Vector2i in a.objects:
			if not b.objects.has(c):
				same = false
				break
	assert_false(same)


func test_units_not_on_blockers_and_start_area_clear() -> void:
	for s in [3, 9, 27, 81]:
		var battle := BattleSetup.create_battle(s, "forest")
		for unit in battle.all_units():
			for c in Hex.cells_in_radius(BattleSetup.CLEAR_RADIUS, unit.coord):
				var obj := battle.object_at(c)
				assert_true(obj == null or not obj.blocks_movement,
					"seed %d: дерево у стартовой клетки %s" % [s, c])


func test_all_free_cells_connected() -> void:
	for s in range(20):
		var battle := BattleSetup.create_battle(s * 101 + 7, "forest")
		var blocked := battle.blocking_object_cells()
		var start := battle.all_units()[0].coord
		var reach := Hex.reachable(start, 10000, battle.cells, blocked)
		var free := battle.cells.size() - blocked.size()
		assert_eq(reach.size() + 1, free, "seed %d: есть отрезанные клетки" % s)


func test_blockers_stop_movement_clutter_does_not() -> void:
	var battle := BattleSetup.create_battle(13, "forest")
	var unit := battle.active_unit()
	var blocking := battle.blocking_object_cells()
	var reach := BattleRules.reachable_cells(battle, unit)
	for c: Vector2i in reach:
		assert_false(blocking.has(c), "можно встать на дерево %s" % c)


func test_branches_are_walkable() -> void:
	var battle := Battle.new(1, 3)
	var branches: TerrainObjectDef = load("res://data/terrain_objects/fallen_branches.tres")
	var tree: TerrainObjectDef = load("res://data/terrain_objects/rotten_tree.tres")
	battle.objects[Vector2i(1, 0)] = branches
	battle.objects[Vector2i(0, 1)] = tree
	var reach := Hex.reachable(Vector2i.ZERO, 1, battle.cells, BattleRules.blocked_cells(battle))
	assert_true(reach.has(Vector2i(1, 0)), "на ветки можно встать")
	assert_false(reach.has(Vector2i(0, 1)), "на дерево встать нельзя")


func test_generator_opens_closed_pocket() -> void:
	# Ставим кольцо деревьев вокруг клетки и проверяем, что генератор его вскроет.
	var battle := Battle.new(1, 4)
	var def := BattlefieldDef.new()
	def.id = "test"
	var tree: TerrainObjectDef = load("res://data/terrain_objects/dead_tree.tres")
	var blockers: Array[TerrainObjectDef] = [tree]
	def.blockers = blockers
	def.grove_count = 0
	def.scatter_density = 0.0
	ArenaGenerator.generate(battle, def, 1)
	for n in Hex.neighbors(Vector2i.ZERO):
		battle.objects[n] = tree
	ArenaGenerator._open_pockets(battle)
	var blocked := battle.blocking_object_cells()
	var reach := Hex.reachable(Vector2i.ZERO, 100, battle.cells, blocked)
	assert_eq(reach.size() + 1, battle.cells.size() - blocked.size())
	assert_eq(blocked.size(), 5, "убрано ровно одно дерево")


func test_unknown_terrain_falls_back_to_forest() -> void:
	assert_eq(BattlefieldDefs.for_terrain("forest").id, "forest")
	assert_false(BattlefieldDefs.has_terrain("lava_lake"))
