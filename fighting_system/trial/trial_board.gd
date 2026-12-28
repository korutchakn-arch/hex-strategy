class_name FightTrialBoard
extends Control
## Поле пробы боевой системы. Только рисует Fight и отдаёт клики сигналами.
## Фигурки временные: их рисует PawnLooks, как запасных бойцов в основном бою.

signal cell_hovered(cell: Vector2i)
signal cell_clicked(cell: Vector2i)
signal cell_turned(cell: Vector2i)

const NOWHERE := Vector2i(999, 999)
const SQUASH := 0.72
const SIDE_COLORS := [Color(0.3, 0.52, 0.9), Color(0.82, 0.28, 0.26)]
const FRONT_COLOR := Color(0.45, 0.8, 0.45)
const BACK_COLOR := Color(0.95, 0.3, 0.25)

var fight: Fight
var hovered := NOWHERE
var reachable: Dictionary = {}
var targets: Dictionary = {}  # id -> true
## Путь, который пройдёт боец, если щёлкнуть сейчас.
var route: Array[Vector2i] = []
## Что показано сейчас. Отстаёт от fight, пока проигрываются события хода.
var _shown: Dictionary = {}  # id -> {pos, facing, hp, alpha}
var _floats: Array[Dictionary] = []
var _shots: Array[Dictionary] = []


func setup(for_fight: Fight) -> void:
	fight = for_fight
	_floats.clear()
	_shots.clear()
	hovered = NOWHERE
	sync()


## Показать состояние боя как есть.
func sync() -> void:
	_shown.clear()
	for f in fight.fighters:
		_shown[f.id] = {"pos": Vector2(cell_center(f.coord)), "facing": f.facing,
			"hp": f.hp, "armor": f.armor, "alpha": 1.0 if f.is_alive() else 0.0}
	queue_redraw()


func hex_size() -> float:
	return minf(size.x / 16.5, size.y / (14.0 * SQUASH + 1.4))


## Центр клетки относительно центра поля.
func cell_center(cell: Vector2i) -> Vector2:
	var p := Hex.to_pixel(cell, hex_size())
	return Vector2(p.x, p.y * SQUASH)


func _origin() -> Vector2:
	return size / 2.0 + Vector2(0, hex_size() * 0.5)


func cell_at(point: Vector2) -> Vector2i:
	var p := point - _origin()
	var cell := Hex.from_pixel(Vector2(p.x, p.y / SQUASH), hex_size())
	return cell if fight != null and fight.cells.has(cell) else NOWHERE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and fight != null:
		sync()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var cell := cell_at(event.position)
		if cell != hovered:
			hovered = cell
			cell_hovered.emit(cell)
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var cell := cell_at(event.position)
		if cell == NOWHERE:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			cell_clicked.emit(cell)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cell_turned.emit(cell)


# --- События хода ---

func play(event: Dictionary) -> void:
	match event["type"]:
		"step":
			var s: Dictionary = _shown[event["id"]]
			var tween := create_tween()
			tween.tween_method(func(p: Vector2) -> void:
				s["pos"] = p
				queue_redraw(), s["pos"], cell_center(event["to"]), 0.16)
			await tween.finished
		"hit":
			await _play_hit(event)
		"feint":
			_turn_to(event["id"], event["target"])
			_float(event["target"], FightTexts.of("feinted"), Color(0.95, 0.8, 0.4))
			await get_tree().create_timer(0.4).timeout
		"stamina":
			_float(event["id"], "+%d выносливости" % event["amount"], Color(0.5, 0.8, 1.0))
			await get_tree().create_timer(0.3).timeout
		"death":
			var s: Dictionary = _shown[event["id"]]
			var tween := create_tween()
			tween.tween_method(func(a: float) -> void:
				s["alpha"] = a
				queue_redraw(), 1.0, 0.0, 0.35)
			await tween.finished


func _play_hit(hit: Dictionary) -> void:
	_turn_to(hit["attacker"], hit["target"])
	var s: Dictionary = _shown[hit["attacker"]]
	var home: Vector2 = s["pos"]
	var there: Vector2 = _shown[hit["target"]]["pos"]
	var tween := create_tween()
	var put := func(p: Vector2) -> void:
		s["pos"] = p
		queue_redraw()
	if hit["ranged"]:
		var shot := {"at": home, "to": there}
		_shots.append(shot)
		tween.tween_method(func(k: float) -> void:
			shot["at"] = home.lerp(there, k)
			queue_redraw(), 0.0, 1.0, 0.2)
		tween.tween_callback(func() -> void: _shots.erase(shot))
	else:
		tween.tween_method(put, home, home.lerp(there, 0.4), 0.1)
	tween.tween_callback(func() -> void:
		var target: Dictionary = _shown[hit["target"]]
		target["hp"] = maxi(0, int(target["hp"]) - int(hit["damage"]))
		target["armor"] = int(target["armor"]) - int(hit["armor_damage"])
		var text := "−%d" % hit["damage"]
		if hit["shield_damage"] > 0:
			text = "%s −%d" % [FightTexts.of("shield"), hit["shield_damage"]]
		elif hit["armor_damage"] > 0:
			text = "%s −%d" % [FightTexts.of("armor"), hit["armor_damage"]] \
				+ (", −%d" % hit["damage"] if hit["damage"] > 0 else "")
		var color := Color(1.0, 0.45, 0.35)
		if hit["force"] == 0 and hit["shield_damage"] == 0:
			text = FightTexts.of(hit["defense"])
			color = Color(0.6, 0.95, 0.6)
		_float(hit["target"], text, color))
	if not hit["ranged"]:
		tween.tween_method(put, home.lerp(there, 0.4), home, 0.15)
	tween.tween_interval(0.25)
	await tween.finished


