class_name Hex
extends RefCounted
## Слой 3, правила. Математика шестиугольной сетки в осевых координатах
## (q, r), «острый верх». Формулы по статье Red Blob Games «Hexagonal Grids».

const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]


static func neighbors(c: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for d in DIRECTIONS:
		result.append(c + d)
	return result


static func distance(a: Vector2i, b: Vector2i) -> int:
	var d := a - b
	# Сумма всегда чётная, деление целочисленное намеренно.
	@warning_ignore("integer_division")
	return (absi(d.x) + absi(d.y) + absi(d.x + d.y)) / 2


## Все клетки на расстоянии не больше radius от center.
static func cells_in_radius(radius: int, center: Vector2i = Vector2i.ZERO) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for q in range(-radius, radius + 1):
		for r in range(maxi(-radius, -q - radius), mini(radius, -q + radius) + 1):
			result.append(center + Vector2i(q, r))
	return result


static func to_pixel(c: Vector2i, size: float) -> Vector2:
	var x := size * (sqrt(3.0) * c.x + sqrt(3.0) / 2.0 * c.y)
	var y := size * (1.5 * c.y)
	return Vector2(x, y)


static func from_pixel(p: Vector2, size: float) -> Vector2i:
	var q := (sqrt(3.0) / 3.0 * p.x - 1.0 / 3.0 * p.y) / size
	var r := (2.0 / 3.0 * p.y) / size
	return round_axial(q, r)


static func round_axial(q: float, r: float) -> Vector2i:
	var s := -q - r
	var rq := roundf(q)
	var rr := roundf(r)
	var rs := roundf(s)
	var dq := absf(rq - q)
	var dr := absf(rr - r)
	var ds := absf(rs - s)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


## Углы шестиугольника для отрисовки, относительно его центра.
static func corners(size: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 6:
		var angle := deg_to_rad(60.0 * i - 30.0)
		points.append(Vector2(cos(angle), sin(angle)) * size)
	return points


static func in_bounds(c: Vector2i, radius: int, center: Vector2i = Vector2i.ZERO) -> bool:
	return distance(c, center) <= radius


## Достижимые пустые клетки на расстоянии не больше max_steps с обходом blocked.
## Возвращает Dictionary: Vector2i -> int (длина пути), без стартовой клетки.
static func reachable(start: Vector2i, max_steps: int, radius: int, blocked: Dictionary) -> Dictionary:
	var costs: Dictionary = {}
	if max_steps <= 0 or not in_bounds(start, radius):
		return costs
	var frontier: Array[Vector2i] = [start]
	var visited: Dictionary = {start: 0}
	var head := 0
	while head < frontier.size():
		var current := frontier[head]
		head += 1
		var step_cost: int = visited[current]
		if step_cost >= max_steps:
			continue
		for n in neighbors(current):
			if not in_bounds(n, radius) or blocked.has(n) or visited.has(n):
				continue
			var next_cost := step_cost + 1
			visited[n] = next_cost
			costs[n] = next_cost
			frontier.append(n)
	return costs


## Кратчайший путь от start до goal (включая goal, без start) с обходом blocked.
## Если allow_occupied_goal == true, goal может быть занят (для подхода к врагу).
static func path(start: Vector2i, goal: Vector2i, radius: int, blocked: Dictionary,
		allow_occupied_goal: bool = false) -> Array[Vector2i]:
	var empty: Array[Vector2i] = []
	if start == goal or not in_bounds(start, radius) or not in_bounds(goal, radius):
		return empty
	if not allow_occupied_goal and blocked.has(goal):
		return empty

	var frontier: Array[Vector2i] = [start]
	var came_from: Dictionary = {start: start}
	var head := 0
	var found := false
	while head < frontier.size():
		var current := frontier[head]
		head += 1
		if current == goal:
			found = true
			break
		for n in neighbors(current):
			if not in_bounds(n, radius) or came_from.has(n):
				continue
			if blocked.has(n) and not (allow_occupied_goal and n == goal):
				continue
			came_from[n] = current
			frontier.append(n)

	if not found:
		return empty

	var result: Array[Vector2i] = []
	var step := goal
	while step != start:
		result.append(step)
		step = came_from[step]
	result.reverse()
	return result
