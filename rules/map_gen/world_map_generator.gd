class_name WorldMapGenerator
extends RefCounted
## Слой 3, правила. Генератор карты мира. Конвейер из независимых шагов
## (см. «Архитектура игры», раздел «Генератор карт»):
##   1. Точки (Poisson disc)  2. Регионы Вороного  3. Высота и влажность (шум)
##   4. Биомы  5. Материк и связность  6. Старты и зоны  7. Объекты
## Всё строится от одного seed: одинаковый seed = одинаковая карта.

const BIOMES := {
	"ocean": preload("res://data/biomes/ocean.tres"),
	"lake": preload("res://data/biomes/lake.tres"),
	"beach": preload("res://data/biomes/beach.tres"),
	"plains": preload("res://data/biomes/plains.tres"),
	"forest": preload("res://data/biomes/forest.tres"),
	"swamp": preload("res://data/biomes/swamp.tres"),
	"wasteland": preload("res://data/biomes/wasteland.tres"),
	"hills": preload("res://data/biomes/hills.tres"),
	"mountains": preload("res://data/biomes/mountains.tres"),
	"snow": preload("res://data/biomes/snow.tres"),
}

const MAIN_CASTLE := preload("res://data/map_objects/main_castle.tres")
const LUMBER_MILL := preload("res://data/map_objects/lumber_mill.tres")
const ORE_MINE := preload("res://data/map_objects/ore_mine.tres")
const ALTAR := preload("res://data/map_objects/altar.tres")
const CITY_STATE := preload("res://data/map_objects/city_state.tres")
## Объекты нейтральных зон: выбираются по очереди, если подходит биом.
const NEUTRAL_OBJECTS: Array[MapObjectDef] = [
	preload("res://data/map_objects/gnoll_mine.tres"),
	preload("res://data/map_objects/giant_graveyard.tres"),
	preload("res://data/map_objects/watchtower.tres"),
	preload("res://data/map_objects/camp.tres"),
]

## Биомы, в которых можно поставить старт игрока.
const START_BIOMES := ["plains", "forest"]
## Радиус суши (в единицах карты) вокруг центра стартового региона: под
## картинкой главного замка не должно быть воды. Картинка замка на экране
## около 240 px в ширину, это примерно круг радиусом 105 единиц карты.
const CASTLE_LAND_RADIUS := 110.0


static func generate(map_seed: int, settings: MapGenSettings = null) -> WorldMap:
	if settings == null:
		settings = MapGenSettings.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	var map := WorldMap.new(map_seed, settings.map_size)

	_build_regions(map, rng, settings)
	_assign_height_and_moisture(map, map_seed, settings)
	_assign_biomes(map, settings)
	_mark_mainland(map)
	_place_starts(map, rng, settings)
	_assign_zones(map, settings)
	_place_objects(map, rng, settings)
	_place_squads(map)
	return map


# --- 1-2. Точки и регионы ----------------------------------------------------

static func _build_regions(map: WorldMap, rng: RandomNumberGenerator, s: MapGenSettings) -> void:
	var points := PoissonDisc.sample(rng, s.map_size, s.region_spacing)
	var diagram := Voronoi.build(points, s.map_size)
	var cells: Array = diagram["cells"]
	var neighbors: Array = diagram["neighbors"]
	for i in points.size():
		var region := MapRegion.new(i, points[i])
		region.polygon = cells[i]
		region.neighbors = neighbors[i]
		region.center = Voronoi.centroid(region.polygon)
		for v in region.polygon:
			if v.x < 0.5 or v.y < 0.5 or v.x > s.map_size.x - 0.5 or v.y > s.map_size.y - 0.5:
				region.on_edge = true
				break
		map.regions.append(region)


# --- 3. Высота и влажность ---------------------------------------------------

