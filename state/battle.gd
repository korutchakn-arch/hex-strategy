class_name Battle
extends RefCounted
## Слой 2, состояние. Один бой: поле, группы бойцов и генератор случайных
## чисел с известным seed, чтобы бой можно было повторить.

var seed_value: int
var rng := RandomNumberGenerator.new()
## Клетки поля (Vector2i -> true). По умолчанию шестиугольник радиуса field_radius,
## для настоящего боя поле заменяется прямоугольником через set_rect_field().
var cells: Dictionary = {}
## Размер прямоугольного поля в клетках (0, 0 — поле не прямоугольное).
var field_size := Vector2i.ZERO
## Ландшафт клетки мировой карты, на которой идёт бой ("forest", ...).
var terrain: String = ""
## Объекты на поле: Vector2i -> TerrainObjectDef (деревья, камни, ветки...).
var objects: Dictionary = {}
## Оттенок земли под клеткой: Vector2i -> int, индекс в палитре BattlefieldDef.
var ground: Dictionary = {}
## Туман войны (заполняет Vision.update): side -> {Vector2i: true}.
## visible — что сторона видит сейчас, explored — что видела хоть раз.
var visible: Dictionary = {}
var explored: Dictionary = {}
## Память стороны о врагах: side -> {id бойца: клетка, где его видели последний раз}.
var last_seen: Dictionary = {}
var groups: Array[UnitGroup] = []
var round_number: int = 0
var turn_queue: Array[int] = []
var has_moved: bool = false
var winner_side: int = -1


func _init(battle_seed: int, field_radius: int = 5) -> void:
	seed_value = battle_seed
	rng.seed = battle_seed
	for c in Hex.cells_in_radius(field_radius):
		cells[c] = true


## Делает поле прямоугольником width x height (см. Hex.cells_in_rect).
func set_rect_field(width: int, height: int) -> void:
	field_size = Vector2i(width, height)
	cells.clear()
	for c in Hex.cells_in_rect(width, height):
		cells[c] = true


## Клетка поля, ближайшая к его геометрическому центру.
func center_cell() -> Vector2i:
	if cells.is_empty():
		return Vector2i.ZERO
	var sum := Vector2.ZERO
	for c: Vector2i in cells:
		sum += Hex.to_pixel(c, 1.0)
	var center := Hex.from_pixel(sum / cells.size(), 1.0)
	if cells.has(center):
		return center
	var best: Vector2i = cells.keys()[0]
	for c: Vector2i in cells:
		if Hex.distance(c, center) < Hex.distance(best, center):
			best = c
	return best


func has_cell(coord: Vector2i) -> bool:
	return cells.has(coord)


func object_at(coord: Vector2i) -> TerrainObjectDef:
	return objects.get(coord)


## Клетки, через которые нельзя пройти из-за объектов (Vector2i -> true).
func blocking_object_cells() -> Dictionary:
	var result: Dictionary = {}
	for c: Vector2i in objects:
		if (objects[c] as TerrainObjectDef).blocks_movement:
			result[c] = true
	return result


func all_units() -> Array[Unit]:
	var result: Array[Unit] = []
	for group in groups:
		result.append_array(group.units)
	return result


func unit_by_id(unit_id: int) -> Unit:
	for unit in all_units():
		if unit.id == unit_id:
			return unit
	return null


func active_unit() -> Unit:
	if turn_queue.is_empty():
		return null
	var unit := unit_by_id(turn_queue[0])
	if unit != null and unit.is_alive():
		return unit
	return null


func unit_at(coord: Vector2i) -> Unit:
	for unit in all_units():
		if unit.is_alive() and unit.coord == coord:
			return unit
	return null


func group_of(unit: Unit) -> UnitGroup:
	for group in groups:
		if unit in group.units:
			return group
	return null
