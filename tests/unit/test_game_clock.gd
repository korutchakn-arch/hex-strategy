extends GutTest
## Тесты игровых часов (state/game_clock.gd, rules/clock_rules.gd)
## и траты часов на передвижение (rules/movement_rules.gd).

var map: WorldMap
var squad: Squad
var clock: GameClock


func before_each() -> void:
	map = WorldMapGenerator.generate(42)
	squad = map.squads[0]
	clock = GameClock.new(map.start_regions.size(), 7)


func _find_biome(id: String) -> MapRegion:
	for r in map.regions:
		if r.biome.id == id:
			return r
	return null


func test_new_clock_starts_day_one_with_full_day() -> void:
	assert_eq(clock.day, 1)
	assert_eq(clock.active_player, 0)
	assert_eq(clock.minutes_left(), 24.0 * 60.0)
	assert_false(clock.finished)
	assert_eq(ClockRules.format_clock(clock.time_of_day_minutes()), "06:00")


func test_spend_never_goes_below_zero() -> void:
	assert_eq(ClockRules.spend(clock, 600.0), 600.0)
	assert_eq(ClockRules.spend(clock, 10000.0), 840.0)
	assert_true(clock.is_turn_over())
	assert_eq(ClockRules.spend(clock, 5.0), 0.0)


func test_turns_rotate_players_then_new_day() -> void:
	var two := GameClock.new(2, 7)
	ClockRules.spend(two, 100.0)
	assert_eq(ClockRules.end_turn(two), ClockRules.TurnEnd.NEXT_PLAYER)
	assert_eq(two.active_player, 1)
	assert_eq(two.day, 1)
	assert_eq(two.minutes_spent, 0.0, "у следующего игрока полные сутки")
	assert_eq(ClockRules.end_turn(two), ClockRules.TurnEnd.NEW_DAY)
	assert_eq(two.active_player, 0)
	assert_eq(two.day, 2)


func test_match_lasts_seven_days_168_hours() -> void:
	var solo := GameClock.new(1, 7)
	var hours := 0.0
	var turns := 0
	while not solo.finished and turns < 100:
		hours += ClockRules.spend(solo, 100000.0) / 60.0
		ClockRules.end_turn(solo)
		turns += 1
	assert_eq(turns, 7)
	assert_eq(hours, 168.0)
	assert_eq(solo.day, 7)
	assert_eq(ClockRules.end_turn(solo), ClockRules.TurnEnd.GAME_OVER)
	assert_eq(ClockRules.spend(solo, 10.0), 0.0, "после конца партии время не идёт")


func test_clock_survives_save_round_trip() -> void:
	ClockRules.spend(clock, 125.5)
	ClockRules.end_turn(clock)
	ClockRules.spend(clock, 30.0)
	var copy := GameClock.from_dict(clock.to_dict())
	assert_eq(copy.to_dict(), clock.to_dict())


func test_format_duration() -> void:
	assert_eq(ClockRules.format_duration(0.0), "0 мин")
	assert_eq(ClockRules.format_duration(45.0), "45 мин")
	assert_eq(ClockRules.format_duration(120.0), "2 ч")
	assert_eq(ClockRules.format_duration(320.0), "5 ч 20 мин")
	assert_eq(ClockRules.format_duration(0.2), "1 мин", "остаток округляется вверх")
	assert_eq(ClockRules.format_clock(23.0 * 60.0 + 40.0), "23:40")


func test_time_stands_still_while_squad_stands() -> void:
	assert_false(squad.is_moving())
	assert_eq(ClockRules.advance_world(map, clock, 300.0), 0.0)
	assert_eq(clock.minutes_spent, 0.0)


func test_moving_spends_hours_by_distance() -> void:
	var plains := _find_biome("plains")
	var s := Squad.new(0, 0, plains)
	s.waypoints = PackedVector2Array([s.position + Vector2(s.speed * 2.0, 0)])
	s.waypoint_regions = PackedInt32Array([plains.id])
	var used := MovementRules.advance(map, s, 600.0)
	# По равнине speed единиц в час: 2 часа пути.
	assert_almost_eq(used, 120.0, 0.01)
	assert_false(s.is_moving())


func test_rough_terrain_costs_more_hours() -> void:
	var plains := _find_biome("plains")
	var mountains := _find_biome("mountains")
	var a := Squad.new(1, 0, plains)
	var b := Squad.new(2, 0, mountains)
	assert_gt(MovementRules.minutes_per_unit(b, mountains), MovementRules.minutes_per_unit(a, plains))
	assert_almost_eq(MovementRules.minutes_per_unit(b, mountains) / MovementRules.minutes_per_unit(a, plains),
		mountains.biome.move_cost / plains.biome.move_cost, 0.001)


func test_squad_stops_when_hours_run_out_and_keeps_route() -> void:
	var far := map.region(map.start_regions[1]).center
	assert_true(MovementRules.order_move(map, squad, far))
	var total := MovementRules.remaining_minutes(map, squad)
	assert_gt(total, float(GameClock.MINUTES_PER_DAY), "на тестовой карте путь к сопернику дольше суток")
	var passed := 0.0
	for i in 1000:
		passed += ClockRules.advance_world(map, clock, 37.0)
		if clock.is_turn_over():
			break
	assert_almost_eq(passed, float(GameClock.MINUTES_PER_DAY), 0.01)
	assert_true(squad.is_moving(), "маршрут остаётся на следующий день")
	assert_almost_eq(MovementRules.remaining_minutes(map, squad), total - passed, 1.0)
	assert_eq(ClockRules.advance_world(map, clock, 60.0), 0.0, "часы кончились, отряд стоит")


func test_route_preview_matches_real_walk() -> void:
	var target := map.region(map.start_regions[1]).center
	var route := MovementRules.plan_route(map, squad, target)
	assert_false(route.is_empty())
	var timeline := MovementRules.route_timeline(map, squad, route.points, route.regions)
	var predicted := timeline[timeline.size() - 1]
	MovementRules.order_move(map, squad, target)
	var walked := 0.0
	while squad.is_moving() and walked < 100000.0:
		walked += MovementRules.advance(map, squad, 7.0)
	assert_almost_eq(walked, predicted, 0.5)
	assert_almost_eq(squad.position.distance_to(target), 0.0, 0.01)


func test_route_point_at_splits_route_by_time() -> void:
	var target := map.region(map.start_regions[1]).center
	var route := MovementRules.plan_route(map, squad, target)
	var timeline := MovementRules.route_timeline(map, squad, route.points, route.regions)
	var start := MovementRules.route_point_at(squad, route.points, timeline, 0.0)
	assert_almost_eq(start.point.distance_to(squad.position), 0.0, 0.01)
	var all := MovementRules.route_point_at(squad, route.points, timeline, timeline[timeline.size() - 1] + 1.0)
	assert_eq(all.index, route.points.size())
	# Точка «через 3 часа» совпадает с тем, куда отряд реально дойдёт за 3 часа.
	var mid := MovementRules.route_point_at(squad, route.points, timeline, 180.0)
	MovementRules.order_move(map, squad, target)
	MovementRules.advance(map, squad, 180.0)
	assert_almost_eq(mid.point.distance_to(squad.position), 0.0, 0.5)
