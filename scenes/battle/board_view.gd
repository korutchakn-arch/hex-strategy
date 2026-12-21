class_name BoardView
extends Control
## Слой 4, отображение. Поле боя в изометрии: шестиугольная сетка сплющена
## по вертикали, у клеток есть толщина, а бойцы стоят на клетках фигурками
## (Pawn), прыгают между ними и сортируются по глубине: ближние к камере
## перекрывают дальних. Деревья и валуны сортируются вместе с бойцами,
## ветки и трава лежат на земле под ними.
##
## Поле большое (32 x 32), поэтому есть камера: WASD/стрелки или зажатая
## средняя кнопка мыши — сдвиг, колесо — масштаб (правая свободна).
##
## Туман войны: поле показывается глазами стороны viewer_side (игрока).
## Неразведанные клетки почти чёрные и без объектов, разведанные, но не видимые
## сейчас — притушены, вражеские фигурки вне обзора скрыты. F2 — показать всё (отладка).
##
## Ничего не решает: сцена боя говорит, что подсветить и что анимировать,
## а клики отдаёт обратно сигналом cell_clicked.

signal cell_hovered(cell: Vector2i)
signal cell_clicked(cell: Vector2i)

const HEX_SIZE := 42.0
## Насколько сплющено поле по вертикали: 1.0 — вид сверху, меньше — камера ниже.
const ISO_SQUASH := 0.58
const TILE_DEPTH := 9.0
const OFF_BOARD := Vector2i(9999, 9999)
const SIDE_COLORS := [Color(0.3, 0.52, 0.9), Color(0.82, 0.28, 0.26)]

const ZOOM_MIN := 0.45
const ZOOM_MAX := 1.6
const ZOOM_START := 0.85
const ZOOM_STEP := 1.12
## Скорость прокрутки клавишами, пикселей экрана в секунду.
const PAN_SPEED := 900.0

const FALLBACK_GRASS := Color(0.22, 0.24, 0.17)
const FALLBACK_EARTH := Color(0.17, 0.135, 0.1)
## Сетка как лёгкая гравировка: на стыках гексов только маленькие уголки
## тёмного золота, почти незаметные. Полный контур ярче — только там, где он
## нужен сейчас: клетки хода и атаки активного бойца и клетка под курсором.
## На клетках с деревьями и валунами сетки нет вовсе.
const GRID_GOLD := Color(0.784, 0.663, 0.431)  # #c8a96e
const GRID_TICK_ALPHA := 0.16
## Доля ребра, которую занимает уголок от каждой вершины.
const GRID_TICK_PART := 0.2
const GRID_FOCUS_ALPHA := 0.32
const HOVER_COLOR := Color(0.9, 0.78, 0.5, 0.85)
const TUFT_COLORS := [Color(0.3, 0.32, 0.2, 0.9), Color(0.27, 0.27, 0.17, 0.9), Color(0.34, 0.31, 0.19, 0.9)]
const REACH_TINT := Color(0.55, 0.75, 0.95, 0.24)
const ATTACK_TINT := Color(1.0, 0.3, 0.3, 0.35)
const ACTIVE_TINT := Color(1.0, 0.85, 0.3, 0.3)
const PATH_COLOR := Color(1.0, 0.93, 0.6, 0.9)
const ZONE_COLOR := Color(0.95, 0.38, 0.25, 0.95)
## Туман: неразведанная клетка и разведанная, но не видимая сейчас.
const FOG_UNKNOWN := Color(0.03, 0.035, 0.03, 0.86)
const FOG_REMEMBERED := Color(0.03, 0.04, 0.035, 0.55)
## Обесцвечивает только текстуры земли: у заливок цветом текстура белая,
## поэтому подсветка, сетка и туман не меняются.
const GROUND_SHADER := """
shader_type canvas_item;
uniform float saturation = 0.5;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float g = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(vec3(g), t.rgb, saturation), t.a) * COLOR;
}
"""

var battle: Battle
var hovered := OFF_BOARD
## Чьими глазами смотрим на поле (туман войны).
var viewer_side := 0
## Отладка: показать всё поле без тумана (F2).
var reveal_all := false