func _turn_to(id: int, target: int) -> void:
	_shown[id]["facing"] = FightingSystem.direction_to(
		fight.fighters[id].coord, fight.fighters[target].coord)


func _float(id: int, text: String, color: Color) -> void:
	var note := {"at": _shown[id]["pos"], "text": text, "color": color, "k": 0.0}
	_floats.append(note)
	var tween := create_tween()
	tween.tween_method(func(k: float) -> void:
		note["k"] = k
		queue_redraw(), 0.0, 1.0, 1.1)
	tween.tween_callback(func() -> void: _floats.erase(note))


# --- Рисование ---

func _face(center: Vector2, scale_by: float) -> PackedVector2Array:
	var points := Hex.corners(hex_size() * scale_by)
	for i in points.size():
		points[i] = center + Vector2(points[i].x, points[i].y * SQUASH)
	return points


func _draw() -> void:
	if fight == null:
		return
	var origin := _origin()
	draw_set_transform(origin)
	for cell: Vector2i in fight.cells:
		var center := cell_center(cell)
		draw_colored_polygon(_face(center + Vector2(0, 6), 0.97), Color(0.09, 0.08, 0.07))
	for cell: Vector2i in fight.cells:
		var face := _face(cell_center(cell), 0.97)
		var color := Color(0.2, 0.21, 0.16) if (cell.x - cell.y) % 3 == 0 else Color(0.18, 0.19, 0.15)
		if fight.blocked.has(cell):
			color = Color(0.36, 0.35, 0.33)
		elif reachable.has(cell):
			color = color.lerp(Color(0.45, 0.65, 0.9), 0.35)
		if cell == hovered:
			color = color.lightened(0.16)
		draw_colored_polygon(face, color)
		face.append(face[0])
		draw_polyline(face, Color(0.784, 0.663, 0.431, 0.18), 1.2, true)

	if not route.is_empty() and fight.active() != null:
		var points := PackedVector2Array([_shown[fight.active().id]["pos"]])
		for cell in route:
			points.append(cell_center(cell))
			draw_circle(points[-1], 5.0, Color(1.0, 0.85, 0.3, 0.9))
		draw_polyline(points, Color(1.0, 0.85, 0.3, 0.9), 3.0, true)

	var order: Array = fight.fighters.filter(func(f: Fighter) -> bool: return _shown[f.id]["alpha"] > 0.0)
	order.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		return _shown[a.id]["pos"].y < _shown[b.id]["pos"].y)
	for f: Fighter in order:
		_draw_arcs(f)
	for f: Fighter in order:
		_draw_fighter(f, origin)

	draw_set_transform(origin)
	for shot in _shots:
		var way: Vector2 = (shot["to"] - shot["at"]).normalized() * 9.0
		var middle: Vector2 = shot["at"] + Vector2(0, -hex_size() * 0.7)
		draw_line(middle - way, middle + way, Color(0.93, 0.9, 0.8), 3.0, true)
	var font := get_theme_default_font()
	for note in _floats:
		var k: float = note["k"]
		var at: Vector2 = note["at"] + Vector2(-90, -hex_size() * (1.5 + 0.7 * k))
		var alpha := 1.0 - maxf(0.0, k - 0.6) / 0.4
		draw_string_outline(font, at, note["text"], HORIZONTAL_ALIGNMENT_CENTER, 180, 20, 6, Color(0, 0, 0, alpha))
		draw_string(font, at, note["text"], HORIZONTAL_ALIGNMENT_CENTER, 180, 20, Color(note["color"], alpha))
	draw_set_transform(Vector2.ZERO)


