class_name PawnLooks
extends RefCounted
## Слой 4, отображение. Рисунки для пешки: «голое» тело (человек, скелет)
## и предметы экипировки поверх него. Всё процедурное, без текстур.
##
## Pawn рисует слоями: подставка → тело → доспех (BODY) → щит (OFF_HAND)
## → голова → шлем (HEAD) → оружие (MAIN_HAND) → рука, которая его держит.
## Какой рисунок взять, решает поле ItemDef.look / UnitDef.body.
## Новый предмет: .tres в data/items/ + ветка в draw_item() и функция рисунка.
## Когда появятся спрайты художника, достаточно заменить функции здесь.
##
## Координаты: (0, 0) — центр подставки, фигурка смотрит вправо (+x),
## Pawn сам отражает её, когда боец смотрит влево.

const OUTLINE := Color(0, 0, 0, 0.55)
const SKIN := Color(0.9, 0.77, 0.63)
const HAIR := Color(0.24, 0.17, 0.11)
const SHIRT := Color(0.58, 0.52, 0.42)
const TROUSERS := Color(0.29, 0.25, 0.21)
const BOOTS := Color(0.16, 0.12, 0.09)
const BONE := Color(0.84, 0.81, 0.71)
const BONE_DARK := Color(0.5, 0.47, 0.4)
const WOOD := Color(0.42, 0.3, 0.18)

## Где у фигурки руки и голова. Предметы рисуются относительно этих точек.
const MAIN_HAND := Vector2(12, -21)
const OFF_HAND := Vector2(-9, -26)
const HEAD := Vector2(1, -45)
const HEAD_R := 7.5
const SHOULDER_MAIN := Vector2(6, -35)


# --- Подставка ------------------------------------------------------------------

## Деревянный диск, бок подставки покрашен в цвет стороны (как у настольных
## миниатюр): свои и чужие различаются даже без доспехов.
static func draw_stand(ci: CanvasItem, side_color: Color) -> void:
	var rim := side_color.darkened(0.25)
	_ellipse(ci, Vector2(0, 0), 16.0, 6.0, rim.darkened(0.3))
	ci.draw_rect(Rect2(-16, -4, 32, 4), rim)
	_ellipse(ci, Vector2(0, -4), 16.0, 6.0, WOOD)
	_ellipse_outline(ci, Vector2(0, -4), 16.0, 6.0, OUTLINE, 1.0)
	_ellipse_outline(ci, Vector2(0, -4), 12.5, 4.5, WOOD.darkened(0.2), 1.0)


# --- Тело -----------------------------------------------------------------------

## Ноги и туловище без экипировки.
static func draw_body(ci: CanvasItem, body: String) -> void:
	match body:
		"skeleton":
			_skeleton_body(ci)
		_:
			_human_body(ci)


static func draw_head(ci: CanvasItem, body: String) -> void:
	match body:
		"skeleton":
			_skull(ci)
		_:
			_human_head(ci)


## Рука, держащая оружие: рисуется последней, поверх рукояти.
## sleeve — цвет рукава (доспеха), если он есть.
static func draw_main_arm(ci: CanvasItem, body: String, sleeve: Color, has_sleeve: bool) -> void:
	if body == "skeleton":
		ci.draw_line(SHOULDER_MAIN, MAIN_HAND + Vector2(-1, -2), BONE_DARK, 3.2)
		ci.draw_line(SHOULDER_MAIN, MAIN_HAND + Vector2(-1, -2), BONE, 2.0)
		ci.draw_circle(MAIN_HAND, 2.3, BONE)
		ci.draw_arc(MAIN_HAND, 2.3, 0, TAU, 10, OUTLINE, 0.8)
		return
	var c := sleeve if has_sleeve else SHIRT
	ci.draw_line(SHOULDER_MAIN, MAIN_HAND + Vector2(-1, -2), c.darkened(0.35), 5.0)
	ci.draw_line(SHOULDER_MAIN, MAIN_HAND + Vector2(-1, -2), c, 3.6)
	ci.draw_circle(MAIN_HAND, 2.6, SKIN)
	ci.draw_arc(MAIN_HAND, 2.6, 0, TAU, 10, OUTLINE, 0.8)


