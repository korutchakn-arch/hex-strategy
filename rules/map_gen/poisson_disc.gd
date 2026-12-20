class_name PoissonDisc
extends RefCounted
## Слой 3, правила. Равномерно-случайные точки (алгоритм Бриджсона):
## любые две точки не ближе min_dist, пустых дыр почти нет.


static func sample(rng: RandomNumberGenerator, area: Vector2, min_dist: float,
		attempts: int = 30) -> PackedVector2Array:
	var cell := min_dist / sqrt(2.0)
	var cols := int(ceil(area.x / cell))
	var rows := int(ceil(area.y / cell))
	var grid := PackedInt32Array()
	grid.resize(cols * rows)
	grid.fill(-1)

	var points := PackedVector2Array()
	var active: Array[int] = []

	var first := Vector2(rng.randf() * area.x, rng.randf() * area.y)
	points.append(first)
	active.append(0)
	grid[_cell_index(first, cell, cols)] = 0

	while not active.is_empty():
		var slot := rng.randi_range(0, active.size() - 1)
		var base := points[active[slot]]
		var placed := false
		for i in attempts:
			var angle := rng.randf() * TAU
			var dist := min_dist * (1.0 + rng.randf())
			var p := base + Vector2(cos(angle), sin(angle)) * dist
			if p.x < 0.0 or p.y < 0.0 or p.x >= area.x or p.y >= area.y:
				continue
			if _too_close(p, points, grid, cell, cols, rows, min_dist):
				continue
			points.append(p)
			active.append(points.size() - 1)
			grid[_cell_index(p, cell, cols)] = points.size() - 1
			placed = true
			break
		if not placed:
			active[slot] = active[active.size() - 1]
			active.pop_back()
	return points


static func _cell_index(p: Vector2, cell: float, cols: int) -> int:
	return int(p.y / cell) * cols + int(p.x / cell)


static func _too_close(p: Vector2, points: PackedVector2Array, grid: PackedInt32Array,
		cell: float, cols: int, rows: int, min_dist: float) -> bool:
	var cx := int(p.x / cell)
	var cy := int(p.y / cell)
	var min_sq := min_dist * min_dist
	for y in range(maxi(cy - 2, 0), mini(cy + 3, rows)):
		for x in range(maxi(cx - 2, 0), mini(cx + 3, cols)):
			var idx := grid[y * cols + x]
			if idx >= 0 and points[idx].distance_squared_to(p) < min_sq:
				return true
	return false
