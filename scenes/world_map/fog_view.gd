extends Node2D
## Слой 4, отображение. Туман войны игрока поверх карты (изометрия).
## Форму текущего обзора считает шейдер по параметрам отряда, а память
## о разведанных регионах берётся из состояния FogOfWar.

@onready var rect: Node2D = $FogRect

var map: WorldMap
var player := 0
var _explored_image: Image
var _explored_texture: ImageTexture


func _ready() -> void:
	transform = Iso.transform()


func set_map(world_map: WorldMap, height_texture: Texture2D, noise: Texture2D) -> void:
	map = world_map
	var mat := rect.material as ShaderMaterial
	mat.set_shader_parameter("height_map", height_texture)
	mat.set_shader_parameter("detail_noise", noise)
	mat.set_shader_parameter("map_size", map.size)
	var grid := map.grid_size()
	_explored_image = Image.create(grid.x, grid.y, false, Image.FORMAT_L8)
	_explored_texture = ImageTexture.create_from_image(_explored_image)
	mat.set_shader_parameter("explored_map", _explored_texture)
	rect.size = map.size
	rect.queue_redraw()
	refresh_explored()


## Перерисовать память тумана (вызывать, когда разведаны новые регионы).
func refresh_explored() -> void:
	var fog := map.fog[player]
	var ids := map.region_grid()
	var data := PackedByteArray()
	data.resize(ids.size())
	for i in ids.size():
		data[i] = 255 if fog.explored[ids[i]] != 0 else 0
	var grid := map.grid_size()
	_explored_image.set_data(grid.x, grid.y, false, Image.FORMAT_L8, data)
	_explored_texture.update(_explored_image)


## Параметры обзора отряда передаются шейдеру каждый кадр.
func update_view(squad: Squad) -> void:
	var mat := rect.material as ShaderMaterial
	mat.set_shader_parameter("squad_pos", squad.position)
	mat.set_shader_parameter("facing", squad.facing)
	mat.set_shader_parameter("view_range", squad.vision_range)
	mat.set_shader_parameter("half_angle", deg_to_rad(squad.vision_angle_deg) * 0.5)
	mat.set_shader_parameter("near_radius", squad.vision_near)