static func _human_body(ci: CanvasItem) -> void:
	# Ноги в штанах и сапогах.
	ci.draw_rect(Rect2(-6, -16, 4, 12), TROUSERS)
	ci.draw_rect(Rect2(2, -16, 4, 12), TROUSERS)
	ci.draw_rect(Rect2(-7, -8, 5, 4), BOOTS)
	ci.draw_rect(Rect2(1, -8, 6, 4), BOOTS)
	# Льняная рубаха.
	var torso := PackedVector2Array([
		Vector2(-9, -14), Vector2(9, -14), Vector2(8, -37), Vector2(-8, -37)])
	_poly(ci, torso, SHIRT, 1.5)
	ci.draw_line(Vector2(-9, -19), Vector2(9, -19), BOOTS, 2.5)  # пояс
	# Дальняя рука (обычно её закрывает щит).
	ci.draw_line(Vector2(-6, -35), OFF_HAND + Vector2(1, 2), SHIRT.darkened(0.2), 3.4)
	ci.draw_circle(OFF_HAND + Vector2(1, 2), 2.3, SKIN.darkened(0.1))


static func _human_head(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(-2, -39, 5, 3), SKIN.darkened(0.15))  # шея
	ci.draw_circle(HEAD, HEAD_R, SKIN)
	# Волосы на затылке и макушке.
	ci.draw_arc(HEAD + Vector2(-0.5, -0.5), HEAD_R - 1.0, PI * 0.55, PI * 1.6, 12, HAIR, 3.0)
	ci.draw_arc(HEAD, HEAD_R, 0, TAU, 20, OUTLINE, 1.2)
	ci.draw_circle(HEAD + Vector2(3.5, 0.5), 1.2, Color(0.1, 0.1, 0.1))  # глаз
	ci.draw_line(HEAD + Vector2(7.2, 0.5), HEAD + Vector2(8.6, 2.5), SKIN.darkened(0.25), 1.4)  # нос
	ci.draw_circle(HEAD + Vector2(-1.5, 1.0), 1.5, SKIN.darkened(0.15))  # ухо


static func _skeleton_body(ci: CanvasItem) -> void:
	# Ноги-кости с коленями и ступнями.
	for x in [-4.0, 4.0]:
		ci.draw_line(Vector2(x, -15), Vector2(x, -5), BONE_DARK, 3.2)
		ci.draw_line(Vector2(x, -15), Vector2(x, -5), BONE, 2.0)
		ci.draw_circle(Vector2(x, -10), 1.6, BONE)
		_ellipse(ci, Vector2(x + 1.5, -4.5), 3.0, 1.4, BONE_DARK)
	# Таз.
	_poly(ci, PackedVector2Array([Vector2(-7, -17), Vector2(7, -17),
		Vector2(5, -13), Vector2(-5, -13)]), BONE, 1.0)
	# Позвоночник, ключицы и рёбра.
	ci.draw_line(Vector2(0, -16), Vector2(0, -38), BONE_DARK, 3.4)
	ci.draw_line(Vector2(0, -16), Vector2(0, -38), BONE, 2.0)
	ci.draw_line(Vector2(-8, -36), Vector2(8, -36), BONE, 2.2)
	for i in 4:
		var y := -33.0 + i * 3.8
		var w := 7.0 - i * 0.6
		var rib := PackedVector2Array([Vector2(-w, y + 1.5), Vector2(-w * 0.5, y - 0.5),
			Vector2(0, y), Vector2(w * 0.5, y - 0.5), Vector2(w, y + 1.5)])
		ci.draw_polyline(rib, BONE_DARK, 2.6)
		ci.draw_polyline(rib, BONE, 1.5)
	# Дальняя рука.
	ci.draw_line(Vector2(-6, -36), OFF_HAND + Vector2(1, 2), BONE_DARK, 2.4)
	ci.draw_circle(OFF_HAND + Vector2(1, 2), 1.8, BONE_DARK)