## Подсветка, которую задаёт сцена боя через set_highlights().
var _active: Unit = null
var _reachable: Dictionary = {}
var _attackable_ids: Dictionary = {}
var _path: Array[Vector2i] = []
## Клетки вражеской зоны контроля (Vector2i -> true): уход отсюда провоцирует удар.
var _zone: Dictionary = {}

var _pawns := {}  # Unit -> Pawn
var _tall_objects: Array[TerrainObjectView] = []
var _object_views: Array[TerrainObjectView] = []
var _world: Node2D
var _ground_layer: Node2D
var _units_layer: Node2D

var _palette: PackedColorArray = []
var _textures: Array[Texture2D] = []
var _ground_tint := Color.WHITE
var _tile_size := 240.0
var _earth := FALLBACK_EARTH
## Центр поля в координатах клеток (до масштаба) и камера.
var _field_center := Vector2.ZERO
var _field_rect := Rect2()
var _zoom := ZOOM_START
var _pan := Vector2.ZERO
var _dragging := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	clip_contents = true
	_world = Node2D.new()
	_world.name = "World"
	add_child(_world)
	# Ветки, камешки, трава: под бойцами.
	_ground_layer = Node2D.new()
	_ground_layer.name = "GroundObjects"
	_world.add_child(_ground_layer)
	# Бойцы, деревья и валуны: сортируются по глубине.
	_units_layer = Node2D.new()
	_units_layer.name = "Units"
	_units_layer.y_sort_enabled = true
	_world.add_child(_units_layer)
	resized.connect(_layout)


func setup(for_battle: Battle) -> void:
	battle = for_battle
	var def := BattlefieldDefs.for_terrain(battle.terrain)
	_palette = def.ground_colors
	_earth = def.earth_color
	_textures = def.ground_textures
	_ground_tint = def.ground_tint
	_tile_size = maxf(def.ground_tile_size, 1.0)
	if not _textures.is_empty():
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = GROUND_SHADER
		mat.set_shader_parameter("saturation", def.ground_saturation)
		material = mat

	# Границы поля, чтобы поставить камеру в центр и не дать увести её далеко.
	var first := true
	for cell: Vector2i in battle.cells:
		var p := cell_to_local(cell)
		if first:
			_field_rect = Rect2(p, Vector2.ZERO)
			first = false
		else:
			_field_rect = _field_rect.expand(p)
	_field_center = _field_rect.get_center()

	for cell: Vector2i in battle.objects:
		var obj: TerrainObjectDef = battle.objects[cell]
		var view := TerrainObjectView.new()
		view.setup(obj, cell)
		view.position = cell_to_local(cell)
		_object_views.append(view)
		if obj.blocks_movement:
			_units_layer.add_child(view)
			_tall_objects.append(view)
		else:
			_ground_layer.add_child(view)

	for group in battle.groups:
		var color: Color = SIDE_COLORS[group.side % SIDE_COLORS.size()]
		# Отряды смотрят друг на друга: игрок вправо, противник влево.
		var face := 1.0 if group.controller == UnitGroup.Controller.PLAYER else -1.0
		for unit in group.alive_units():
			var pawn := Pawn.new()
			pawn.setup(unit, color, face)
			pawn.position = cell_to_local(unit.coord)
			_units_layer.add_child(pawn)
			_pawns[unit] = pawn
	_layout()


## Что подсветить: кто ходит, куда можно дойти, кого можно атаковать
## и маршрут до клетки под курсором (path без стартовой клетки).
func set_highlights(active: Unit, reachable: Dictionary, attackable_ids: Dictionary,
		path: Array[Vector2i] = []) -> void:
	_active = active
	_reachable = reachable
	_attackable_ids = attackable_ids
	_path = path
	for unit: Unit in _pawns:
		var pawn: Pawn = _pawns[unit]
		pawn.selected = unit == active
		pawn.targeted = _attackable_ids.has(unit.id)
		pawn.queue_redraw()  # полоска здоровья могла измениться
	refresh_fog()


## Клетки вражеской зоны контроля для активного бойца игрока.
func set_zone(zone: Dictionary) -> void:
	_zone = zone
	queue_redraw()


# --- Анимации -------------------------------------------------------------------

