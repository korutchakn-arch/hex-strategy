extends Node2D
## Слой 4, отображение. Отряд на карте мира: всадник со знаменем в цвете
## игрока. Позицию каждый кадр берёт из состояния Squad.

const TEX := preload("res://assets/dark_fantasy/squad.png")
const PLAYER_COLORS := [Color(0.35, 0.5, 0.8), Color(0.75, 0.2, 0.18),
	Color(0.8, 0.65, 0.25), Color(0.5, 0.32, 0.65)]

const SPRITE_SCALE := 1.35

var squad: Squad


func sync() -> void:
	position = Iso.to_screen(squad.position)
	queue_redraw()


func _draw() -> void:
	if squad == null:
		return
	var size := TEX.get_size()
	var origin := Vector2(-size.x * 0.5, -size.y + 3.0)
	# Тень и кольцо выбора.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.35))
	draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 32, PLAYER_COLORS[squad.owner % 4], 2.0, true)
	draw_set_transform(Vector2.ZERO)
	# Зеркалим фигурку, если отряд смотрит влево по экрану.
	var screen_dir := Iso.to_screen(squad.facing)
	var flip := -1.0 if screen_dir.x < 0.0 else 1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0) * SPRITE_SCALE)
	draw_texture(TEX, origin)
	# Флаг в цвете игрока поверх белого флага картинки.
	var flag := PackedVector2Array([Vector2(14, 5), Vector2(4, 7), Vector2(7, 11), Vector2(4, 15), Vector2(14, 14)])
	for i in flag.size():
		flag[i] += origin
	draw_colored_polygon(flag, PLAYER_COLORS[squad.owner % 4].darkened(0.1))
	draw_set_transform(Vector2.ZERO)
