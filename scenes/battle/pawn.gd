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

## Спрайт PVGames (если у бойца задан UnitDef.sprite_body). Иначе null,
## и фигурка рисуется как раньше (pawn_looks.gd).
## Масштаб кадра 160 x 160 в координатах фигурки (у неё самой scale 1.4).
const SPRITE_SCALE := 0.68
const SPRITE_STEP_TIME := 0.3
## Лёгкое затемнение под общий тон леса.
const SPRITE_TINT := Color(0.86, 0.85, 0.82)
var _sheet: Texture2D = null
var _anim := "idle"
var _anim_time := 0.0
var _dir: int = CharacterSheet.Dir.SE


func setup(for_unit: Unit, side_color: Color, face_dir: float) -> void:
	unit = for_unit
	color = side_color
	facing = face_dir
	scale = Vector2.ONE * FIGURE_SCALE
	if not unit.def.sprite_body.is_empty():
		_sheet = CharacterSheet.build(_sprite_parts())
	if _sheet != null:
		_dir = CharacterSheet.Dir.SE if face_dir > 0.0 else CharacterSheet.Dir.SW
		# Разная фаза стойки, чтобы отряд не дышал в унисон.
		_anim_time = randf() * 2.0
		set_process(true)
	else:
		set_process(false)


## Части пака на бойце снизу вверх: то, что за спиной, тело, доспех, лицо,
## волосы (если шлем их не закрывает), шлем, щит, оружие.
func _sprite_parts() -> PackedStringArray:
	var eq := unit.equipment
	var parts := PackedStringArray()
	var head := eq.item_in(ItemDef.Slot.HEAD)
	for slot in [ItemDef.Slot.OFF_HAND, ItemDef.Slot.MAIN_HAND]:
		var item := eq.item_in(slot)
		if item != null and item.sprite_back != "":
			parts.append(item.sprite_back)
	parts.append_array(unit.def.sprite_body)
	var armor := eq.item_in(ItemDef.Slot.BODY)
	if armor != null and armor.sprite_front != "":
		parts.append(armor.sprite_front)
	parts.append_array(unit.def.sprite_face)
	if unit.def.sprite_hair != "" and (head == null or not head.hides_hair):
		parts.append(unit.def.sprite_hair)
	for slot in [ItemDef.Slot.HEAD, ItemDef.Slot.OFF_HAND, ItemDef.Slot.MAIN_HAND]:
		var item := eq.item_in(slot)
		if item != null and item.sprite_front != "":
			parts.append(item.sprite_front)
	return parts


func _process(delta: float) -> void:
	_anim_time += delta
	queue_redraw()


func _play(anim: String) -> void:
	if _anim != anim:
		_anim = anim
		_anim_time = 0.0


func _anim_length(anim: String) -> float:
	return CharacterSheet.frame_count(anim) / float(CharacterSheet.ANIMS[anim]["fps"])


func _current_frame() -> int:
	var info: Dictionary = CharacterSheet.ANIMS[_anim]
	var n := CharacterSheet.frame_count(_anim)
	var k := int(_anim_time * float(info["fps"]))
	if not info["loop"]:
		return mini(k, n - 1)
	if _anim == "idle":
		# Стойка туда-обратно: 0 1 2 1, без рывка с последнего кадра на первый.
		var cycle := [0, 1, 2, 1]
		return cycle[k % cycle.size()]
	return k % n


## Повернуться лицом к точке (координаты родителя): например, к тому, кто бьёт.
func turn_to(point: Vector2) -> void:
	if absf(point.x - position.x) > 1.0:
		facing = signf(point.x - position.x)
	_face_towards(point)
	queue_redraw()


func _face_towards(target: Vector2) -> void:
	if _sheet != null and target.distance_to(position) > 1.0:
		_dir = CharacterSheet.dir_from_vector(target - position)


## Прыгает по точкам path (координаты родителя) по одной клетке за прыжок.
func hop_along(points: Array[Vector2]) -> void:
	for target in points:
		if absf(target.x - position.x) > 1.0:
			facing = signf(target.x - position.x)
		if _sheet != null:
			_face_towards(target)
			_play("walk")
			await _walk_to(target)
		else:
			await _hop_to(target)
	if _sheet != null:
		_play("idle")


## Спрайт идёт шагом, без прыжка.
func _walk_to(target: Vector2) -> void:
	var tween := create_tween()
	tween.tween_property(self, "position", target, SPRITE_STEP_TIME)
	await tween.finished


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
	if _sheet != null:
		_face_towards(target)
		_play("attack")
		var step := create_tween()
		step.tween_property(self, "position", home.lerp(target, 0.15), 0.2).set_delay(0.12)
		step.tween_property(self, "position", home, 0.2)
		await get_tree().create_timer(_anim_length("attack") + 0.05).timeout
		if step.is_running():
			await step.finished
		_play("idle")
		return
	var hit_point := home.lerp(target, 0.35)
	var tween := create_tween()
	tween.tween_property(self, "position", hit_point, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "position", home, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	queue_redraw()


## Реакция на удар: вспышка и короткая тряска.
func flinch() -> void:
	var home := position
	if _sheet != null:
		_play("hurt")
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(1.8, 0.6, 0.6), 0.05)
	for dx in [4.0, -4.0, 2.0, 0.0]:
		tween.tween_property(self, "position", home + Vector2(dx, 0), 0.04)
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)
	await tween.finished
	if _sheet != null:
		if _anim_time < _anim_length("hurt"):
			await get_tree().create_timer(_anim_length("hurt") - _anim_time).timeout
		_play("idle")
	queue_redraw()


## Фигурка падает набок и исчезает.
func fall_down() -> void:
	if _sheet != null:
		_play("death")
		var fade := create_tween()
		fade.tween_property(self, "modulate:a", 0.0, 0.4).set_delay(_anim_length("death") + 0.5)
		await fade.finished
		return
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
	if _sheet != null:
		_draw_sprite()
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


## Персонаж PVGames: тень нарисована в кадре, под ногами только кольцо.
## Тонкое кольцо цвета стороны всегда видно, чтобы свои и чужие различались.
func _draw_sprite() -> void:
	if selected:
		_ellipse_outline(Vector2.ZERO, 21.0, 8.5, Color(1.0, 0.85, 0.3), 2.0)
	elif targeted:
		_ellipse_outline(Vector2.ZERO, 21.0, 8.5, Color(0.95, 0.3, 0.3), 2.0)
	elif _anim != "death":
		_ellipse_outline(Vector2.ZERO, 17.0, 6.5, Color(color, 0.55), 1.4)
	var size := Vector2.ONE * CharacterSheet.FRAME * SPRITE_SCALE
	var rect := Rect2(-CharacterSheet.ANCHOR * SPRITE_SCALE, size)
	draw_texture_rect_region(_sheet, rect, CharacterSheet.region(_anim, _dir, _current_frame()), SPRITE_TINT)
	if _anim != "death":
		_draw_labels()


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
