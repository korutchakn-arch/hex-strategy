extends Node2D
## Слой 4, отображение. Караван на карте мира. Позицию берёт из Caravan.
## Картинка — временный прототип (см. AI_CONTENT.md): лист 4 кадра x 8
## направлений (порядок CharacterSheet.Dir), кадр 160 x 160.

const SHEET := preload("res://assets/prototype/caravan/caravan.png")
const PLAYER_COLORS := preload("res://scenes/world_map/squad_view.gd").PLAYER_COLORS
const SPRITE_SCALE := 0.42
const FRAMES := 4
const FPS := 8.0

var caravan: Caravan
var _time := 0.0
var _last_pos := Vector2.INF


func sync(delta: float) -> void:
	position = Iso.to_screen(caravan.position)
	# Стоит время — стоят и колёса.
	if caravan.position != _last_pos:
		_last_pos = caravan.position
		_time += delta
	queue_redraw()


func _draw() -> void:
	if caravan == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 32, Color(PLAYER_COLORS[caravan.owner % 4], 0.8), 1.5, true)
	draw_set_transform(Vector2.ZERO)
	var dir := CharacterSheet.dir_from_vector(Iso.to_screen(caravan.facing))
	var size := Vector2.ONE * CharacterSheet.FRAME
	var rect := Rect2(-CharacterSheet.ANCHOR * SPRITE_SCALE, size * SPRITE_SCALE)
	draw_texture_rect_region(SHEET, rect, Rect2(Vector2(int(_time * FPS) % FRAMES, dir) * size, size))