## Красное ребро клетки — спина, оттуда удар не отбить. Стрелка — взгляд.
func _draw_arcs(f: Fighter) -> void:
	var s: Dictionary = _shown[f.id]
	var center: Vector2 = s["pos"]
	var face := _face(center, 0.86)
	if fight.active() == f:
		draw_colored_polygon(face, Color(1.0, 0.85, 0.3, 0.25))
	elif targets.has(f.id):
		draw_colored_polygon(face, Color(1.0, 0.25, 0.2, 0.35))
	for edge in 6:
		# Ребро i смотрит под углом 60° * i вниз, а направления идут вверх.
		var back := absi((6 - edge) % 6 - int(s["facing"])) == 3
		draw_line(face[edge], face[(edge + 1) % 6], Color(BACK_COLOR if back else FRONT_COLOR, s["alpha"]), 3.0, true)
	var ahead := Hex.to_pixel(Hex.DIRECTIONS[s["facing"]], 1.0).normalized() * hex_size()
	var tip := center + Vector2(ahead.x, ahead.y * SQUASH) * 1.02
	var base := center + Vector2(ahead.x, ahead.y * SQUASH) * 0.76
	var across := (tip - base).orthogonal().normalized() * hex_size() * 0.16
	draw_colored_polygon(PackedVector2Array([tip, base + across, base - across]),
		Color(FRONT_COLOR.lightened(0.3), s["alpha"]))


## Оружие без своего предмета в игре рисуется просто: древко и наконечник.
func _draw_plain_weapon(w: FightGear) -> void:
	if w == null or w.item != null:
		return
	var hand := PawnLooks.MAIN_HAND
	if w.ranged:
		var bow := hand + Vector2(-7, 0)
		draw_arc(bow, 17.0, -1.1, 1.1, 14, Color(0.5, 0.33, 0.18), 2.6, true)
		var tip := Vector2(cos(1.1), sin(1.1)) * 17.0
		draw_line(bow + tip, bow + Vector2(tip.x, -tip.y), Color(0.85, 0.82, 0.74), 1.0, true)
		return
	var wood := Color(0.42, 0.28, 0.17)
	var steel := Color(0.72, 0.74, 0.78)
	if w.trick == FightGear.Trick.GAP:
		draw_line(hand, hand + Vector2(1, -27), steel, 1.6, true)
		draw_arc(hand + Vector2(0, -2), 3.0, PI, TAU, 8, steel.darkened(0.2), 1.5, true)
		return
	var top := hand + Vector2(1, -31 if w.reach > 1 else -20)
	draw_line(hand + Vector2(0, 16 if w.reach > 1 else 5), top, wood, 2.6, true)
	match w.trick:
		FightGear.Trick.CRUSH:
			draw_rect(Rect2(top + Vector2(-7, -5), Vector2(14, 9)), steel.darkened(0.2))
		FightGear.Trick.HOOK:
			draw_colored_polygon(PackedVector2Array([top + Vector2(0, 2), top + Vector2(9, -2),
				top + Vector2(9, 11), top + Vector2(0, 8)]), steel)
			draw_line(top + Vector2(0, 5), top + Vector2(-6, 8), steel, 2.0, true)
	if w.reach > 1:
		draw_colored_polygon(PackedVector2Array([top + Vector2(-3, 1), top + Vector2(0, -10),
			top + Vector2(3, 1)]), steel)


func _draw_fighter(f: Fighter, origin: Vector2) -> void:
	var s: Dictionary = _shown[f.id]
	var color: Color = SIDE_COLORS[f.side % 2]
	var k := hex_size() / 34.0
	var ahead := Hex.to_pixel(Hex.DIRECTIONS[s["facing"]], 1.0).x
	var mirror := -1.0 if ahead < 0.0 else 1.0
	var at: Vector2 = origin + s["pos"] + Vector2(0, 4)
	draw_set_transform(at, 0.0, Vector2(k * mirror, k))
	PawnLooks.draw_stand(self, color)
	PawnLooks.draw_body(self, "human")
	var items := {}
	for g in f.def.gear:
		if g.item != null and (g.damage == 0 or g == FightStats.weapon(f.def)):
			items[g.item.slot] = g.item
	PawnLooks.draw_item(self, items.get(ItemDef.Slot.BODY), color)
	PawnLooks.draw_item(self, items.get(ItemDef.Slot.OFF_HAND), color)
	PawnLooks.draw_head(self, "human")
	PawnLooks.draw_item(self, items.get(ItemDef.Slot.HEAD), color)
	PawnLooks.draw_item(self, items.get(ItemDef.Slot.MAIN_HAND), color)
	_draw_plain_weapon(FightStats.weapon(f.def))
	PawnLooks.draw_main_arm(self, "human", Color.WHITE, false)
	draw_set_transform(at, 0.0, Vector2(k, k))
	var ratio := float(s["hp"]) / FightStats.max_hp(f.def)
	draw_rect(Rect2(-17, -67, 34, 5), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(-16, -66, 32 * ratio, 3), Color(0.4, 0.85, 0.4))
	if FightStats.max_armor(f.def) > 0:
		draw_rect(Rect2(-17, -72, 34, 5), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(-16, -71, 32.0 * int(s["armor"]) / FightStats.max_armor(f.def), 3), Color(0.72, 0.76, 0.82))