static func _skull(ci: CanvasItem) -> void:
	ci.draw_line(Vector2(0, -38), HEAD + Vector2(0, 4), BONE, 2.0)  # шейные позвонки
	ci.draw_circle(HEAD, HEAD_R - 0.5, BONE)
	ci.draw_arc(HEAD, HEAD_R - 0.5, 0, TAU, 20, OUTLINE, 1.2)
	# Челюсть с зубами.
	var jaw := Rect2(HEAD + Vector2(0.5, 3.5), Vector2(7, 3.2))
	ci.draw_rect(jaw, BONE)
	ci.draw_rect(jaw, OUTLINE, false, 0.8)
	for i in 3:
		var x := jaw.position.x + 2.0 + i * 2.0
		ci.draw_line(Vector2(x, jaw.position.y), Vector2(x, jaw.position.y + 1.8), OUTLINE, 0.7)
	# Пустая глазница и нос.
	ci.draw_circle(HEAD + Vector2(3.5, -0.5), 2.2, Color(0.06, 0.05, 0.05))
	ci.draw_circle(HEAD + Vector2(3.5, -0.5), 0.7, Color(0.75, 0.25, 0.15, 0.9))  # тлеющий огонёк
	ci.draw_colored_polygon(PackedVector2Array([HEAD + Vector2(6.0, 1.0),
		HEAD + Vector2(7.2, 3.0), HEAD + Vector2(5.4, 3.0)]), Color(0.1, 0.08, 0.07))


# --- Экипировка -----------------------------------------------------------------

## Рисует предмет в его слоте. side_color — цвет стороны для щитов и накидок.
static func draw_item(ci: CanvasItem, item: ItemDef, side_color: Color) -> void:
	if item == null:
		return
	var paint := side_color if item.shows_side_color else item.color
	match item.look:
		"mail_shirt":
			_mail_shirt(ci, item, paint)
		"tattered_tabard":
			_tattered_tabard(ci, item, paint)
		"nasal_helm":
			_nasal_helm(ci, item)
		"kettle_hat":
			_kettle_hat(ci, item)
		"round_shield":
			_round_shield(ci, item, paint, OFF_HAND)
		"cracked_shield":
			_cracked_shield(ci, item, paint, OFF_HAND)
		"arming_sword":
			_sword(ci, item, _hand_for(item))
		"rusty_axe":
			_axe(ci, item, _hand_for(item))
		_:
			# Неизвестный рисунок: заметный маркер в нужном месте.
			var at := HEAD if item.slot == ItemDef.Slot.HEAD else (
				OFF_HAND if item.slot == ItemDef.Slot.OFF_HAND else MAIN_HAND)
			ci.draw_circle(at, 4.0, Color(1, 0, 1))


## Оружие в левой руке (второе оружие) рисуется у левой кисти.
static func _hand_for(item: ItemDef) -> Vector2:
	return OFF_HAND + Vector2(0, 4) if item.slot == ItemDef.Slot.OFF_HAND else MAIN_HAND


static func _mail_shirt(ci: CanvasItem, item: ItemDef, tabard: Color) -> void:
	var mail := PackedVector2Array([
		Vector2(-10, -13), Vector2(10, -13), Vector2(9, -38), Vector2(-9, -38)])
	_poly(ci, mail, item.color, 1.5)
	# Кольца: мелкая решётка точек.
	var ring := item.color.darkened(0.35)
	for row in 7:
		var y := -36.0 + row * 3.3
		for col in 6:
			var x := -7.5 + col * 3.0 + (1.5 if row % 2 == 1 else 0.0)
			ci.draw_circle(Vector2(x, y), 0.7, ring)
	# Сюрко цвета стороны поверх кольчуги, с подолом между ног.
	var surcoat := PackedVector2Array([
		Vector2(-6, -36), Vector2(6, -36), Vector2(7, -15), Vector2(4, -9),
		Vector2(0, -12), Vector2(-4, -9), Vector2(-7, -15)])
	_poly(ci, surcoat, tabard, 1.2)
	ci.draw_line(Vector2(0, -34), Vector2(0, -21), tabard.lightened(0.25), 1.2)  # шов
	ci.draw_line(Vector2(-8, -19), Vector2(8, -19), item.trim_color, 2.6)  # пояс
	ci.draw_rect(Rect2(-1.5, -20.5, 3, 3), Color(0.7, 0.6, 0.3))  # пряжка