static func _assign_height_and_moisture(map: WorldMap, map_seed: int, s: MapGenSettings) -> void:
	var height_noise := FastNoiseLite.new()
	height_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	height_noise.seed = map_seed
	height_noise.frequency = s.height_frequency
	height_noise.fractal_octaves = 4

	var moisture_noise := FastNoiseLite.new()
	moisture_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	moisture_noise.seed = map_seed + 7919
	moisture_noise.frequency = s.moisture_frequency
	moisture_noise.fractal_octaves = 3

	var half := s.map_size * 0.5
	var raw_height := PackedFloat32Array()
	var raw_moisture := PackedFloat32Array()
	for r in map.regions:
		var h := height_noise.get_noise_2dv(r.site)
		# Ближе к краю = ниже: карта становится материком, окружённым морем.
		var d := ((r.site - half) / half).length()
		h -= s.edge_falloff * d * d * 0.5
		if r.on_edge:
			h -= 100.0
		raw_height.append(h)
		raw_moisture.append(moisture_noise.get_noise_2dv(r.site))

	# Ранги вместо сырого шума: water_ratio даёт ровно такую долю воды
	# на любой карте, а пороги биомов не зависят от амплитуды шума.
	var height_rank := _ranks(raw_height)
	var moisture_rank := _ranks(raw_moisture)
	for r in map.regions:
		r.height = height_rank[r.id]
		r.moisture = moisture_rank[r.id]


static func _ranks(values: PackedFloat32Array) -> PackedFloat32Array:
	var order: Array[int] = []
	for i in values.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return values[a] < values[b] or (values[a] == values[b] and a < b))
	var result := PackedFloat32Array()
	result.resize(values.size())
	var denom := maxf(1.0, values.size() - 1)
	for rank in order.size():
		result[order[rank]] = rank / denom
	return result


# --- 4. Биомы ----------------------------------------------------------------

static func _assign_biomes(map: WorldMap, s: MapGenSettings) -> void:
	var sea := s.water_ratio
	for r in map.regions:
		r.biome = BIOMES["ocean"] if r.height < sea else null

	# Вода, не связанная с краем карты, становится озером.
	var ocean_reached := {}
	var queue: Array[int] = []
	for r in map.regions:
		if r.on_edge and r.biome != null:
			ocean_reached[r.id] = true
			queue.append(r.id)
	var head := 0
	while head < queue.size():
		var current := map.regions[queue[head]]
		head += 1
		for n in current.neighbors:
			if not ocean_reached.has(n) and map.regions[n].biome != null:
				ocean_reached[n] = true
				queue.append(n)

	for r in map.regions:
		if r.biome != null:
			if not ocean_reached.has(r.id):
				r.biome = BIOMES["lake"]
			continue
		# Высота суши 0..1 от уровня моря до самой высокой точки.
		var land_h := (r.height - sea) / maxf(0.001, 1.0 - sea)
		r.biome = _land_biome(land_h, r.moisture, _touches_ocean(map, r))


static func _land_biome(land_h: float, moisture: float, coastal: bool) -> BiomeDef:
	if land_h > 0.96:
		return BIOMES["snow"]
	if land_h > 0.86:
		return BIOMES["mountains"]
	if land_h > 0.7:
		return BIOMES["hills"] if moisture < 0.75 else BIOMES["forest"]
	if coastal and land_h < 0.1:
		return BIOMES["beach"]
	if moisture < 0.22:
		return BIOMES["wasteland"]
	if moisture < 0.55:
		return BIOMES["plains"]
	if moisture > 0.85 and land_h < 0.35:
		return BIOMES["swamp"]
	return BIOMES["forest"]


static func _touches_ocean(map: WorldMap, r: MapRegion) -> bool:
	for n in r.neighbors:
		var b := map.regions[n].biome
		if b != null and b.id == "ocean":
			return true
	return false


# --- 5. Материк и связность --------------------------------------------------

## Самый большой связный кусок суши = материк. Старты и объекты ставятся
## только на нём, поэтому всё важное заведомо достижимо.
static func _mark_mainland(map: WorldMap) -> void:
	var seen := {}
	var best: Array[int] = []
	for r in map.regions:
		if r.is_water() or seen.has(r.id):
			continue
		var component := land_component(map, r.id)
		for id in component:
			seen[id] = true
		if component.size() > best.size():
			best = component
	for id in best:
		map.regions[id].on_mainland = true


## Все регионы суши, достижимые из start (поиск в ширину).
static func land_component(map: WorldMap, start: int) -> Array[int]:
	var result: Array[int] = [start]
	var seen := {start: true}
	var head := 0
	while head < result.size():
		for n in map.regions[result[head]].neighbors:
			if not seen.has(n) and not map.regions[n].is_water():
				seen[n] = true
				result.append(n)
		head += 1
	return result


