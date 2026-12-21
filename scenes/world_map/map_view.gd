extends Node2D
## Слой 4, отображение. Рисует WorldMap: регионы цветами биомов, береговую
## линию, декор (деревья, скалы) и объекты. Состояние только читает.
## Декор чисто визуальный и в состояние не попадает: он строится из seed
## карты и id региона, поэтому одна карта всегда выглядит одинаково.

const PLAYER_COLORS := [Color(0.35, 0.5, 0.75), Color(0.7, 0.2, 0.18),
	Color(0.75, 0.62, 0.25), Color(0.45, 0.3, 0.6)]
const DEEP_WATER := Color(0.05, 0.08, 0.1)
const COAST_COLOR := Color(0.55, 0.52, 0.42, 0.45)
const BORDER_COLOR := Color(0, 0, 0, 0.22)
const OBJECT_SCALE := 0.85

const ART := "res://assets/dark_fantasy/"
## Наборы декора по биомам: [имена картинок, сколько штук (мин, макс), масштаб].
const DECOR := {
	"forest": [["dark_pine_1", "dark_pine_2", "dark_pine_3", "rotten_tree_1", "dark_pine_2"], 5, 8, 0.95],
	"swamp": [["rotten_tree_1", "rotten_tree_2", "rotten_tree_3", "reeds_1", "reeds_2", "dead_tree_1"], 3, 5, 0.85],
	"plains": [["dry_grass_1", "dry_grass_2", "dry_grass_1", "mossy_rock_1", "dead_tree_2"], 1, 3, 0.9],
	"wasteland": [["dead_tree_1", "dead_tree_2", "dead_tree_3", "bones", "tombstone_1", "tombstone_2", "dry_grass_2"], 2, 4, 0.9],
	"hills": [["mossy_rock_1", "mossy_rock_2", "mossy_rock_3", "dead_tree_3", "dry_grass_1"], 2, 3, 0.9],
	"mountains": [["crag", "crag", "mossy_rock_2"], 1, 2, 0.9],
	"snow": [["crag_snow", "rock_snow"], 1, 2, 0.9],
	"beach": [["mossy_rock_3", "bones", "dry_grass_2"], 0, 1, 0.8],
}

var _textures := {}

var map: WorldMap
var show_zones := false:
	set(value):
		show_zones = value
		queue_redraw()

## Список спрайтов для отрисовки: [позиция низа, текстура, масштаб, цвет].
var _sprites: Array = []
var _fill_colors: PackedColorArray = []


func set_map(world_map: WorldMap) -> void:
	map = world_map
	_prepare()
	queue_redraw()


func _prepare() -> void:
	_fill_colors.clear()
	_sprites.clear()
	if map == null:
		return
	var sea_level := _sea_level()
	for r in map.regions:
		_fill_colors.append(_region_color(r, sea_level))
		_scatter_decor(r)
	for o in map.objects:
		_sprites.append([o.position + Vector2(0, 28), o.def.icon, OBJECT_SCALE, Color.WHITE])
	# Сортировка по высоте экрана: ближние объекты рисуются поверх дальних.
	_sprites.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)


func _sea_level() -> float:
	var level := 0.0
	for r in map.regions:
		if r.is_water():
			level = maxf(level, r.height)
	return level


func _region_color(r: MapRegion, sea_level: float) -> Color:
	var rng := _region_rng(r, 1)
	var c := r.biome.color
	if r.on_edge:
		return DEEP_WATER
	if r.is_water():
		c = DEEP_WATER.lerp(c, clampf(r.height / maxf(sea_level, 0.01), 0.0, 1.0) * 0.9 + 0.1)
	else:
		c = c.lightened((r.height - sea_level) * 0.08)
	var jitter := rng.randf_range(-0.025, 0.025)
	return Color(c.r + jitter, c.g + jitter, c.b + jitter * 0.5, 1.0)


