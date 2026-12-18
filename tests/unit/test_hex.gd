extends GutTest
## Тесты математики шестиугольной сетки (rules/hex.gd).


func test_distance_to_self_is_zero() -> void:
	assert_eq(Hex.distance(Vector2i(2, -1), Vector2i(2, -1)), 0)


func test_distance_to_neighbors_is_one() -> void:
	for n in Hex.neighbors(Vector2i(3, 2)):
		assert_eq(Hex.distance(Vector2i(3, 2), n), 1)


func test_distance_example() -> void:
	assert_eq(Hex.distance(Vector2i(0, 0), Vector2i(3, -1)), 3)
	assert_eq(Hex.distance(Vector2i(-2, 0), Vector2i(2, -2)), 4)


func test_six_unique_neighbors() -> void:
	var ns := Hex.neighbors(Vector2i.ZERO)
	assert_eq(ns.size(), 6)
	var unique := {}
	for n in ns:
		unique[n] = true
	assert_eq(unique.size(), 6)


func test_cells_in_radius_count() -> void:
	# Шестиугольник радиуса R содержит 3R(R+1)+1 клеток.
	for radius in [0, 1, 2, 5]:
		assert_eq(Hex.cells_in_radius(radius).size(), 3 * radius * (radius + 1) + 1)


func test_pixel_round_trip() -> void:
	for cell in Hex.cells_in_radius(4):
		assert_eq(Hex.from_pixel(Hex.to_pixel(cell, 30.0), 30.0), cell)


func test_reachable_respects_steps_bounds_and_obstacles() -> void:
	var blocked := {
		Vector2i(1, 0): true,
		Vector2i(1, -1): true,
		Vector2i(0, 1): true,
	}
	var reach := Hex.reachable(Vector2i.ZERO, 2, 2, blocked)
	assert_false(reach.has(Vector2i.ZERO))
	assert_false(reach.has(Vector2i(1, 0)))
	assert_eq(reach[Vector2i(0, -1)], 1)
	assert_eq(reach[Vector2i(-1, 0)], 1)
	assert_false(reach.has(Vector2i(2, 0)))  # За стеной не пройти за 2 шага


func test_path_detours_around_obstacle() -> void:
	var blocked := {
		Vector2i(1, 0): true,
		Vector2i(1, -1): true,
	}
	var p := Hex.path(Vector2i.ZERO, Vector2i(2, -1), 4, blocked)
	assert_false(p.is_empty())
	assert_eq(p[-1], Vector2i(2, -1))
	for step in p:
		assert_false(blocked.has(step))
		assert_true(Hex.in_bounds(step, 4))


func test_path_to_occupied_goal_requires_flag() -> void:
	var blocked := {Vector2i(2, 0): true}
	assert_true(Hex.path(Vector2i.ZERO, Vector2i(2, 0), 3, blocked, false).is_empty())
	var p := Hex.path(Vector2i.ZERO, Vector2i(2, 0), 3, blocked, true)
	assert_eq(p, [Vector2i(1, 0), Vector2i(2, 0)])

