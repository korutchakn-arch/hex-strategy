class_name Pawn
extends Node2D
## Слой 4, отображение. Фигурка бойца на подставке, как пешка настольной игры.
## Внешний вид собирается из голой основы и надетой экипировки (см. _draw_figure).
## Точка (0, 0) — центр подставки, она стоит в центре клетки.
## Сама ничего не решает: позицию в бою хранит Unit, Pawn только показывает её
## и анимирует прыжки между клетками.

const HOP_TIME := 0.22
const HOP_HEIGHT := 16.0
const HEIGHT := 64.0
## Размер фигурки относительно рисунка в _draw_figure.
const FIGURE_SCALE := 1.4

var unit: Unit
var color := Color.WHITE
## 1 — смотрит вправо, -1 — влево.
var facing := 1.0
## Жёлтое кольцо: этот боец сейчас ходит.
var selected := false:
	set(value):
		selected = value
		queue_redraw()
## Красное кольцо: этого бойца можно атаковать.
var targeted := false:
	set(value):
		targeted = value
		queue_redraw()

## Высота над клеткой во время прыжка и сплющивание при приземлении.
var _lift := 0.0
var _squash := 0.0


func setup(for_unit: Unit, side_color: Color, face_dir: float) -> void:
	unit = for_unit
	color = side_color
	facing = face_dir
	scale = Vector2.ONE * FIGURE_SCALE


## Прыгает по точкам path (координаты родителя) по одной клетке за прыжок.
func hop_along(points: Array[Vector2]) -> void:
	for target in points:
		if absf(target.x - position.x) > 1.0:
			facing = signf(target.x - position.x)
		await _hop_to(target)


func _hop_to(target: Vector2) -> void:
	var start := position
	var tween := create_tween()
	tween.tween_method(func(k: float) -> void:
		position = start.lerp(target, k)
		_lift = sin(k * PI) * HOP_HEIGHT
		_squash = -0.08 * sin(k * PI)  # в полёте чуть вытягивается
		queue_redraw(), 0.0, 1.0, HOP_TIME).set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(s: float) -> void:
		_squash = s
		queue_redraw(), 0.18, 0.0, 0.1)
	await tween.finished
	_lift = 0.0
	_squash = 0.0
	queue_redraw()


## Выпад в сторону цели и возврат на место.
func lunge_at(target: Vector2) -> void:
	var home := position
	if absf(target.x - home.x) > 1.0:
		facing = signf(target.x - home.x)
	var hit_point := home.lerp(target, 0.35)
	var tween := create_tween()
	tween.tween_property(self, "position", hit_point, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "position", home, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	queue_redraw()


## Реакция на удар: вспышка и короткая тряска.
func flinch() -> void:
	var home := position
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(1.8, 0.6, 0.6), 0.05)
	for dx in [4.0, -4.0, 2.0, 0.0]:
		tween.tween_property(self, "position", home + Vector2(dx, 0), 0.04)
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)
	await tween.finished
	queue_redraw()


## Фигурка падает набок и исчезает.
func fall_down() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "rotation", -facing * PI / 2.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, 0.3).set_delay(0.3)
	await tween.finished


## Попадает ли точка (координаты родителя) в фигурку. Для выбора кликом.
func hit_test(point: Vector2) -> bool:
	var rect := Rect2(Vector2(-18, -HEIGHT + 4), Vector2(36, HEIGHT + 4))
	return Rect2(position + rect.position * scale, rect.size * scale).has_point(point)


func _draw() -> void:
	if unit == null:
		return
	# Тень остаётся на земле и уменьшается, когда фигурка в воздухе.
	var shadow_k := 1.0 - _lift / (HOP_HEIGHT * 3.0)
	_ellipse(Vector2.ZERO, 19.0 * shadow_k, 7.0 * shadow_k, Color(0, 0, 0, 0.35))

	if selected:
		_ellipse_outline(Vector2.ZERO, 23.0, 9.5, Color(1.0, 0.85, 0.3), 2.5)
	elif targeted:
		_ellipse_outline(Vector2.ZERO, 23.0, 9.5, Color(0.95, 0.3, 0.3), 2.5)

	draw_set_transform(Vector2(0, -_lift), 0.0, Vector2(facing * (1.0 + _squash * 0.6), 1.0 - _squash))
	_draw_figure()
	draw_set_transform(Vector2(0, -_lift), 0.0, Vector2(1.0 + _squash * 0.6, 1.0 - _squash))
	_draw_labels()
	draw_set_transform(Vector2.ZERO)


## Фигурка собирается слоями: голая основа (UnitDef.body) и надетые предметы
## (Unit.equipment). Сами рисунки — в pawn_looks.gd.
func _draw_figure() -> void:
	var body := unit.def.body
	var eq := unit.equipment
	PawnLooks.draw_stand(self, color)
	PawnLooks.draw_body(self, body)
	var armor := eq.item_in(ItemDef.Slot.BODY)
	PawnLooks.draw_item(self, armor, color)
	PawnLooks.draw_item(self, eq.item_in(ItemDef.Slot.OFF_HAND), color)
	PawnLooks.draw_head(self, body)
	PawnLooks.draw_item(self, eq.item_in(ItemDef.Slot.HEAD), color)
	PawnLooks.draw_item(self, eq.item_in(ItemDef.Slot.MAIN_HAND), color)
	# Рука поверх рукояти. Рукав — цвета доспеха; у скелета рукавов нет.
	var has_sleeve := armor != null and armor.look != "tattered_tabard"
	PawnLooks.draw_main_arm(self, body, armor.color if has_sleeve else Color.WHITE, has_sleeve)


func _draw_labels() -> void:
	# Полоска здоровья над головой.
	var ratio := clampf(float(unit.hp) / float(unit.def.max_hp), 0.0, 1.0)
	var bar := Rect2(-15, -HEIGHT - 4, 30, 4)
	draw_rect(bar.grow(1.0), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color(0.35, 0.85, 0.35))


func _ellipse(center: Vector2, rx: float, ry: float, c: Color) -> void:
	draw_colored_polygon(_ellipse_points(center, rx, ry), c)


func _ellipse_outline(center: Vector2, rx: float, ry: float, c: Color, width: float) -> void:
	var points := _ellipse_points(center, rx, ry)
	points.append(points[0])
	draw_polyline(points, c, width, true)


func _ellipse_points(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return points