static func _tattered_tabard(ci: CanvasItem, item: ItemDef, side: Color) -> void:
	# Выцветшая ткань цвета стороны с рваным краем, рёбра видны над ней.
	var cloth := side.lerp(item.color, 0.35)
	var rag := PackedVector2Array([
		Vector2(-6, -30), Vector2(6, -31), Vector2(7, -20), Vector2(5, -14),
		Vector2(3.5, -17), Vector2(2, -11), Vector2(0, -16), Vector2(-2, -12),
		Vector2(-4, -16), Vector2(-6, -13), Vector2(-7, -21)])
	_poly(ci, rag, cloth, 1.1)
	ci.draw_line(Vector2(-6, -30), Vector2(-8, -36), cloth.darkened(0.2), 1.6)  # лямки
	ci.draw_line(Vector2(6, -31), Vector2(7, -36), cloth.darkened(0.2), 1.6)
	ci.draw_circle(Vector2(2, -24), 1.6, cloth.darkened(0.45))  # дыра
	ci.draw_line(Vector2(-7, -19), Vector2(7, -18), item.trim_color, 1.8)  # верёвка вместо пояса


static func _nasal_helm(ci: CanvasItem, item: ItemDef) -> void:
	var c := HEAD + Vector2(0, -0.8)
	var dome := _arc_points(c, HEAD_R + 1.0, PI, TAU, 14)
	_poly(ci, dome, item.color, 1.2)
	# Обод, наносник, блик.
	ci.draw_line(c + Vector2(-HEAD_R - 1.0, 0), c + Vector2(HEAD_R + 1.0, 0), item.trim_color, 2.4)
	ci.draw_rect(Rect2(c + Vector2(6.0, -0.5), Vector2(2.0, 6.5)), item.color.darkened(0.1))
	ci.draw_rect(Rect2(c + Vector2(6.0, -0.5), Vector2(2.0, 6.5)), OUTLINE, false, 0.7)
	ci.draw_arc(c, HEAD_R - 1.5, PI * 1.15, PI * 1.45, 6, item.color.lightened(0.45), 1.5)
	ci.draw_line(c + Vector2(0, -HEAD_R - 1.0), c + Vector2(0, -1), item.color.darkened(0.25), 1.0)


static func _kettle_hat(ci: CanvasItem, item: ItemDef) -> void:
	var c := HEAD + Vector2(0, -2.0)
	_ellipse(ci, c + Vector2(0, 0.5), 12.0, 2.8, item.trim_color)  # широкие поля
	_ellipse_outline(ci, c + Vector2(0, 0.5), 12.0, 2.8, OUTLINE, 1.0)
	var dome := _arc_points(c, HEAD_R, PI, TAU, 12)
	_poly(ci, dome, item.color, 1.2)
	# Пятна ржавчины.
	ci.draw_circle(c + Vector2(-2.5, -3.5), 1.4, item.color.darkened(0.35))
	ci.draw_circle(c + Vector2(2.5, -5.0), 1.0, item.color.lightened(0.2))
	ci.draw_circle(c + Vector2(-8.0, 0.6), 1.0, item.trim_color.darkened(0.4))


static func _round_shield(ci: CanvasItem, item: ItemDef, face: Color, at: Vector2) -> void:
	var rx := 8.5
	var ry := 10.5
	_ellipse(ci, at, rx, ry, item.color)  # дерево по краю
	_ellipse(ci, at, rx - 1.8, ry - 1.8, face)
	# Раскраска: светлый клин сверху, как на щитах наёмников.
	ci.draw_colored_polygon(PackedVector2Array([at, at + Vector2(-4.5, -7.5), at + Vector2(4.5, -7.5)]),
		face.lightened(0.2))
	_ellipse_outline(ci, at, rx, ry, item.trim_color.darkened(0.2), 1.6)
	_ellipse_outline(ci, at, rx + 0.6, ry + 0.6, OUTLINE, 1.0)
	ci.draw_circle(at, 2.6, item.trim_color)  # умбон
	ci.draw_circle(at + Vector2(-0.7, -0.7), 1.0, item.trim_color.lightened(0.4))