## Боец прыгает по клеткам пути (без стартовой).
func animate_move(unit: Unit, path: Array[Vector2i]) -> void:
	var pawn: Pawn = _pawns.get(unit)
	if pawn == null:
		return
	var steps := path.duplicate()
	if steps.is_empty():
		steps.append(unit.coord)
	# По одной клетке: враг в тумане невидим и появляется, когда входит в обзор.
	for step in steps:
		pawn.visible = _unit_cell_visible(unit, step)
		await pawn.hop_along([cell_to_local(step)] as Array[Vector2])
	pawn.visible = _unit_cell_visible(unit, unit.coord)


## Выпад атакующего, реакция цели и, если она погибла, падение.
## face_attacker: цель поворачивается к нападающему. Для атаки по возможности
## false: боец уходит из зоны контроля и получает удар в спину, не оборачиваясь.
func animate_attack(attacker: Unit, target: Unit, killed: bool, face_attacker := true) -> void:
	var a: Pawn = _pawns.get(attacker)
	var t: Pawn = _pawns.get(target)
	if a == null or t == null:
		return
	if face_attacker:
		t.turn_to(a.position)
	await a.lunge_at(t.position)
	await t.flinch()
	if killed:
		await t.fall_down()
		_pawns.erase(target)
		t.queue_free()
	# Без sync(): удар бывает посреди хода (атака по возможности), и sync()
	# переставил бы идущего бойца сразу на конечную клетку. Сцена боя
	# вызывает sync() сама, когда все анимации хода закончились.


## Приводит фигурки в соответствие с состоянием: убирает погибших,
## ставит остальных на их клетки.
func sync() -> void:
	for unit: Unit in _pawns.keys():
		var pawn: Pawn = _pawns[unit]
		if not unit.is_alive():
			_pawns.erase(unit)
			pawn.queue_free()
		else:
			pawn.position = cell_to_local(unit.coord)
			pawn.queue_redraw()
	refresh_fog()


## Обновляет туман: какие фигурки и объекты видно и насколько они притушены.
func refresh_fog() -> void:
	if battle == null:
		return
	for unit: Unit in _pawns:
		(_pawns[unit] as Pawn).visible = _unit_cell_visible(unit, unit.coord)
	for view in _object_views:
		match _fog_state(view.cell):
			2:
				view.visible = true
				view.self_modulate = Color.WHITE
			1:
				view.visible = true
				view.self_modulate = Color(0.45, 0.47, 0.45)
			_:
				view.visible = false
	_update_fading()
	queue_redraw()


## Боец на клетке, если игрок его видит; null — клетка пуста или враг в тумане.
## Используйте вместо battle.unit_at() везде, где показываете что-то игроку.
func shown_unit_at(cell: Vector2i) -> Unit:
	if battle == null:
		return null
	var unit := battle.unit_at(cell)
	if unit != null and not _unit_cell_visible(unit, unit.coord):
		return null
	return unit


## 2 — клетку видно сейчас, 1 — видели раньше, 0 — не разведана.
func _fog_state(cell: Vector2i) -> int:
	if reveal_all:
		return 2
	if Vision.can_see(battle, viewer_side, cell):
		return 2
	var explored: Dictionary = battle.explored.get(viewer_side, {})
	return 1 if explored.has(cell) else 0


func _unit_cell_visible(unit: Unit, cell: Vector2i) -> bool:
	if reveal_all:
		return true
	var group := battle.group_of(unit)
	if group != null and group.side == viewer_side:
		return true
	return Vision.can_see(battle, viewer_side, cell)


## Деревья и валуны становятся полупрозрачными, если прямо за ними стоит
## боец или клетка под курсором, чтобы их не терять из виду.
func _update_fading() -> void:
	var points: Array[Vector2] = []
	for unit: Unit in _pawns:
		if (_pawns[unit] as Pawn).visible:
			points.append(cell_to_local(unit.coord))
	if hovered != OFF_BOARD:
		points.append(cell_to_local(hovered))
	var row_h := HEX_SIZE * 1.5 * ISO_SQUASH
	for view in _tall_objects:
		var hide := false
		for p in points:
			var d := p - view.position
			if d.y < -1.0 and d.y > -row_h * 2.6 and absf(d.x) < HEX_SIZE * 1.3:
				hide = true
				break
		view.faded = hide


# --- Координаты и камера --------------------------------------------------------

## Где на экране (в координатах этого Control) находится точка (0, 0) поля.
func board_origin() -> Vector2:
	return size / 2.0 + _pan - _field_center * _zoom


