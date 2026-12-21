extends Node2D
## Слой 4, отображение. Земля карты мира в изометрии. Из состояния карты
## строит две маленькие текстуры данных (биом и высота по клеткам 8×8)
## и отдаёт их шейдеру ground.gdshader, который рисует сплошную землю.

const BIOME_ORDER := ["ocean", "lake", "beach", "plains", "forest", "swamp",
	"wasteland", "hills", "mountains", "snow"]
const ZONE_COLORS := [Color(0.35, 0.5, 0.75), Color(0.7, 0.2, 0.18),
	Color(0.75, 0.62, 0.25), Color(0.45, 0.3, 0.6)]
const BACKGROUND := Color(0.015, 0.02, 0.03)

## Текстуры земли из пака PVGames Nature Pack (его нет в публичном
## репозитории). Если файлов нет, земля рисуется цветами биомов.
const NATURE_TILES := "res://assets/Nature Pack Vol 1/Ground Tiles and Decals/"
const GROUND_TEXTURES := {
	"tex_grass": "Grass_5_Tile", "tex_forest": "Forest_8_Tile", "tex_mud": "Mud_3_Tile",
	"tex_dirt": "Dirt_5_Tile", "tex_rocky": "Rocky_2_Tile", "tex_gravel": "Rocky_3_Tile",
	"tex_water": "Water_1",
}
## Множители цвета текстур по биомам (порядок BIOME_ORDER): приглушаем
## летнюю яркость пака до тёмного фэнтези.
const TEXTURE_TINTS := {
	"beach": Color(0.62, 0.6, 0.55), "plains": Color(0.78, 0.76, 0.6),
	"forest": Color(0.62, 0.66, 0.55), "swamp": Color(0.58, 0.62, 0.5),
	"wasteland": Color(0.72, 0.66, 0.56), "hills": Color(0.7, 0.66, 0.56),
	"mountains": Color(0.62, 0.62, 0.62), "snow": Color(1.25, 1.28, 1.35),
}

@onready var terrain: Node2D = $Terrain

var map: WorldMap
var height_texture: ImageTexture


func _ready() -> void:
	transform = Iso.transform()


func set_map(world_map: WorldMap) -> void:
	map = world_map
	var mat := terrain.material as ShaderMaterial
	var data := _build_data_images()
	mat.set_shader_parameter("biome_map", ImageTexture.create_from_image(data[0]))
	height_texture = ImageTexture.create_from_image(data[1])
	mat.set_shader_parameter("height_map", height_texture)
	mat.set_shader_parameter("map_size", map.size)
	mat.set_shader_parameter("texel", Vector2(1.0 / data[0].get_width(), 1.0 / data[0].get_height()))
	var palette: Array[Vector4] = []
	for i in 16:
		palette.append(Vector4(0, 0, 0, 0))
	for r in map.regions:
		var idx := BIOME_ORDER.find(r.biome.id)
		var c := r.biome.color
		palette[idx] = Vector4(c.r, c.g, c.b, 0.0 if r.biome.is_water else 1.0)
	mat.set_shader_parameter("palette", palette)
	var zones: Array[Vector4] = []
	for c: Color in ZONE_COLORS:
		zones.append(Vector4(c.r, c.g, c.b, 1.0))
	mat.set_shader_parameter("zone_colors", zones)
	_apply_textures(mat)
	terrain.size = map.size
	terrain.queue_redraw()
	queue_redraw()


func set_show_zones(on: bool) -> void:
	(terrain.material as ShaderMaterial).set_shader_parameter("show_zones", on)


func _draw() -> void:
	if map:
		draw_rect(Rect2(-map.size * 2.0, map.size * 5.0), BACKGROUND)


## [0] = биом и зона (RGBA8, без сглаживания), [1] = высота (сглаженная).
func _build_data_images() -> Array[Image]:
	var grid := map.grid_size()
	var w := grid.x
	var h := grid.y
	var biome := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var height := Image.create(w, h, false, Image.FORMAT_L8)
	var sea := 0.0
	for r in map.regions:
		if r.is_water():
			sea = maxf(sea, r.height)
	var biome_px: Array[Color] = []
	var height_px: Array[Color] = []
	for r in map.regions:
		var idx := BIOME_ORDER.find(r.biome.id)
		biome_px.append(Color8(idx, r.zone + 1 if r.on_mainland else 0, 0, 255))
		# Вода ниже 0.35, суша от 0.35 до 1, горы заметно выше равнин.
		var elev := 0.0
		if r.is_water():
			elev = 0.35 * r.height / maxf(sea, 0.01)
		else:
			var land_h := (r.height - sea) / maxf(0.001, 1.0 - sea)
			elev = 0.35 + 0.65 * pow(land_h, 2.2)
		height_px.append(Color(elev, elev, elev))
	var ids := map.region_grid()
	for i in ids.size():
		biome.set_pixel(i % w, i / w, biome_px[ids[i]])
		height.set_pixel(i % w, i / w, height_px[ids[i]])
	# Размытие высоты: уменьшить и увеличить обратно с интерполяцией.
	var small := height.duplicate() as Image
	small.resize(maxi(1, w / 4), maxi(1, h / 4), Image.INTERPOLATE_BILINEAR)
	small.resize(w, h, Image.INTERPOLATE_CUBIC)
	return [biome, small]




func _apply_textures(mat: ShaderMaterial) -> void:
	var ok := true
	for uniform_name: String in GROUND_TEXTURES:
		var path: String = NATURE_TILES + GROUND_TEXTURES[uniform_name] + ".png"
		if not ResourceLoader.exists(path):
			ok = false
			break
		mat.set_shader_parameter(uniform_name, _with_mipmaps(load(path)))
	mat.set_shader_parameter("use_textures", ok)
	var tints: Array[Vector4] = []
	for i in 16:
		var c: Color = TEXTURE_TINTS.get(BIOME_ORDER[i] if i < BIOME_ORDER.size() else "", Color.WHITE)
		tints.append(Vector4(c.r, c.g, c.b, 1.0))
	mat.set_shader_parameter("tex_tint", tints)


## Плитки импортируются без mipmap, а при отдалении камеры без них земля рябит.
static var _mip_cache := {}

func _with_mipmaps(tex: Texture2D) -> Texture2D:
	if _mip_cache.has(tex.resource_path):
		return _mip_cache[tex.resource_path]
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	img.generate_mipmaps()
	var result := ImageTexture.create_from_image(img)
	_mip_cache[tex.resource_path] = result
	return result