## Расстояние в шагах по суше от start до всех регионов материка.
static func land_distances(map: WorldMap, start: int) -> Dictionary:
	var dist := {start: 0}
	var queue: Array[int] = [start]
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		for n in map.regions[current].neighbors:
			if not dist.has(n) and not map.regions[n].is_water():
				dist[n] = dist[current] + 1
				queue.append(n)
	return dist


# --- 6. Старты и зоны --------------------------------------------------------

static func _place_starts(map: WorldMap, rng: RandomNumberGenerator, s: MapGenSettings) -> void:
	var candidates: Array[int] = []
	var near_water: Array[int] = []
	for r in map.regions:
		if r.on_mainland and r.biome.id in START_BIOMES and not _touches_ocean(map, r):
			if is_land_around(map, r.center, CASTLE_LAND_RADIUS):
				candidates.append(r.id)
			else:
				near_water.append(r.id)
	# Если сухих мест под замок не нашлось, берём хотя бы не у моря.
	if candidates.size() < s.player_count:
		candidates.append_array(near_water)
	if candidates.is_empty():
		for r in map.regions:
			if r.on_mainland:
				candidates.append(r.id)
	if candidates.is_empty():
		return

	# Жадно выбираем самые удалённые друг от друга точки (по шагам суши).
	# Первая берётся случайно, дальше всегда самый далёкий кандидат.
	var first := candidates[rng.randi_range(0, candidates.size() - 1)]
	var far_from_first := land_distances(map, first)
	var starts: Array[int] = [_farthest(candidates, [far_from_first])]
	var maps: Array[Dictionary] = [land_distances(map, starts[0])]
	while starts.size() < s.player_count:
		var next := _farthest(candidates, maps)
		if next < 0 or next in starts:
			break
		starts.append(next)
		maps.append(land_distances(map, next))
	map.start_regions = PackedInt32Array(starts)


## Вся ли земля в круге radius вокруг point (проверка по 3 кольцам из 16 точек).
static func is_land_around(map: WorldMap, point: Vector2, radius: float) -> bool:
	for ring in [0.4, 0.7, 1.0]:
		for k in 16:
			var a := TAU * k / 16.0
			var r := map.region_at(point + Vector2(cos(a), sin(a)) * radius * ring)
			if r == null or r.is_water():
				return false
	return true


## Кандидат с наибольшим минимальным расстоянием до уже выбранных.
static func _farthest(candidates: Array[int], dist_maps: Array[Dictionary]) -> int:
	var best := -1
	var best_score := -1
	for c in candidates:
		var score := 1 << 30
		for d in dist_maps:
			score = mini(score, d.get(c, 0))
		if score > best_score:
			best_score = score
			best = c
	return best


static func _assign_zones(map: WorldMap, s: MapGenSettings) -> void:
	var per_player: Array[Dictionary] = []
	for start in map.start_regions:
		per_player.append(land_distances(map, start))
	for r in map.regions:
		if not r.on_mainland:
			continue
		var best_player := -1
		var best_dist := 1 << 30
		var tie := false
		for p in per_player.size():
			var d: int = per_player[p].get(r.id, 1 << 30)
			if d < best_dist:
				best_dist = d
				best_player = p
				tie = false
			elif d == best_dist:
				tie = true
		if best_player >= 0 and not tie and best_dist <= s.start_zone_radius:
			r.zone = best_player


# --- 7. Объекты --------------------------------------------------------------

static func _place_objects(map: WorldMap, rng: RandomNumberGenerator, s: MapGenSettings) -> void:
	var used := {}
	for player in map.start_regions.size():
		var start := map.start_regions[player]
		_add_object(map, MAIN_CASTLE, start, player, used)
		# Одинаковые правила для всех игроков: ближайший подходящий регион
		# своей зоны, поэтому ресурсы у стартов получаются равными.
		# Добывающие объекты ничьи и под охраной: их нужно захватить.
		for def in [LUMBER_MILL, ORE_MINE, ALTAR, CITY_STATE]:
			var region_id := _nearest_free(map, start, def, player, used, 2)
			if region_id >= 0:
				_add_object(map, def, region_id, -1, used)

	var neutral: Array[int] = []
	for r in map.regions:
		if r.on_mainland and r.zone == -1:
			neutral.append(r.id)
	_shuffle(neutral, rng)
	var placed := 0
	var kind := 0
	for region_id in neutral:
		if placed >= s.neutral_object_count:
			break
		if _near_used(map, region_id, used):
			continue
		var region := map.regions[region_id]
		for attempt in NEUTRAL_OBJECTS.size():
			var def: MapObjectDef = NEUTRAL_OBJECTS[(kind + attempt) % NEUTRAL_OBJECTS.size()]
			if _biome_allowed(def, region):
				_add_object(map, def, region_id, -1, used)
				placed += 1
				kind += 1
				break


