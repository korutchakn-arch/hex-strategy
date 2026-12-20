class_name MovementRules
extends RefCounted
## Слой 3, правила. Перемещение отрядов по карте мира в реальном времени.
## Стоимость перехода всегда считает одна функция cost(), её же использует
## поиск пути (A*), поэтому маршрут сам обходит болота и горы.
## Позже сюда добавятся дороги, перки лидера и усталость.


## Множитель стоимости движения по региону (1 = обычная местность).
static func terrain_cost(squad: Squad, region: MapRegion) -> float:
	if region.is_water():
		return INF
	return maxf(0.1, region.biome.move_cost)


## Стоимость перехода между соседними регионами: расстояние на
## среднюю стоимость местности двух регионов.
static func cost(squad: Squad, from: MapRegion, to: MapRegion) -> float:
	var terrain := (terrain_cost(squad, from) + terrain_cost(squad, to)) * 0.5
	return from.center.distance_to(to.center) * terrain


## Кратчайший по стоимости путь из региона from в регион to (A*).
## Возвращает id регионов без стартового; пусто, если пути нет.
static func find_path(map: WorldMap, squad: Squad, from: int, to: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	if from == to or map.region(to).is_water():
		return result
	var goal := map.region(to)
	var g_score := {from: 0.0}
	var came_from := {}
	var open: Array[int] = [from]
	var f_score := {from: map.region(from).center.distance_to(goal.center)}
	var closed := {}
	while not open.is_empty():
		# Карта небольшая (сотни регионов): линейный поиск минимума достаточен.
		var best_i := 0
		for i in open.size():
			if f_score[open[i]] < f_score[open[best_i]]:
				best_i = i
		var current := open[best_i]
		open.remove_at(best_i)
		if current == to:
			break
		closed[current] = true
		var cur_region := map.region(current)
		for n in cur_region.neighbors:
			if closed.has(n):
				continue
			var next := map.region(n)
			if next.is_water():
				continue
			var tentative: float = g_score[current] + cost(squad, cur_region, next)
			if tentative < g_score.get(n, INF):
				came_from[n] = current
				g_score[n] = tentative
				# Эвристика: прямое расстояние с минимальной стоимостью местности 0.5.
				f_score[n] = tentative + next.center.distance_to(goal.center) * 0.5
				if not open.has(n):
					open.append(n)
	if not came_from.has(to):
		return result
	var step := to
	while step != from:
		result.append(step)
		step = came_from[step]
	result.reverse()
	return result


## Маршрут к точке target: точки идут через центры регионов и середины их
## общих границ, чтобы не срезать углы через воду.
## Возвращает {"points": PackedVector2Array, "regions": PackedInt32Array}
## или пустой словарь, если туда не пройти.
static func plan_route(map: WorldMap, squad: Squad, target: Vector2) -> Dictionary:
	var target_region := map.region_at(target)
	if target_region == null or target_region.is_water():
		return {}
	var path := find_path(map, squad, squad.region_id, target_region.id)
	if path.is_empty() and target_region.id != squad.region_id:
		return {}
	var points := PackedVector2Array()
	var regions := PackedInt32Array()
	var prev := map.region(squad.region_id)
	for id in path:
		var next := map.region(id)
		points.append(Voronoi.shared_edge_midpoint(prev.polygon, prev.site, next.site))
		regions.append(next.id)
		if id != target_region.id:
			points.append(next.center)
			regions.append(next.id)
		prev = next
	points.append(target)
	regions.append(target_region.id)
	return {"points": points, "regions": regions}


## Задать отряду цель. Возвращает false, если туда не пройти.
static func order_move(map: WorldMap, squad: Squad, target: Vector2) -> bool:
	var route := plan_route(map, squad, target)
	if route.is_empty():
		return false
	squad.waypoints = route.points
	squad.waypoint_regions = route.regions
	return true


## Сколько игровых минут идти одну единицу карты по региону.
static func minutes_per_unit(squad: Squad, region: MapRegion) -> float:
	return 60.0 * terrain_cost(squad, region) / squad.speed


## Время пути по маршруту: для каждой точки маршрута, сколько игровых минут
## до неё от текущей позиции отряда. Последний элемент = время всего пути.
## Отрезок до точки i идёт по региону, где отряд стоит перед ней (как в advance).
static func route_timeline(map: WorldMap, squad: Squad, points: PackedVector2Array,
		regions: PackedInt32Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var pos := squad.position
	var region_id := squad.region_id
	var total := 0.0
	for i in points.size():
		total += pos.distance_to(points[i]) * minutes_per_unit(squad, map.region(region_id))
		result.append(total)
		pos = points[i]
		region_id = regions[i]
	return result


## Точка маршрута, до которой отряд дойдёт за minutes игровых минут.
## Возвращает {"point": Vector2, "index": номер следующей точки маршрута}.
## Если времени хватает на весь путь, index = points.size().
static func route_point_at(squad: Squad, points: PackedVector2Array,
		timeline: PackedFloat32Array, minutes: float) -> Dictionary:
	var prev_pos := squad.position
	var prev_time := 0.0
	for i in points.size():
		if timeline[i] > minutes:
			var t := 0.0
			if timeline[i] > prev_time:
				t = (minutes - prev_time) / (timeline[i] - prev_time)
			return {"point": prev_pos.lerp(points[i], clampf(t, 0.0, 1.0)), "index": i}
		prev_pos = points[i]
		prev_time = timeline[i]
	return {"point": prev_pos, "index": points.size()}


## Время оставшегося пути отряда в игровых минутах.
static func remaining_minutes(map: WorldMap, squad: Squad) -> float:
	if not squad.is_moving():
		return 0.0
	var timeline := route_timeline(map, squad, squad.waypoints, squad.waypoint_regions)
	return timeline[timeline.size() - 1]


static func stop(squad: Squad) -> void:
	squad.waypoints = PackedVector2Array()
	squad.waypoint_regions = PackedInt32Array()


## Продвинуть отряд не больше чем на minutes игровых минут. Скорость
## делится на стоимость местности, по которой отряд идёт сейчас.
## Возвращает, сколько минут отряд реально шёл: меньше minutes, если дошёл
## до конца маршрута раньше.
static func advance(map: WorldMap, squad: Squad, minutes: float) -> float:
	if not squad.is_moving():
		return 0.0
	var budget := minutes
	while budget > 0.0 and squad.is_moving():
		var per_unit := minutes_per_unit(squad, map.region(squad.region_id))
		var target := squad.waypoints[0]
		var dist := squad.position.distance_to(target)
		var reach := budget / per_unit
		if reach >= dist:
			if dist > 0.5:
				squad.facing = (target - squad.position) / dist
			squad.position = target
			budget -= dist * per_unit
			_enter_region(squad, squad.waypoint_regions[0])
			squad.waypoints.remove_at(0)
			squad.waypoint_regions.remove_at(0)
		else:
			squad.facing = (target - squad.position) / dist
			squad.position += squad.facing * reach
			budget = 0.0
	return minutes - maxf(budget, 0.0)


static func _enter_region(squad: Squad, region_id: int) -> void:
	squad.region_id = region_id