## Центр клетки относительно точки (0, 0) поля, без масштаба камеры
## (в координатах слоя бойцов).
func cell_to_local(cell: Vector2i) -> Vector2:
	var p := Hex.to_pixel(cell, HEX_SIZE)
	return Vector2(p.x, p.y * ISO_SQUASH)


## Клетка под точкой экрана (координаты этого Control), без учёта фигурок.
func screen_to_cell(point: Vector2) -> Vector2i:
	var p := (point - board_origin()) / _zoom
	return Hex.from_pixel(Vector2(p.x, p.y / ISO_SQUASH), HEX_SIZE)


## Навести камеру на клетку (например, на бойца, который сейчас ходит).
func focus_cell(cell: Vector2i) -> void:
	_pan = (_field_center - cell_to_local(cell)) * _zoom
	_clamp_pan()
	_layout()


func _layout() -> void:
	if _world:
		_world.position = board_origin()
		_world.scale = Vector2.ONE * _zoom
	queue_redraw()


## Не даём увести поле за экран: центр экрана всегда над полем.
func _clamp_pan() -> void:
	var half := _field_rect.size * 0.5 * _zoom
	_pan.x = clampf(_pan.x, -half.x, half.x)
	_pan.y = clampf(_pan.y, -half.y, half.y)