func _region_rng(r: MapRegion, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, r.id, salt])
	return rng


func _scatter_decor(r: MapRegion) -> void:
	if not DECOR.has(r.biome.id):
		return
	var rng := _region_rng(r, 2)
	var has_object := not map.objects_in_region(r.id).is_empty()
	var decor: Array = DECOR[r.biome.id]
	var names: Array = decor[0]
	var count := rng.randi_range(decor[1], decor[2])
	var inner := _shrink(r, 0.75)
	var bounds := _bounds(inner)
	for i in count:
		var tex := _texture(names[rng.randi_range(0, names.size() - 1)])
		for attempt in 12:
			var p := Vector2(rng.randf_range(bounds.position.x, bounds.end.x),
				rng.randf_range(bounds.position.y, bounds.end.y))
			# Подальше от края региона и от иконки объекта.
			if not Geometry2D.is_point_in_polygon(p, inner):
				continue
			if has_object and p.distance_to(r.center) < 38.0:
				continue
			var shade := rng.randf_range(0.85, 1.0)
			_sprites.append([p, tex, float(decor[3]) * rng.randf_range(0.85, 1.1), Color(shade, shade, shade)])
			break


func _texture(art_name: String) -> Texture2D:
	if not _textures.has(art_name):
		_textures[art_name] = load(ART + art_name + ".png")
	return _textures[art_name]


func _shrink(r: MapRegion, factor: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for v in r.polygon:
		result.append(r.center + (v - r.center) * factor)
	return result


func _bounds(poly: PackedVector2Array) -> Rect2:
	var rect := Rect2(poly[0], Vector2.ZERO)
	for v in poly:
		rect = rect.expand(v)
	return rect


func _draw() -> void:
	if map == null:
		return
	draw_rect(Rect2(Vector2(-4000, -4000), map.size + Vector2(8000, 8000)), DEEP_WATER)

	for r in map.regions:
		draw_colored_polygon(r.polygon, _fill_colors[r.id])
		if show_zones and r.zone >= 0:
			var zc: Color = PLAYER_COLORS[r.zone % PLAYER_COLORS.size()]
			draw_colored_polygon(r.polygon, Color(zc, 0.28))

	for r in map.regions:
		if r.is_water():
			continue
		var outline := r.polygon.duplicate()
		outline.append(r.polygon[0])
		draw_polyline(outline, BORDER_COLOR, 1.0, true)
		for n in r.neighbors:
			var other := map.regions[n]
			if other.is_water():
				_draw_shared_edge(r, other, COAST_COLOR, 3.0)
			elif show_zones and other.zone != r.zone and r.zone >= 0:
				var zc: Color = PLAYER_COLORS[r.zone % PLAYER_COLORS.size()]
				_draw_shared_edge(r, other, zc, 3.0)

	for s: Array in _sprites:
		var tex: Texture2D = s[1]
		var scale_value: float = s[2]
		var size := tex.get_size() * scale_value
		var bottom: Vector2 = s[0]
		draw_texture_rect(tex, Rect2(bottom - Vector2(size.x * 0.5, size.y), size), false, s[3])

	for o in map.objects:
		if o.owner >= 0:
			var pc: Color = PLAYER_COLORS[o.owner % PLAYER_COLORS.size()]
			draw_arc(o.position + Vector2(0, 0.5), 26.0, 0.0, TAU, 40, pc, 3.0, true)


## Общая граница двух соседних регионов: вершины первого, лежащие на
## серединном перпендикуляре между их центрами.
func _draw_shared_edge(a: MapRegion, b: MapRegion, color: Color, width: float) -> void:
	var mid := (a.site + b.site) * 0.5
	var normal := (b.site - a.site).normalized()
	var pts := PackedVector2Array()
	for v in a.polygon:
		if absf((v - mid).dot(normal)) < 0.1:
			pts.append(v)
	if pts.size() >= 2:
		draw_line(pts[0], pts[1], color, width, true)
