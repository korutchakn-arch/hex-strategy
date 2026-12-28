extends Node2D
## Слой 4, отображение. Всё, что стоит на земле: деревья, горы, камни,
## постройки и отряды. Узел с y_sort: ближние к зрителю спрайты рисуются
## поверх дальних. Декор чисто визуальный: строится из seed карты и id
## региона и в состояние не попадает.

const ART := "res://assets/dark_fantasy/"
## Купленный пак PVGames Nature Pack Vol. I. Его нет в публичном репозитории
## (лицензия), поэтому без него карта берёт картинки из assets/dark_fantasy.
const NATURE := "res://assets/Nature Pack Vol 1/"
const OBJECT_SCALE := 0.75
const ObjectMarker := preload("res://scenes/world_map/object_marker.gd")

## Пак яркий и летний: затемняем и обесцвечиваем, как на арене боя.
const SPRITE_SATURATION := 0.58
const SPRITE_TINT := Color(0.84, 0.86, 0.80)

const CONIFERS := ["Trees/Tree_6", "Trees/Tree_7", "Trees/Tree_12", "Trees/Tree_13", "Trees/Tree_15"]
const DARK_TREES := ["Trees/Tree_1", "Trees/Tree_2", "Trees/Tree_19", "Trees/Tree_20", "Trees/Tree_21", "Trees/Tree_22"]
const WITHERED := ["Trees/Tree_9", "Trees/Tree_10", "Trees/Tree_16", "Trees/Tree_17", "Trees/Tree_23"]
const GNARLED := ["Trees/Tree_18", "Trees/Tree_24"]
const SHRUBS := ["Flora/Shrub_1", "Flora/Shrub_2", "Flora/Shrub_3"]
const GRASS := ["Flora/Tall_Grass_1", "Flora/Tall_Grass_3", "Flora/Tall_Grass_6", "Flora/Tall_Grass_9"]
const BOULDERS := ["Rocks/Rock_1", "Rocks/Rock_13", "Rocks/Rock_22"]
const CLIFFS := ["Cliffs_Rock/Cliff_Large_1", "Cliffs_Rock/Cliff_Large_2", "Cliffs_Rock/Cliff_Large_3", "Cliffs_Rock/Cliff_Large_4"]
const MOSS_CLIFFS := ["Cliffs_Moss/Cliff_Large_1", "Cliffs_Moss/Cliff_Large_2", "Cliffs_Moss/Cliff_Large_3", "Cliffs_Moss/Cliff_Large_4"]
const RUBBLE := ["Cliffs_Rock/Cliff_Rocks_1", "Cliffs_Rock/Cliff_Rocks_2", "Cliffs_Rock/Cliff_Rocks_3", "Cliffs_Moss/Cliff_Rocks_2"]

