extends Node2D
## Слой 4, отображение. Всё, что стоит на земле: деревья, горы, камни,
## постройки и отряды. Узел с y_sort: ближние к зрителю спрайты рисуются
## поверх дальних. Декор чисто визуальный: строится из seed карты и id
## региона и в состояние не попадает.

const ART := "res://assets/dark_fantasy/"
const OBJECT_SCALE := 0.75
## Наборы декора по биомам: [картинки, сколько штук (мин, макс), масштаб].
const DECOR := {
	"forest": [["dark_pine_1", "dark_pine_2", "dark_pine_3", "rotten_tree_1", "dark_pine_2", "dark_pine_1"], 9, 14, 0.9],
	"swamp": [["rotten_tree_1", "rotten_tree_2", "rotten_tree_3", "reeds_1", "reeds_2", "dead_tree_1", "reeds_1"], 5, 8, 0.85],
	"plains": [["dry_grass_1", "dry_grass_2", "dry_grass_1", "mossy_rock_1", "dead_tree_2"], 1, 3, 0.9],
	"wasteland": [["dead_tree_1", "dead_tree_2", "dead_tree_3", "bones", "tombstone_1", "tombstone_2", "dry_grass_2"], 3, 5, 0.9],
	"hills": [["mossy_rock_1", "mossy_rock_2", "mossy_rock_3", "dead_tree_3", "dry_grass_1", "dark_pine_3"], 3, 5, 0.9],
	"mountains": [["mountain_1", "mountain_2", "mountain_1"], 1, 2, 0.75],
	"snow": [["mountain_snow"], 1, 2, 0.8],
	"beach": [["mossy_rock_3", "bones", "dry_grass_2"], 0, 2, 0.8],
}

var map: WorldMap
var _textures := {}


func set_map(world_map: WorldMap) -> void:
	map = world_map
	for child in get_children():
		if child is Sprite2D:
			child.queue_free()
	for r in map.regions:
		_scatter_decor(r)
	for o in map.objects:
		_add_sprite(o.position, o.def.icon, OBJECT_SCALE, Color.WHITE, 4.0)


func _add_sprite(map_pos: Vector2, tex: Texture2D, scale_value: float, tint: Color, lift: float = 0.0) -> void:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height() + lift)
	s.scale = Vector2(scale_value, scale_value)
	s.modulate = tint
	s.position = Iso.to_screen(map_pos)
	add_child(s)


func _scatter_decor(r: MapRegion) -> void:
	if not DECOR.has(r.biome.id):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, r.id, 2])
	var has_object := not map.objects_in_region(r.id).is_empty()
	var decor: Array = DECOR[r.biome.id]
	var names: Array = decor[0]
	var inner := PackedVector2Array()
	for v in r.polygon:
		inner.append(r.center + (v - r.center) * 0.85)
	var box := Rect2(inner[0], Vector2.ZERO)
	for v in inner:
		box = box.expand(v)
	for i in rng.randi_range(decor[1], decor[2]):
		var tex := _texture(names[rng.randi_range(0, names.size() - 1)])
		for attempt in 12:
			var p := Vector2(rng.randf_range(box.position.x, box.end.x), rng.randf_range(box.position.y, box.end.y))
			if not Geometry2D.is_point_in_polygon(p, inner):
				continue
			if has_object and p.distance_to(r.center) < 40.0:
				continue
			var shade := rng.randf_range(0.8, 1.0)
			_add_sprite(p, tex, float(decor[3]) * rng.randf_range(0.85, 1.15), Color(shade, shade, shade))
			break


func _texture(art_name: String) -> Texture2D:
	if not _textures.has(art_name):
		_textures[art_name] = load(ART + art_name + ".png")
	return _textures[art_name]
