extends GutTest
## Тесты генератора карты мира (rules/map_gen).

const SEEDS := [1, 2, 3, 42, 777, 2026]


func test_same_seed_gives_same_map() -> void:
	var a := WorldMapGenerator.generate(42)
	var b := WorldMapGenerator.generate(42)
	assert_eq(a.regions.size(), b.regions.size())
	for i in a.regions.size():
		assert_eq(a.regions[i].site, b.regions[i].site)
		assert_eq(a.regions[i].biome, b.regions[i].biome)
	assert_eq(a.start_regions, b.start_regions)
	assert_eq(a.objects.size(), b.objects.size())
	for i in a.objects.size():
		assert_eq(a.objects[i].def, b.objects[i].def)
		assert_eq(a.objects[i].region_id, b.objects[i].region_id)


func test_different_seeds_give_different_maps() -> void:
	var a := WorldMapGenerator.generate(1)
	var b := WorldMapGenerator.generate(2)
	assert_ne(a.regions[0].site, b.regions[0].site)


func test_poisson_points_keep_min_distance() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var points := PoissonDisc.sample(rng, Vector2(600, 400), 40.0)
	assert_gt(points.size(), 50)
	for i in points.size():
		var p := points[i]
		assert_true(p.x >= 0 and p.y >= 0 and p.x < 600 and p.y < 400)
		for j in range(i + 1, points.size()):
			assert_true(p.distance_to(points[j]) >= 40.0 - 0.001)


func test_voronoi_cells_contain_their_site() -> void:
	var map := WorldMapGenerator.generate(3)
	for r in map.regions:
		assert_gte(r.polygon.size(), 3)
		assert_true(Geometry2D.is_point_in_polygon(r.site, r.polygon),
			"регион %d не содержит свой центр" % r.id)


func test_region_at_finds_region_by_its_site() -> void:
	var map := WorldMapGenerator.generate(3)
	for r in map.regions:
		assert_eq(map.region_at(r.site), r)
	assert_null(map.region_at(Vector2(-10, -10)))


func test_neighbors_are_symmetric() -> void:
	var map := WorldMapGenerator.generate(7)
	for r in map.regions:
		assert_gt(r.neighbors.size(), 0)
		for n in r.neighbors:
			assert_true(map.regions[n].neighbors.has(r.id))


func test_map_edge_is_water() -> void:
	var map := WorldMapGenerator.generate(11)
	for r in map.regions:
		if r.on_edge:
			assert_true(r.is_water(), "регион %d на краю не вода" % r.id)


func test_water_ratio_is_respected() -> void:
	var settings := MapGenSettings.new()
	var map := WorldMapGenerator.generate(13, settings)
	var water := 0
	for r in map.regions:
		if r.is_water():
			water += 1
	assert_almost_eq(float(water) / map.regions.size(), settings.water_ratio, 0.02)


func test_generated_maps_are_valid() -> void:
	for s in SEEDS:
		var map := WorldMapGenerator.generate(s)
		assert_eq(WorldMapGenerator.validate(map), PackedStringArray(), "seed %d" % s)


func test_starts_are_far_apart_and_in_own_zones() -> void:
	for s in SEEDS:
		var map := WorldMapGenerator.generate(s)
		assert_eq(map.start_regions.size(), 2)
		var dist := WorldMapGenerator.land_distances(map, map.start_regions[0])
		assert_gte(dist.get(map.start_regions[1], 0), 10, "seed %d: старты рядом" % s)
		for p in map.start_regions.size():
			assert_eq(map.region(map.start_regions[p]).zone, p)


func test_key_objects_are_in_start_zones() -> void:
	for s in SEEDS:
		var map := WorldMapGenerator.generate(s)
		for o in map.objects:
			if o.def.category == MapObjectDef.Category.KEY:
				var zone := map.region(o.region_id).zone
				assert_gte(zone, 0, "seed %d: %s вне стартовой зоны" % [s, o.def.display_name])
				# Свой с начала партии только замок, остальное нужно захватить.
				assert_eq(o.owner, zone if o.def.id == "main_castle" else -1)


func test_objects_stand_on_mainland_and_never_share_region() -> void:
	for s in SEEDS:
		var map := WorldMapGenerator.generate(s)
		var used := {}
		for o in map.objects:
			var r := map.region(o.region_id)
			assert_true(r.on_mainland and not r.is_water())
			assert_false(used.has(o.region_id), "seed %d: два объекта в регионе" % s)
			used[o.region_id] = true


func test_neutral_objects_are_placed() -> void:
	var settings := MapGenSettings.new()
	var map := WorldMapGenerator.generate(42, settings)
	var neutral := 0
	for o in map.objects:
		if map.region(o.region_id).zone == -1:
			neutral += 1
	assert_gte(neutral, settings.neutral_object_count)


func test_main_castle_stands_on_land() -> void:
	for s in [1, 2, 3, 5, 8, 13, 21, 34, 12345]:
		var map := WorldMapGenerator.generate(s)
		for o in map.objects:
			if o.def.id == "main_castle":
				assert_true(WorldMapGenerator.is_land_around(map, o.position, WorldMapGenerator.CASTLE_LAND_RADIUS),
					"seed %d: под главным замком вода" % s)
