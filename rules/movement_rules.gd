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


## Задать отряду цель. Маршрут идёт через центры регионов и середины их
## общих границ, чтобы не срезать углы через воду. Возвращает false,
## если туда не пройти.
static func order_move(map: WorldMap, squad: Squad, target: Vector2) -> bool:
	var target_region := map.region_at(target)
	if target_region == null or target_region.is_water():
		return false
	var path := find_path(map, squad, squad.region_id, target_region.id)
	if path.is_empty() and target_region.id != squad.region_id:
		return false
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
	squad.waypoints = points
	squad.waypoint_regions = regions
	return true


static func stop(squad: Squad) -> void:
	squad.waypoints = PackedVector2Array()
	squad.waypoint_regions = PackedInt32Array()


## Продвинуть отряд на delta секунд реального времени. Скорость делится
## на стоимость местности, по которой отряд идёт сейчас.
## Возвращает true, если отряд дошёл до конца маршрута на этом шаге.
static func advance(map: WorldMap, squad: Squad, delta: float) -> bool:
	if not squad.is_moving():
		return false
	var budget := delta
	while budget > 0.0 and squad.is_moving():
		var speed := squad.speed / terrain_cost(squad, map.region(squad.region_id))
		var target := squad.waypoints[0]
		var dist := squad.position.distance_to(target)
		var reach := speed * budget
		if reach >= dist:
			if dist > 0.5:
				squad.facing = (target - squad.position) / dist
			squad.position = target
			budget -= dist / speed
			_enter_region(squad, squad.waypoint_regions[0])
			squad.waypoints.remove_at(0)
			squad.waypoint_regions.remove_at(0)
		else:
			squad.facing = (target - squad.position) / dist
			squad.position += squad.facing * reach
			budget = 0.0
	return not squad.is_moving()


static func _enter_region(squad: Squad, region_id: int) -> void:
	squad.region_id = region_id
