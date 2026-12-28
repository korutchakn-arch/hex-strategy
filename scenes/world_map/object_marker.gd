extends Node2D
## Слой 4, отображение. Что стоит у объекта захвата на карте мира: бойцы
## охраны, а после захвата флаг в цвете владельца. Читает MapObject.
## Картинки бойцов берутся из UnitDef (сейчас это прототипы, см. AI_CONTENT.md):
## замените sprite_body в .tres бойца, и на карте тоже встанет новый.

const PLAYER_COLORS := preload("res://scenes/world_map/squad_view.gd").PLAYER_COLORS
const SPRITE_SCALE := 0.36
const SPRITE_TINT := Color(0.86, 0.85, 0.82)
## Места бойцов вокруг объекта на экране (слева, справа, спереди).
const SPOTS := [Vector2(-31, 5), Vector2(31, 5), Vector2(-15, 14), Vector2(15, 14)]

var object: MapObject
var _time := 0.0
var _frame := -1


func setup(for_object: MapObject) -> void:
	object = for_object
	# На пиксель ближе к зрителю, чем значок объекта: рисуемся поверх него.
	position = Iso.to_screen(object.position) + Vector2(0, 1)
	_time = object.id * 0.37


func _process(delta: float) -> void:
	_time += delta
	var frame := int(_time * float(CharacterSheet.ANIMS["idle"]["fps"]))
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	if object == null:
		return
	if object.owner >= 0:
		_draw_flag(PLAYER_COLORS[object.owner % PLAYER_COLORS.size()])
	var guards := object.garrison.alive_units()
	for i in mini(guards.size(), SPOTS.size()):
		_draw_guard(guards[i], SPOTS[i])


func _draw_guard(unit: Unit, at: Vector2) -> void:
	var sheet := CharacterSheet.build(CharacterSheet.parts_for(unit))
	if sheet == null:
		draw_circle(at + Vector2(0, -8), 6.0, Color(0.7, 0.2, 0.18))
		return
	# Стойка туда-обратно: 0 1 2 1.
	var k: int = [0, 1, 2, 1][(_frame + int(at.x)) & 3]
	var dir := CharacterSheet.Dir.SW if at.x < 0.0 else CharacterSheet.Dir.SE
	var rect := Rect2(at - CharacterSheet.ANCHOR * SPRITE_SCALE, Vector2.ONE * CharacterSheet.FRAME * SPRITE_SCALE)
	draw_texture_rect_region(sheet, rect, CharacterSheet.region("idle", dir, k), SPRITE_TINT)


func _draw_flag(color: Color) -> void:
	var foot := Vector2(25, 2)
	var top := foot + Vector2(0, -46)
	draw_line(foot, top, Color(0.12, 0.1, 0.09), 3.5)
	draw_line(foot, top, Color(0.45, 0.36, 0.25), 2.0)
	var sway := 1.0 if _frame & 1 else -1.0
	var cloth := PackedVector2Array([top, top + Vector2(20, 3 + sway), top + Vector2(15, 8),
		top + Vector2(20, 14 + sway), top + Vector2(0, 14)])
	draw_colored_polygon(cloth, color)
	cloth.append(cloth[0])
	draw_polyline(cloth, Color(0.05, 0.05, 0.06), 1.2)
