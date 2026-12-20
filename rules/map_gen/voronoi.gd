class_name Voronoi
extends RefCounted
## Слой 3, правила. Диаграмма Вороного внутри прямоугольника.
## Соседи берутся из триангуляции Делоне (Geometry2D.triangulate_delaunay),
## ячейка = прямоугольник, обрезанный серединными перпендикулярами к соседям.

const EPS := 0.01


## Возвращает {"cells": Array[PackedVector2Array], "neighbors": Array[PackedInt32Array]}.
static func build(points: PackedVector2Array, area: Vector2) -> Dictionary:
	var n := points.size()
	var candidate_sets: Array[Dictionary] = []
	candidate_sets.resize(n)
	for i in n:
		candidate_sets[i] = {}

	var triangles := Geometry2D.triangulate_delaunay(points)
	for t in range(0, triangles.size(), 3):
		var a := triangles[t]
		var b := triangles[t + 1]
		var c := triangles[t + 2]
		for pair in [[a, b], [b, c], [c, a]]:
			candidate_sets[pair[0]][pair[1]] = true
			candidate_sets[pair[1]][pair[0]] = true

	var bounds := PackedVector2Array([
		Vector2.ZERO, Vector2(area.x, 0), area, Vector2(0, area.y)])
	var cells: Array[PackedVector2Array] = []
	for i in n:
		var cell := bounds
		for j: int in candidate_sets[i]:
			cell = _clip_half_plane(cell, points[i], points[j])
			if cell.size() < 3:
				break
		cells.append(cell)

	# Сосед считается настоящим, только если у ячеек есть общий отрезок:
	# у края карты пары из триангуляции могут не соприкасаться.
	var neighbors: Array[PackedInt32Array] = []
	for i in n:
		var list := PackedInt32Array()
		for j: int in candidate_sets[i]:
			if _shares_edge(cells[i], points[i], points[j]):
				list.append(j)
		list.sort()
		neighbors.append(list)

	# Делаем отношение симметричным: оба должны видеть общую границу.
	for i in n:
		var symmetric := PackedInt32Array()
		for j in neighbors[i]:
			if neighbors[j].has(i):
				symmetric.append(j)
		neighbors[i] = symmetric

	return {"cells": cells, "neighbors": neighbors}


## Оставляет часть многоугольника, которая ближе к site, чем к other.
static func _clip_half_plane(poly: PackedVector2Array, site: Vector2, other: Vector2) -> PackedVector2Array:
	var mid := (site + other) * 0.5
	var normal := other - site
	var result := PackedVector2Array()
	var count := poly.size()
	for k in count:
		var cur := poly[k]
		var nxt := poly[(k + 1) % count]
		var d_cur := (cur - mid).dot(normal)
		var d_nxt := (nxt - mid).dot(normal)
		if d_cur <= 0.0:
			result.append(cur)
		if (d_cur < 0.0 and d_nxt > 0.0) or (d_cur > 0.0 and d_nxt < 0.0):
			var t := d_cur / (d_cur - d_nxt)
			result.append(cur.lerp(nxt, t))
	return result


static func _shares_edge(cell: PackedVector2Array, site: Vector2, other: Vector2) -> bool:
	var mid := (site + other) * 0.5
	var normal := (other - site).normalized()
	var on_line := PackedVector2Array()
	for v in cell:
		if absf((v - mid).dot(normal)) < EPS * 10.0:
			on_line.append(v)
	if on_line.size() < 2:
		return false
	var longest := 0.0
	for a in on_line:
		for b in on_line:
			longest = maxf(longest, a.distance_to(b))
	return longest > 0.5


## Середина общей границы ячейки (poly вокруг site) с соседней ячейкой
## вокруг other. Если общей границы нет, середина между центрами.
static func shared_edge_midpoint(poly: PackedVector2Array, site: Vector2, other: Vector2) -> Vector2:
	var mid := (site + other) * 0.5
	var normal := (other - site).normalized()
	var on_line := PackedVector2Array()
	for v in poly:
		if absf((v - mid).dot(normal)) < 0.1:
			on_line.append(v)
	if on_line.size() >= 2:
		return (on_line[0] + on_line[1]) * 0.5
	return mid


## Центр масс многоугольника.
static func centroid(poly: PackedVector2Array) -> Vector2:
	var area_sum := 0.0
	var c := Vector2.ZERO
	var count := poly.size()
	for k in count:
		var p := poly[k]
		var q := poly[(k + 1) % count]
		var cross := p.x * q.y - q.x * p.y
		area_sum += cross
		c += (p + q) * cross
	if absf(area_sum) < 0.0001:
		var avg := Vector2.ZERO
		for p in poly:
			avg += p
		return avg / maxf(1.0, count)
	return c / (3.0 * area_sum)