func _set_zoom(new_zoom: float, anchor: Vector2) -> void:
	new_zoom = clampf(new_zoom, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(new_zoom, _zoom):
		return
	# Точка поля под курсором остаётся под курсором.
	var world_point := (anchor - board_origin()) / _zoom
	_zoom = new_zoom
	_pan += anchor - (board_origin() + world_point * _zoom)
	_clamp_pan()
	_layout()


func _unhandled_key_input(event: InputEvent) -> void:
	if battle != null and event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_F2:
		reveal_all = not reveal_all
		refresh_fog()


func _process(delta: float) -> void:
	if battle == null:
		return
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x += 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x -= 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y -= 1
	if dir != Vector2.ZERO:
		_pan += dir.normalized() * PAN_SPEED * delta
		_clamp_pan()
		_layout()


# --- Ввод -------------------------------------------------------------------

## Клетка под курсором. Фигурки выше своих клеток, поэтому сначала
## проверяем их, начиная с ближних к камере.
func pick(point: Vector2) -> Vector2i:
	var local := (point - board_origin()) / _zoom
	var pawns: Array = _pawns.values()
	pawns.sort_custom(func(a: Pawn, b: Pawn) -> bool: return a.position.y > b.position.y)
	for pawn: Pawn in pawns:
		if pawn.visible and pawn.unit.is_alive() and pawn.hit_test(local):
			return pawn.unit.coord
	return screen_to_cell(point)


func _gui_input(event: InputEvent) -> void:
	if battle == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_set_zoom(_zoom * ZOOM_STEP, mb.position)
			_update_hover(mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_set_zoom(_zoom / ZOOM_STEP, mb.position)
			_update_hover(mb.position)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			cell_clicked.emit(pick(mb.position))
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			_pan += mm.relative
			_clamp_pan()
			_layout()
		_update_hover(mm.position)


func _update_hover(point: Vector2) -> void:
	var cell := pick(point)
	if not battle.has_cell(cell):
		cell = OFF_BOARD
	if cell != hovered:
		hovered = cell
		cell_hovered.emit(cell)
		_update_fading()
		queue_redraw()


# --- Отрисовка поля ---------------------------------------------------------------

func _draw() -> void:
	if battle == null:
		return
	draw_set_transform(board_origin(), 0.0, Vector2.ONE * _zoom)
	var top := _top_face()
	var side := _side_face()
	# Рисуем только то, что видно на экране (с запасом на толщину клеток).
	var view := Rect2(-board_origin() / _zoom, size / _zoom).grow(HEX_SIZE * 2.0)

	# Дальние ряды рисуются первыми, ближние перекрывают их бока.
	var cells: Array[Vector2i] = []
	for cell: Vector2i in battle.cells:
		if view.has_point(cell_to_local(cell)):
			cells.append(cell)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x)

	for cell in cells:
		var center := cell_to_local(cell)
		var face := _shift(top, center)
		var side_face := _shift(side, center)
		draw_colored_polygon(side_face, _earth.darkened(0.1 * float(_cell_hash(cell) % 3)))
		# Туман на боках здесь: ближние ряды потом закроют их своим верхом.
		match _fog_state(cell):
			0: draw_colored_polygon(side_face, FOG_UNKNOWN)
			1: draw_colored_polygon(side_face, FOG_REMEMBERED)
		if _textures.is_empty():
			var fill := _ground_color(cell)
			draw_colored_polygon(face, fill)
			_draw_tufts(cell, center, fill)
		else:
			_draw_textured_ground(cell, face)

	# Второй проход: подсветка, сетка и туман поверх всей земли, чтобы мягкие
	# края текстур соседей не закрывали линии сетки.
	for cell in cells:
		var center := cell_to_local(cell)
		var face := _shift(top, center)
		var unit_here := battle.unit_at(cell)
		var tint := Color.TRANSPARENT
		if unit_here != null and _attackable_ids.has(unit_here.id):
			tint = ATTACK_TINT
		elif _reachable.has(cell):
			tint = REACH_TINT
		elif _active != null and cell == _active.coord:
			tint = ACTIVE_TINT
		if tint.a > 0.0:
			if cell == hovered:
				tint.a += 0.2
			draw_colored_polygon(face, tint)

		_draw_grid(cell, face, tint.a > 0.0 or _zone.has(cell))

		# Вражеская зона контроля: красный пунктир внутри верхней грани клетки.
		if _zone.has(cell) and unit_here == null:
			var inner := top.duplicate()
			for i in inner.size():
				inner[i] = center + inner[i] * 0.78
			var zone_col := ZONE_COLOR if _reachable.has(cell) else ZONE_COLOR * Color(1, 1, 1, 0.55)
			for i in inner.size():
				draw_dashed_line(inner[i], inner[(i + 1) % inner.size()], zone_col, 1.6, 4.0, true)

		match _fog_state(cell):
			0:
				draw_colored_polygon(face, FOG_UNKNOWN)
			1:
				draw_colored_polygon(face, FOG_REMEMBERED)

	if hovered != OFF_BOARD:
		var border := _shift(top, cell_to_local(hovered))
		border.append(border[0])
		draw_polyline(border, HOVER_COLOR, 2.0, true)

	# Маршрут до клетки под курсором: точки на клетках пути.
	if _active != null and not _path.is_empty():
		var line := PackedVector2Array([cell_to_local(_active.coord)])
		for step in _path:
			line.append(cell_to_local(step))
		draw_polyline(line, PATH_COLOR, 3.0, true)
		for p in line.slice(1):
			draw_circle(p, 4.0, PATH_COLOR)
	draw_set_transform(Vector2.ZERO)


## Сетка клетки. Каждое ребро рисует одна клетка из двух соседних (иначе
## уголки ложатся дважды и становятся ярче): свободная, если вторая занята
## деревом или камнем, иначе та, что меньше по координатам.
func _draw_grid(cell: Vector2i, face: PackedVector2Array, focus: bool) -> void:
	if _is_blocked(cell):
		return
	if focus:
		var border := face.duplicate()
		border.append(border[0])
		draw_polyline(border, Color(GRID_GOLD, GRID_FOCUS_ALPHA), 1.4, true)
		return
	var tick := Color(GRID_GOLD, GRID_TICK_ALPHA)
	for i in face.size():
		var other: Vector2i = cell + _edge_neighbor(i)
		if battle.has_cell(other) and not _is_blocked(other):
			if other.y < cell.y or (other.y == cell.y and other.x < cell.x):
				continue
		var a := face[i]
		var b := face[(i + 1) % face.size()]
		draw_line(a, a.lerp(b, GRID_TICK_PART), tick, 1.3, true)
		draw_line(b, b.lerp(a, GRID_TICK_PART), tick, 1.3, true)


func _is_blocked(cell: Vector2i) -> bool:
	var obj: TerrainObjectDef = battle.objects.get(cell)
	return obj != null and obj.blocks_movement


## Верх клетки текстурой из пака. Координаты текстуры берутся от положения
## на поле, поэтому соседние клетки с одной текстурой сливаются без шва,
## а сплющивание по вертикали совпадает с наклоном камеры.
func _draw_textured_ground(cell: Vector2i, face: PackedVector2Array) -> void:
	var tex: Texture2D = _textures[clampi(int(battle.ground.get(cell, 0)), 0, _textures.size() - 1)]
	var uvs := PackedVector2Array()
	for p in face:
		uvs.append(Vector2(p.x, p.y / ISO_SQUASH) / _tile_size)
	var col := _ground_tint
	draw_polygon(face, PackedColorArray([col]), uvs, tex)
	# Мягкие края: у соседа с другой текстурой его текстура заходит к нам
	# полупрозрачным клином от общего ребра к центру, и граница не ступенькой.
	var index := int(battle.ground.get(cell, 0))
	var center := cell_to_local(cell)
	for i in face.size():
		var other: Vector2i = cell + _edge_neighbor(i)
		if not battle.has_cell(other):
			continue
		var other_index := int(battle.ground.get(other, index))
		if other_index == index:
			continue
		var other_tex: Texture2D = _textures[clampi(other_index, 0, _textures.size() - 1)]
		var a := face[i]
		var b := face[(i + 1) % face.size()]
		var tri := PackedVector2Array([a, b, center])
		var tri_uv := PackedVector2Array()
		for p in tri:
			tri_uv.append(Vector2(p.x, p.y / ISO_SQUASH) / _tile_size)
		var edge := Color(col, 0.5)
		draw_polygon(tri, PackedColorArray([edge, edge, Color(col, 0.0)]), tri_uv, other_tex)


var _edge_dirs: Array[Vector2i] = []

## Сосед через ребро i верхней грани (между углами i и i+1).
func _edge_neighbor(i: int) -> Vector2i:
	if _edge_dirs.is_empty():
		var top := _top_face()
		var origin := cell_to_local(Vector2i.ZERO)
		for k in top.size():
			var mid := (top[k] + top[(k + 1) % top.size()]) * 0.5
			var best := Hex.DIRECTIONS[0]
			var best_dot := -INF
			for d in Hex.DIRECTIONS:
				var dot := (cell_to_local(d) - origin).normalized().dot(mid.normalized())
				if dot > best_dot:
					best_dot = dot
					best = d
			_edge_dirs.append(best)
	return _edge_dirs[i]


func _ground_color(cell: Vector2i) -> Color:
	var base := FALLBACK_GRASS
	if not _palette.is_empty():
		base = _palette[clampi(int(battle.ground.get(cell, 0)), 0, _palette.size() - 1)]
	# Лёгкий разброс яркости, чтобы соседние клетки одного оттенка не сливались.
	var jitter := (float(_cell_hash(cell) % 7) - 3.0) * 0.006
	return Color(base.r + jitter, base.g + jitter, base.b + jitter)


## Короткие штрихи пожухлой травы на клетке, чтобы земля не была плоской.
func _draw_tufts(cell: Vector2i, center: Vector2, fill: Color) -> void:
	var h := _cell_hash(cell)
	var count := h % 4
	for i in count:
		var hx := ((h >> (4 + i * 5)) % 31) - 15
		var hy := ((h >> (6 + i * 4)) % 13) - 6
		var p := center + Vector2(hx, hy)
		var col: Color = TUFT_COLORS[(h >> i) % TUFT_COLORS.size()]
		col = col.lerp(fill, 0.35)
		draw_line(p, p + Vector2(-2.5, -5), col, 1.0)
		draw_line(p, p + Vector2(0.5, -6.5), col, 1.0)
		draw_line(p, p + Vector2(3, -4.5), col, 1.0)


func _cell_hash(cell: Vector2i) -> int:
	return absi(hash(cell) ^ battle.seed_value)


## Верхняя грань клетки: шестиугольник, сплющенный по вертикали.
func _top_face() -> PackedVector2Array:
	var points := Hex.corners(HEX_SIZE - 0.5)
	for i in points.size():
		points[i].y *= ISO_SQUASH
	return points


## Видимые бока клетки: полоса под нижними рёбрами высотой TILE_DEPTH.
## Углы Hex.corners: 1 — правый нижний, 2 — низ, 3 — левый нижний.
func _side_face() -> PackedVector2Array:
	var top := _top_face()
	var points := PackedVector2Array()
	for i in [1, 2, 3]:
		points.append(top[i])
	for i in [3, 2, 1]:
		points.append(top[i] + Vector2(0, TILE_DEPTH))
	return points


func _shift(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := points.duplicate()
	for i in result.size():
		result[i] += offset
	return result
