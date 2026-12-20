extends GutTest
## Тесты движения отряда по карте мира и тумана войны
## (rules/movement_rules.gd, rules/vision_rules.gd).

var map: WorldMap
var squad: Squad


func before_each() -> void:
	map = WorldMapGenerator.generate(42)
	squad = map.squads[0]


func test_each_player_gets_squad_and_fog() -> void:
	assert_eq(map.squads.size(), map.start_regions.size())
	assert_eq(map.fog.size(), map.start_regions.size())
	for s in map.squads:
		assert_false(map.region(s.region_id).is_water())


func test_path_between_starts_goes_over_land_through_neighbors() -> void:
	var from := squad.region_id
	var path := MovementRules.find_path(map, squad, from, map.start_regions[1])
	assert_gt(path.size(), 0)
	var prev := from
	for id in path:
		assert_true(map.region(prev).neighbors.has(id), "шаг %d -> %d не через соседа" % [prev, id])
		assert_false(map.region(id).is_water())
		prev = id
	assert_eq(path[path.size() - 1], map.start_regions[1])


func test_cannot_order_move_into_water() -> void:
	var water: MapRegion = null
	for r in map.regions:
		if r.is_water():
			water = r
			break
	assert_false(MovementRules.order_move(map, squad, water.center))
	assert_false(squad.is_moving())


func test_squad_reaches_target_in_real_time() -> void:
	var target := map.region(map.start_regions[1]).center
	assert_true(MovementRules.order_move(map, squad, target))
	var elapsed := 0.0
	while squad.is_moving() and elapsed < 600.0:
		MovementRules.advance(map, squad, 0.1)
		elapsed += 0.1
	assert_false(squad.is_moving())
	assert_almost_eq(squad.position.distance_to(target), 0.0, 0.01)
	assert_eq(squad.region_id, map.start_regions[1])


func test_rough_terrain_is_slower() -> void:
	var plains: MapRegion = null
	var swamp: MapRegion = null
	for r in map.regions:
		if r.biome.id == "plains" and plains == null:
			plains = r
		if r.biome.id == "swamp" and swamp == null:
			swamp = r
	assert_gt(MovementRules.terrain_cost(squad, swamp), MovementRules.terrain_cost(squad, plains))
	# Один и тот же отрезок пути: по болоту отряд проходит меньше.
	var a := Squad.new(1, 0, plains)
	var b := Squad.new(2, 0, swamp)
	a.waypoints = PackedVector2Array([a.position + Vector2(500, 0)])
	a.waypoint_regions = PackedInt32Array([plains.id])
	b.waypoints = PackedVector2Array([b.position + Vector2(500, 0)])
	b.waypoint_regions = PackedInt32Array([swamp.id])
	MovementRules.advance(map, a, 1.0)
	MovementRules.advance(map, b, 1.0)
	assert_gt(a.position.distance_to(plains.center), b.position.distance_to(swamp.center))


func test_movement_turns_squad_facing() -> void:
	var start := squad.position
	assert_true(MovementRules.order_move(map, squad, map.region(map.start_regions[1]).center))
	MovementRules.advance(map, squad, 0.2)
	var moved := (squad.position - start).normalized()
	assert_almost_eq(squad.facing.dot(moved), 1.0, 0.01)


func test_view_cone_sees_ahead_not_behind() -> void:
	squad.facing = Vector2.RIGHT
	assert_true(VisionRules.in_view_shape(squad, squad.position + Vector2(200, 0)))
	assert_false(VisionRules.in_view_shape(squad, squad.position + Vector2(-200, 0)))
	# Близко видно во все стороны.
	assert_true(VisionRules.in_view_shape(squad, squad.position + Vector2(-squad.vision_near * 0.5, 0)))
	# Дальше дальности обзора не видно.
	assert_false(VisionRules.in_view_shape(squad, squad.position + Vector2(squad.vision_range + 10.0, 0)))


func test_fog_explores_on_start_and_remembers() -> void:
	var fog := map.fog[0]
	assert_true(fog.is_visible(squad.region_id))
	assert_true(fog.is_explored(squad.region_id))
	var explored_before := fog.explored.count(1)
	assert_lt(explored_before, map.regions.size() / 2, "в начале разведано слишком много")
	# Развернуться: старое остаётся разведанным, видимое меняется.
	squad.facing = -squad.facing
	VisionRules.update_fog(map, 0)
	assert_gte(fog.explored.count(1), explored_before)


func test_mountains_block_line_of_sight() -> void:
	# Ищем гору, за которой (на линии от равнины) есть ещё суша.
	for r in map.regions:
		if not r.biome.tags.has("mountain"):
			continue
		for n in r.neighbors:
			var viewer := map.region(n)
			if viewer.is_water() or viewer.biome.tags.has("mountain"):
				continue
			var dir := (r.center - viewer.center).normalized()
			var behind := map.region_at(r.center + dir * 140.0)
			if behind == null or behind == r or behind.biome.tags.has("mountain"):
				continue
			var s := Squad.new(9, 0, viewer)
			s.facing = dir
			assert_false(VisionRules.has_line_of_sight(map, s, behind.center))
			return
	fail_test("не нашлось горы для проверки")
