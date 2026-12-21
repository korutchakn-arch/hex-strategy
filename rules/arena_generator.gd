class_name ArenaGenerator
extends RefCounted
## Слой 3, правила. Генератор поля боя: по ландшафту клетки мировой карты
## (BattlefieldDef) раскладывает на поле деревья, камни, ветки и оттенки земли.
##
## Всё случайное берётся из одного seed, поэтому один и тот же бой всегда
## генерируется одинаково (повтор, сеть, сохранения).
##
## Гарантии:
## - в зонах расстановки отрядов (keep_clear) нет непроходимых объектов;
## - все свободные клетки поля связаны между собой: нет замкнутых «карманов»,
##   куда нельзя дойти, и отряды всегда могут добраться друг до друга.

## Площадь эталонного поля, под которую подобраны числа в BattlefieldDef.
const REFERENCE_AREA := 32 * 32


## Заполняет battle.objects и battle.ground. keep_clear — клетки, где не должно
## быть непроходимых объектов (там встанут отряды).
static func generate(battle: Battle, def: BattlefieldDef, generation_seed: int,
		keep_clear: Dictionary = {}) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = generation_seed
	battle.terrain = def.id
	battle.objects.clear()
	battle.ground.clear()

	_paint_ground(battle, def, rng)
	_place_blockers(battle, def, rng, keep_clear)
	_open_pockets(battle)
	_place_clutter(battle, def, rng)


# --- Земля --------------------------------------------------------------------

## Пятна текстур (или оттенков) травы и грязи по шуму: земля не в шахматку, а «лужами».
static func _paint_ground(battle: Battle, def: BattlefieldDef, rng: RandomNumberGenerator) -> void:
	var count := def.ground_textures.size() if not def.ground_textures.is_empty() else def.ground_colors.size()
	if count == 0:
		return
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.006
	noise.fractal_octaves = 3
	for c in _sorted_cells(battle):
		var p := Hex.to_pixel(c, 10.0)
		var v := (noise.get_noise_2dv(p) + 1.0) * 0.5  # 0..1
		v = clampf(v + rng.randf_range(-0.05, 0.05), 0.0, 0.999)
		battle.ground[c] = int(v * count)


# --- Деревья и валуны -----------------------------------------------------------

static func _place_blockers(battle: Battle, def: BattlefieldDef, rng: RandomNumberGenerator,
		keep_clear: Dictionary) -> void:
	if def.blockers.is_empty():
		return
	var cells := _sorted_cells(battle)
	var scale := float(cells.size()) / float(REFERENCE_AREA)
	var groves := maxi(0, roundi(def.grove_count * scale))

	# Рощицы: случайные центры, вероятность объекта падает к краю рощицы.
	for i in groves:
		var center := cells[rng.randi_range(0, cells.size() - 1)]
		var radius := maxi(1, def.grove_radius + rng.randi_range(-1, 1))
		for c in Hex.cells_in_radius(radius, center):
			if not battle.has_cell(c) or keep_clear.has(c) or battle.objects.has(c):
				continue
			var falloff := 1.0 - float(Hex.distance(c, center)) / float(radius + 1)
			if rng.randf() < def.grove_density * falloff:
				battle.objects[c] = _pick(def.blockers, def.blocker_weights, rng)

	# Одиночные деревья и камни по всему полю.
	for c in cells:
		if keep_clear.has(c) or battle.objects.has(c):
			continue
		if rng.randf() < def.scatter_density:
			battle.objects[c] = _pick(def.blockers, def.blocker_weights, rng)


## Убирает непроходимые объекты так, чтобы все свободные клетки были связаны.
## Для каждого отрезанного «кармана» прорубается самый короткий проход
## (по наименьшему числу деревьев) к основной части поля.
static func _open_pockets(battle: Battle) -> void:
	while true:
		var components := _free_components(battle)
		if components.size() <= 1:
			return
		# Основная часть — самая большая; остальные соединяем с ней по одной.
		components.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
		var main: Dictionary = {}
		for c in components[0]:
			main[c] = true
		_carve_path(battle, components[1], main)


## Связные области свободных клеток (без непроходимых объектов).
static func _free_components(battle: Battle) -> Array:
	var blocked := battle.blocking_object_cells()
	var seen: Dictionary = {}
	var result: Array = []
	for start in _sorted_cells(battle):
		if blocked.has(start) or seen.has(start):
			continue
		var comp: Array[Vector2i] = []
		var queue: Array[Vector2i] = [start]
		seen[start] = true
		var head := 0
		while head < queue.size():
			var cur := queue[head]
			head += 1
			comp.append(cur)
			for n in Hex.neighbors(cur):
				if battle.has_cell(n) and not blocked.has(n) and not seen.has(n):
					seen[n] = true
					queue.append(n)
		result.append(comp)
	return result


## Поиск пути от кармана до основной области, где шаг через дерево стоит 1,
## а по свободной клетке 0 (0-1 BFS). Деревья на найденном пути убираются.
static func _carve_path(battle: Battle, pocket: Array, main: Dictionary) -> void:
	var blocked := battle.blocking_object_cells()
	var dist: Dictionary = {}
	var came_from: Dictionary = {}
	var deque: Array[Vector2i] = []
	for c: Vector2i in pocket:
		dist[c] = 0
		deque.append(c)
	var goal := Vector2i(999999, 999999)
	while not deque.is_empty():
		var cur: Vector2i = deque.pop_front()
		if main.has(cur):
			goal = cur
			break
		for n in Hex.neighbors(cur):
			if not battle.has_cell(n):
				continue
			var w := 1 if blocked.has(n) else 0
			var nd: int = dist[cur] + w
			if not dist.has(n) or nd < dist[n]:
				dist[n] = nd
				came_from[n] = cur
				if w == 0:
					deque.push_front(n)
				else:
					deque.push_back(n)
	if goal.x == 999999:
		return
	var step := goal
	while came_from.has(step):
		battle.objects.erase(step)
		step = came_from[step]


# --- Ветки, камешки, бурьян ---------------------------------------------------------

static func _place_clutter(battle: Battle, def: BattlefieldDef, rng: RandomNumberGenerator) -> void:
	if def.clutter.is_empty():
		return
	for c in _sorted_cells(battle):
		if battle.objects.has(c):
			continue
		# Рядом с деревьями мусора больше: ветки падают с них.
		var near_trees := 0
		for n in Hex.neighbors(c):
			var obj := battle.object_at(n)
			if obj != null and obj.blocks_movement:
				near_trees += 1
		var chance := def.clutter_density * (1.0 + 0.35 * near_trees)
		if rng.randf() < chance:
			battle.objects[c] = _pick(def.clutter, def.clutter_weights, rng)


# --- Общее -------------------------------------------------------------------------

## Взвешенный случайный выбор. Без весов (или с неверным числом) — равновероятно.
static func _pick(items: Array[TerrainObjectDef], weights: PackedFloat32Array,
		rng: RandomNumberGenerator) -> TerrainObjectDef:
	if weights.size() != items.size():
		return items[rng.randi_range(0, items.size() - 1)]
	return items[rng.rand_weighted(weights)]


## Клетки поля в постоянном порядке (сверху вниз, слева направо): порядок
## обхода Dictionary не должен влиять на результат генерации.
static func _sorted_cells(battle: Battle) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for c: Vector2i in battle.cells:
		cells.append(c)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x)
	return cells
