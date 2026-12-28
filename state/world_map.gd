class_name WorldMap
extends RefCounted
## Слой 2, состояние. Карта мира: регионы, объекты, стартовые позиции.
## Строится генератором (rules/map_gen) из одного seed.

var seed_value: int
var size: Vector2
var regions: Array[MapRegion] = []
var objects: Array[MapObject] = []
var squads: Array[Squad] = []
## Склад каждого игрока (индекс = номер игрока).
var treasuries: Array[Treasury] = []
## Караваны в пути и номер следующего.
var caravans: Array[Caravan] = []
var next_caravan_id: int = 0
## Туман войны каждого игрока (индекс = номер игрока).
var fog: Array[FogOfWar] = []

## Сетка «клетка → регион» для быстрого region_at (строится при первом вызове).
const GRID_CELL := 8.0
var _grid: PackedInt32Array = []
var _grid_w := 0
var _grid_h := 0
## Регион старта для каждого игрока (индекс = номер игрока).
var start_regions: PackedInt32Array = []


func _init(map_seed: int, map_size: Vector2) -> void:
	seed_value = map_seed
	size = map_size


func region(region_id: int) -> MapRegion:
	return regions[region_id]


## Регион под точкой. Сначала по сетке, точный ответ даёт nearest_region().
func region_at(point: Vector2) -> MapRegion:
	if point.x < 0.0 or point.y < 0.0 or point.x >= size.x or point.y >= size.y:
		return null
	if _grid.is_empty():
		_build_grid()
	var id := _grid[int(point.y / GRID_CELL) * _grid_w + int(point.x / GRID_CELL)]
	var r := regions[id]
	if Geometry2D.is_point_in_polygon(point, r.polygon):
		return r
	for n in r.neighbors:
		if Geometry2D.is_point_in_polygon(point, regions[n].polygon):
			return regions[n]
	return nearest_region(point)


## Ячейка Вороного = множество точек, ближайших к её центру, поэтому
## достаточно найти ближайший site.
func nearest_region(point: Vector2) -> MapRegion:
	var best: MapRegion = null
	var best_dist := INF
	for r in regions:
		var d := r.site.distance_squared_to(point)
		if d < best_dist:
			best_dist = d
			best = r
	return best


func _build_grid() -> void:
	_grid_w = int(ceil(size.x / GRID_CELL))
	_grid_h = int(ceil(size.y / GRID_CELL))
	_grid.resize(_grid_w * _grid_h)
	_grid.fill(-1)
	for r in regions:
		var box := Rect2(r.polygon[0], Vector2.ZERO)
		for v in r.polygon:
			box = box.expand(v)
		for y in range(maxi(0, int(box.position.y / GRID_CELL)), mini(_grid_h, int(box.end.y / GRID_CELL) + 1)):
			for x in range(maxi(0, int(box.position.x / GRID_CELL)), mini(_grid_w, int(box.end.x / GRID_CELL) + 1)):
				var p := Vector2((x + 0.5) * GRID_CELL, (y + 0.5) * GRID_CELL)
				if Geometry2D.is_point_in_polygon(p, r.polygon):
					_grid[y * _grid_w + x] = r.id
	for i in _grid.size():
		if _grid[i] < 0:
			_grid[i] = nearest_region(Vector2((i % _grid_w + 0.5) * GRID_CELL, (i / _grid_w + 0.5) * GRID_CELL)).id


## id региона в каждой клетке сетки GRID_CELL (для текстур отображения).
func region_grid() -> PackedInt32Array:
	if _grid.is_empty():
		_build_grid()
	return _grid


func grid_size() -> Vector2i:
	if _grid.is_empty():
		_build_grid()
	return Vector2i(_grid_w, _grid_h)


func objects_in_region(region_id: int) -> Array[MapObject]:
	var result: Array[MapObject] = []
	for o in objects:
		if o.region_id == region_id:
			result.append(o)
	return result


func objects_of_type(def_id: String) -> Array[MapObject]:
	var result: Array[MapObject] = []
	for o in objects:
		if o.def.id == def_id:
			result.append(o)
	return result