static func _add_object(map: WorldMap, def: MapObjectDef, region_id: int, owner: int, used: Dictionary) -> void:
	map.objects.append(MapObject.new(map.objects.size(), def, map.regions[region_id], owner))
	used[region_id] = true


## Ближайший к start свободный регион своей зоны, где разрешён объект.
## min_steps: не ставить вплотную к замку. Если подходящего биома нет,
## берётся любой регион зоны, чтобы у всех игроков набор был одинаковым.
static func _nearest_free(map: WorldMap, start: int, def: MapObjectDef, zone: int,
		used: Dictionary, min_steps: int) -> int:
	var dist := land_distances(map, start)
	var ordered: Array = dist.keys()
	ordered.sort_custom(func(a: int, b: int) -> bool:
		return dist[a] < dist[b] or (dist[a] == dist[b] and a < b))
	var fallback := -1
	for id: int in ordered:
		var r := map.regions[id]
		if dist[id] < min_steps or used.has(id) or r.zone != zone or _near_used(map, id, used):
			continue
		if _biome_allowed(def, r):
			return id
		if fallback < 0:
			fallback = id
	return fallback


static func _biome_allowed(def: MapObjectDef, region: MapRegion) -> bool:
	return def.allowed_biomes.is_empty() or def.allowed_biomes.has(region.biome.id)


## Соседний регион уже занят объектом: объекты не стоят вплотную.
static func _near_used(map: WorldMap, region_id: int, used: Dictionary) -> bool:
	if used.has(region_id):
		return true
	for n in map.regions[region_id].neighbors:
		if used.has(n):
			return true
	return false


static func _shuffle(list: Array[int], rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := list[i]
		list[i] = list[j]
		list[j] = tmp


# --- 8. Отряды ---------------------------------------------------------------

## Отряд каждого игрока стоит в соседнем со своим замком регионе.
static func _place_squads(map: WorldMap) -> void:
	for player in map.start_regions.size():
		var spot := squad_spot(map, player)
		var squad := Squad.new(map.squads.size(), player, spot)
		# Смотрим от края карты к её центру.
		squad.facing = (map.size * 0.5 - squad.position).normalized()
		SquadSetup.add_starting_units(squad, map.seed_value)
		map.squads.append(squad)
		map.fog.append(FogOfWar.new(player, map.regions.size()))
		map.treasuries.append(Treasury.new())
	for player in map.fog.size():
		VisionRules.update_fog(map, player)


## Регион у замка игрока, где отряд появляется в начале и куда отходит
## после поражения.
static func squad_spot(map: WorldMap, player: int) -> MapRegion:
	var start := map.region(map.start_regions[player])
	for n in start.neighbors:
		var r := map.region(n)
		if not r.is_water() and map.objects_in_region(n).is_empty():
			return r
	return start


# --- Проверка -----------------------------------------------------------------

## Проверка готовой карты. Пустой список = всё в порядке.
static func validate(map: WorldMap, s: MapGenSettings = null) -> PackedStringArray:
	if s == null:
		s = MapGenSettings.new()
	var errors := PackedStringArray()
	if map.start_regions.size() != s.player_count:
		errors.append("стартов %d вместо %d" % [map.start_regions.size(), s.player_count])
		return errors
	var reach := land_distances(map, map.start_regions[0])
	for start in map.start_regions:
		if not reach.has(start):
			errors.append("старт в регионе %d недостижим" % start)
	for o in map.objects:
		if not reach.has(o.region_id):
			errors.append("%s в регионе %d недостижим" % [o.def.display_name, o.region_id])
	for player in map.start_regions.size():
		for def in [MAIN_CASTLE, LUMBER_MILL, ORE_MINE, ALTAR]:
			var found := false
			for o in map.objects:
				if o.def == def and map.region(o.region_id).zone == player:
					found = true
			if not found:
				errors.append("в зоне игрока %d нет объекта %s" % [player, def.display_name])
	return errors