## Декор по биомам. Каждая группа: [картинки, сколько (мин, макс), высота
## на экране в пикселях]. Имена с «df:» берутся из assets/dark_fantasy.
const DECOR := {
	"forest": [[CONIFERS + DARK_TREES + CONIFERS, 6, 9, 54.0], [SHRUBS, 1, 3, 18.0]],
	"swamp": [[WITHERED + GNARLED, 3, 5, 50.0], [["Flora/Mushrooms_1", "Flora/Mushrooms_2", "Flora/Mushrooms_3"], 1, 3, 9.0],
		[["df:reeds_1", "df:reeds_2"], 1, 3, 22.0]],
	"plains": [[GRASS, 2, 4, 16.0], [SHRUBS, 0, 2, 18.0], [WITHERED + DARK_TREES, 0, 1, 50.0]],
	"wasteland": [[WITHERED, 1, 3, 48.0], [GRASS, 1, 3, 15.0], [["df:tombstone_1", "df:tombstone_2", "df:bones"], 0, 2, 16.0],
		[BOULDERS, 0, 1, 18.0]],
	"hills": [[BOULDERS, 1, 3, 24.0], [MOSS_CLIFFS, 0, 1, 60.0], [RUBBLE, 1, 2, 16.0], [CONIFERS, 0, 2, 50.0]],
	"mountains": [[CLIFFS, 1, 1, 64.0], [BOULDERS, 1, 2, 26.0], [RUBBLE, 1, 3, 18.0]],
	"snow": [[CLIFFS, 0, 1, 60.0], [RUBBLE, 1, 2, 18.0]],
	"beach": [[BOULDERS, 0, 1, 16.0], [RUBBLE, 0, 2, 14.0]],
}
## Без пака: прежний нарисованный декор.
const FALLBACK := {
	"forest": [["df:dark_pine_1", "df:dark_pine_2", "df:dark_pine_3", "df:rotten_tree_1"], 9, 14, 0.9],
	"swamp": [["df:rotten_tree_1", "df:rotten_tree_2", "df:rotten_tree_3", "df:reeds_1", "df:dead_tree_1"], 5, 8, 0.85],
	"plains": [["df:dry_grass_1", "df:dry_grass_2", "df:mossy_rock_1", "df:dead_tree_2"], 1, 3, 0.9],
	"wasteland": [["df:dead_tree_1", "df:dead_tree_2", "df:bones", "df:tombstone_1", "df:dry_grass_2"], 3, 5, 0.9],
	"hills": [["df:mossy_rock_1", "df:mossy_rock_2", "df:mossy_rock_3", "df:dead_tree_3"], 3, 5, 0.9],
	"mountains": [["df:mountain_1", "df:mountain_2"], 1, 2, 0.75],
	"snow": [["df:mountain_snow"], 1, 2, 0.8],
	"beach": [["df:mossy_rock_3", "df:bones"], 0, 2, 0.8],
}
## Снег: скалы пака подсвечиваем холодным светлым тоном.
const SNOW_TINT := Color(1.15, 1.2, 1.3)

const DESATURATE_SHADER := """
shader_type canvas_item;
uniform float saturation = 0.5;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(vec3(g), c.rgb, saturation), c.a);
}
"""

var map: WorldMap
## Куда класть огни построек (окна замка). Слой лежит выше затемнения
## ночи, поэтому огни не темнеют. Задаёт сцена карты.
var lights_layer: Node2D
## Огни построек для шейдера ночи: Vector3(x, y на карте, радиус света).
var light_points: Array = []
var _textures := {}
var _pack_material: ShaderMaterial
var _has_pack := false
## Места больших построек на экране: [центр, полуось x, полуось y].
## Там декор не ставится, чтобы трава и деревья не лезли на постройку.
var _clear_zones: Array = []


func set_map(world_map: WorldMap) -> void:
	map = world_map
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_has_pack = ResourceLoader.exists(NATURE + "Trees/Tree_1.png")
	if _pack_material == null:
		var shader := Shader.new()
		shader.code = DESATURATE_SHADER
		_pack_material = ShaderMaterial.new()
		_pack_material.shader = shader
		_pack_material.set_shader_parameter("saturation", SPRITE_SATURATION)
	for child in get_children():
		if child is Sprite2D or child is ObjectMarker:
			child.queue_free()
	_clear_zones.clear()
	light_points.clear()
	if lights_layer:
		for child in lights_layer.get_children():
			child.queue_free()
	for o in map.objects:
		if _has_art(o.def):
			var half := o.def.map_art_width * 0.62
			_clear_zones.append([Iso.to_screen(o.position) + Vector2(0, -10), half, half * 0.57])
		elif o.def.capturable:
			# Перед объектом стоят охрана и отряд: деревья не должны их закрывать.
			_clear_zones.append([Iso.to_screen(o.position) + Vector2(0, 26), 62.0, 56.0])
	for r in map.regions:
		_scatter_decor(r)
	for o in map.objects:
		if _has_art(o.def):
			_add_art(o)
		else:
			_add_sprite(o.position, o.def.icon, OBJECT_SCALE, Color.WHITE, 4.0)
		if o.def.capturable:
			var marker := ObjectMarker.new()
			marker.setup(o)
			add_child(marker)


static func _has_art(def: MapObjectDef) -> bool:
	return def.map_art_path != "" and ResourceLoader.exists(def.map_art_path)