static func _cracked_shield(ci: CanvasItem, item: ItemDef, face: Color, at: Vector2) -> void:
	var o := at + Vector2(-0.5, 0)
	var heater := PackedVector2Array([
		o + Vector2(-7, -9), o + Vector2(7, -9), o + Vector2(7, 1),
		o + Vector2(0, 11), o + Vector2(-7, 1)])
	_poly(ci, heater, item.color, 1.4)
	# Полоса цвета стороны сверху, облезлая.
	ci.draw_colored_polygon(PackedVector2Array([o + Vector2(-6, -8), o + Vector2(6, -8),
		o + Vector2(6, -3), o + Vector2(-6, -3)]), face.lerp(item.color, 0.3))
	var rim := heater.duplicate()
	rim.append(rim[0])
	ci.draw_polyline(rim, item.trim_color, 1.6)
	# Трещина через всё поле.
	ci.draw_polyline(PackedVector2Array([o + Vector2(-2, -9), o + Vector2(0, -4),
		o + Vector2(-1.5, 0), o + Vector2(1, 4), o + Vector2(0, 8)]), Color(0.08, 0.06, 0.05), 1.3)


static func _sword(ci: CanvasItem, item: ItemDef, hand: Vector2) -> void:
	var guard_y := hand.y - 3.5
	var tip := Vector2(hand.x, hand.y - 39)
	# Клинок с остриём и долом.
	var blade := PackedVector2Array([
		Vector2(hand.x - 1.6, guard_y), Vector2(hand.x + 1.6, guard_y),
		Vector2(hand.x + 1.4, tip.y + 4), tip, Vector2(hand.x - 1.4, tip.y + 4)])
	_poly(ci, blade, item.color, 1.0)
	ci.draw_line(Vector2(hand.x, guard_y - 1), Vector2(hand.x, tip.y + 6), item.color.lightened(0.35), 0.8)
	# Рукоять, крестовина, навершие.
	ci.draw_line(Vector2(hand.x, guard_y), Vector2(hand.x, hand.y + 3), item.trim_color, 2.4)
	ci.draw_line(Vector2(hand.x - 5, guard_y), Vector2(hand.x + 5, guard_y), item.color.darkened(0.35), 2.4)
	ci.draw_circle(Vector2(hand.x, hand.y + 4), 1.8, item.color.darkened(0.25))


static func _axe(ci: CanvasItem, item: ItemDef, hand: Vector2) -> void:
	var top := Vector2(hand.x, hand.y - 34)
	# Топорище.
	ci.draw_line(Vector2(hand.x, hand.y + 6), top, item.trim_color.darkened(0.3), 3.2)
	ci.draw_line(Vector2(hand.x, hand.y + 6), top, item.trim_color, 2.0)
	# Бородатое лезвие вперёд, с зазубринами по кромке.
	var head := PackedVector2Array([
		top + Vector2(0, -1.5), top + Vector2(4, -1.5), top + Vector2(8.5, -6),
		top + Vector2(10.5, -1), top + Vector2(9.5, 2), top + Vector2(10.5, 5),
		top + Vector2(8.5, 9.5), top + Vector2(4.5, 4.5), top + Vector2(0, 4.5)])
	_poly(ci, head, item.color, 1.0)
	ci.draw_line(top + Vector2(8.8, -5), top + Vector2(10, -1), item.color.lightened(0.3), 0.9)
	ci.draw_line(top + Vector2(10, 5), top + Vector2(8.6, 8.5), item.color.lightened(0.3), 0.9)
	ci.draw_circle(top + Vector2(5, 1.5), 1.2, item.color.darkened(0.4))  # ржавчина


# --- Примитивы ------------------------------------------------------------------

static func _poly(ci: CanvasItem, points: PackedVector2Array, c: Color, outline_width: float) -> void:
	ci.draw_colored_polygon(points, c)
	var closed := points.duplicate()
	closed.append(points[0])
	ci.draw_polyline(closed, OUTLINE, outline_width)


static func _arc_points(center: Vector2, r: float, from: float, to: float, steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in steps + 1:
		var a := lerpf(from, to, float(i) / steps)
		points.append(center + Vector2(cos(a), sin(a)) * r)
	return points


static func _ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, c: Color) -> void:
	ci.draw_colored_polygon(_ellipse_points(center, rx, ry), c)


static func _ellipse_outline(ci: CanvasItem, center: Vector2, rx: float, ry: float, c: Color, width: float) -> void:
	var points := _ellipse_points(center, rx, ry)
	points.append(points[0])
	ci.draw_polyline(points, c, width, true)


static func _ellipse_points(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return points
