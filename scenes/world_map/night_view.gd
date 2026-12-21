extends Node2D
## Слой 4, отображение. Смена суток на карте мира: рисует поверх земли
## и построек прямоугольник с шейдером night.gdshader, который умножает
## картинку на цвет освещения. Узел лежит в координатах карты (как туман),
## прямоугольник с запасом шире карты, чтобы края экрана тоже темнели.

const SHADER := preload("res://scenes/world_map/night.gdshader")
const MARGIN := 2000.0
const MAX_LIGHTS := 8

var _rect := Rect2()
var _material: ShaderMaterial


func _ready() -> void:
	transform = Iso.transform()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material = _material


func set_map(map: WorldMap) -> void:
	_rect = Rect2(Vector2(-MARGIN, -MARGIN), map.size + Vector2(MARGIN, MARGIN) * 2.0)
	queue_redraw()


## Огни построек: массив Vector3 (x, y на карте, радиус).
func set_lights(points: Array) -> void:
	var arr := PackedVector3Array()
	for p: Vector3 in points:
		if arr.size() >= MAX_LIGHTS:
			break
		arr.append(p)
	arr.resize(MAX_LIGHTS)
	_material.set_shader_parameter("lights", arr)
	_material.set_shader_parameter("light_count", mini(points.size(), MAX_LIGHTS))


func set_light(ambient: Color, night: float, squad_pos: Vector2) -> void:
	_material.set_shader_parameter("ambient", Vector3(ambient.r, ambient.g, ambient.b))
	_material.set_shader_parameter("night", night)
	_material.set_shader_parameter("squad_pos", squad_pos)
	# Днём прямоугольник белый и ничего не меняет: не рисуем его вовсе.
	visible = ambient.get_luminance() < 0.995 or night > 0.001


func _draw() -> void:
	if _rect.size != Vector2.ZERO:
		draw_rect(_rect, Color.WHITE)