func _add_art(o: MapObject) -> void:
	var tex: Texture2D = load(o.def.map_art_path)
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height() * o.def.map_art_anchor)
	var k := o.def.map_art_width / tex.get_width()
	s.scale = Vector2(k, k)
	s.modulate = Color(0.92, 0.92, 0.92)
	s.position = Iso.to_screen(o.position)
	add_child(s)
	var lights_path := o.def.map_art_lights_path
	if lights_layer and lights_path != "" and ResourceLoader.exists(lights_path):
		var glow := Sprite2D.new()
		glow.texture = load(lights_path)
		glow.centered = false
		glow.offset = s.offset
		glow.scale = s.scale
		glow.position = s.position
		lights_layer.add_child(glow)
		light_points.append(Vector3(o.position.x, o.position.y, o.def.map_art_width * 0.6))


func _in_clear_zone(map_pos: Vector2) -> bool:
	var p := Iso.to_screen(map_pos)
	for z: Array in _clear_zones:
		var d: Vector2 = p - z[0]
		if (d.x / z[1]) ** 2 + (d.y / z[2]) ** 2 < 1.0:
			return true
	return false


func _add_sprite(map_pos: Vector2, tex: Texture2D, scale_value: float, tint: Color,
		lift: float = 0.0, mat: Material = null) -> void:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height() + lift)
	s.scale = Vector2(scale_value, scale_value)
	s.modulate = tint
	s.material = mat
	s.position = Iso.to_screen(map_pos)
	add_child(s)


func _scatter_decor(r: MapRegion) -> void:
	var groups: Array = []
	if _has_pack:
		groups = DECOR.get(r.biome.id, [])
	elif FALLBACK.has(r.biome.id):
		groups = [FALLBACK[r.biome.id]]
	if groups.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, r.id, 2])
	var has_object := not map.objects_in_region(r.id).is_empty()
	var inner := PackedVector2Array()
	for v in r.polygon:
		inner.append(r.center + (v - r.center) * 0.85)
	var box := Rect2(inner[0], Vector2.ZERO)
	for v in inner:
		box = box.expand(v)
	for group: Array in groups:
		var names: Array = group[0]
		for i in rng.randi_range(group[1], group[2]):
			var art: String = names[rng.randi_range(0, names.size() - 1)]
			var tex := _texture(art)
			if tex == null:
				continue
			for attempt in 12:
				var p := Vector2(rng.randf_range(box.position.x, box.end.x), rng.randf_range(box.position.y, box.end.y))
				if not Geometry2D.is_point_in_polygon(p, inner):
					continue
				if has_object and p.distance_to(r.center) < 40.0:
					continue
				if _in_clear_zone(p):
					continue
				var shade := rng.randf_range(0.85, 1.0)
				var size_jitter := rng.randf_range(0.85, 1.15)
				if art.begins_with("df:"):
					# Свои картинки: в FALLBACK четвёртое число = масштаб,
					# в DECOR = высота на экране.
					var k: float = group[3] if not _has_pack else float(group[3]) / tex.get_height()
					_add_sprite(p, tex, k * size_jitter, Color(shade, shade, shade))
				else:
					var tint := SPRITE_TINT * shade
					if r.biome.id == "snow":
						tint = SPRITE_TINT * SNOW_TINT * shade
					tint.a = 1.0
					var k_pack := float(group[3]) / tex.get_height() * size_jitter
					# У картинок пака внизу запас под тень: опускаем на 8%.
					_add_sprite(p, tex, k_pack, tint, tex.get_height() * 0.08, _pack_material)
				break


func _texture(art_name: String) -> Texture2D:
	if not _textures.has(art_name):
		var path := ART + art_name.substr(3) + ".png" if art_name.begins_with("df:") else NATURE + art_name + ".png"
		var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
		if tex != null and not art_name.begins_with("df:"):
			tex = _shrink(tex)
		_textures[art_name] = tex
	return _textures[art_name]


## Картинки пака огромные (сотни пикселей), а на карте они высотой 20–60 px.
## Без уменьшения и mipmap деревья при отдалении «искрят». Уменьшаем заранее.
const PACK_MAX_HEIGHT := 192

func _shrink(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	if img.get_height() > PACK_MAX_HEIGHT:
		var k := float(PACK_MAX_HEIGHT) / img.get_height()
		img.resize(maxi(1, roundi(img.get_width() * k)), PACK_MAX_HEIGHT, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
