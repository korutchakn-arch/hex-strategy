class_name UnitStatsPanel
extends PanelContainer
## Слой 4, отображение. Окно характеристик бойца: открывается правой кнопкой
## мыши по фигурке в бою. Показывает здоровье, броню, примерный урон и очки
## действий. Само ничего не меняет: только читает Battle и Unit.
##
## Подключение: сцена боя создаёт окно и вызывает attach(board, battle).
## Дальше окно само слушает ПКМ по полю (сигнал gui_input у BoardView).
##
## TODO (позже): блок перков бойца, см. README, раздел «Окно характеристик».

## Очки действий за ход по текущим правилам: 1 ОД на шаг, 1 ОД на удар.
## Когда в правилах появятся настоящие ОД, брать их из UnitDef/Unit.
const BASE_ACTION_POINTS := 2
const PANEL_WIDTH := 300.0
## Насколько правее фигурки встаёт окно.
const PAWN_GAP := 46.0

const GOLD := Color(0.85, 0.71, 0.35)
const GOLD_DIM := Color(0.45, 0.38, 0.22)
const TEXT := Color(0.9, 0.88, 0.82)
const TEXT_DIM := Color(0.62, 0.6, 0.55)
const BG := Color(0.08, 0.09, 0.11, 0.96)
const HP_COLOR := Color(0.78, 0.25, 0.25)
const ARMOR_COLOR := Color(0.6, 0.68, 0.78)
const DAMAGE_COLOR := Color(0.92, 0.62, 0.3)
const AP_COLOR := Color(0.95, 0.82, 0.35)

var battle: Battle
var board: BoardView
var unit: Unit

var _portrait: Control
var _portrait_pawn: Pawn
var _name_label: Label
var _side_label: Label
var _turn_tag: Label
var _hp_value: Label
var _hp_bar: _Bar
var _armor_value: Label
var _armor_note: Label
var _damage_value: Label
var _damage_note: Label
var _ap_value: Label
var _ap_pips: _Pips
var _ap_note: Label
## Снимок показанных значений: перерисовываем окно, только когда он меняется.
var _shown_key := ""


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	add_theme_stylebox_override("panel", make_window_style())
	_build()


## Подключает окно к полю боя: ПКМ по бойцу открывает окно, ПКМ мимо закрывает.
func attach(for_board: BoardView, for_battle: Battle) -> void:
	board = for_board
	battle = for_battle
	board.gui_input.connect(_on_board_input)


func show_unit(target: Unit) -> void:
	if target == null or not target.is_alive():
		close()
		return
	var reopened := not visible or target != unit
	unit = target
	_shown_key = ""
	_refresh()
	visible = true
	reset_size()
	_place_near_unit()
	if reopened:
		_play_open()


func close() -> void:
	visible = false
	unit = null


func _on_board_input(event: InputEvent) -> void:
	if battle == null:
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		# shown_unit_at: враги в тумане войны не открываются.
		var target := board.shown_unit_at(board.pick(event.position))
		if target != null:
			show_unit(target)
		else:
			close()
		accept_event()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible or battle == null:
		return
	if unit == null or not unit.is_alive() or BattleRules.is_finished(battle) \
			or board.shown_unit_at(unit.coord) != unit:  # ушёл в туман войны
		close()
		return
	_refresh()
	_place_near_unit()  # фигурка могла перепрыгнуть на другую клетку


# --- Данные -------------------------------------------------------------------

## Очки действий бойца: Vector2i(сейчас, максимум). Пока правила знают только
## «шаг + удар», поэтому у ходящего бойца после шага остаётся 1 ОД.
static func action_points(for_battle: Battle, for_unit: Unit) -> Vector2i:
	var max_ap := BASE_ACTION_POINTS
	if for_battle != null and for_battle.active_unit() == for_unit and for_battle.has_moved:
		return Vector2i(max_ap - 1, max_ap)
	return Vector2i(max_ap, max_ap)


## Примерный урон без учёта брони цели: тот же разброс, что в BattleRules.
static func base_damage_range(for_unit: Unit) -> Vector2i:
	return Vector2i(maxi(1, for_unit.def.attack - 1), maxi(1, for_unit.def.attack + 1))


## Сколько урона снимает броня с каждого удара (как в BattleRules).
static func armor_block(for_unit: Unit) -> int:
	return int(floor(float(maxi(0, for_unit.def.defense)) * 0.5))


func _refresh() -> void:
	var active := battle.active_unit()
	var ap := action_points(battle, unit)
	var key := "%d|%d|%d|%s|%d" % [unit.id, unit.hp, ap.x,
		str(active.id) if active != null else "-", unit.coord.x * 1000 + unit.coord.y]
	if key == _shown_key:
		return
	_shown_key = key

	var group := battle.group_of(unit)
	var is_player := group != null and group.controller == UnitGroup.Controller.PLAYER
	var side_color: Color = BoardView.SIDE_COLORS[(group.side if group != null else 0) % BoardView.SIDE_COLORS.size()]

	_name_label.text = unit.title()
	_side_label.text = "Ваш отряд" if is_player else "Противник"
	_side_label.add_theme_color_override("font_color", side_color.lightened(0.25))
	_turn_tag.visible = active == unit
	_update_portrait(side_color, is_player)

	# Здоровье.
	_hp_value.text = "%d / %d" % [unit.hp, unit.def.max_hp]
	_hp_bar.ratio = float(unit.hp) / float(maxi(1, unit.def.max_hp))

	# Броня.
	_armor_value.text = str(unit.def.defense)
	_armor_note.text = "снимает %d урона с каждого удара" % armor_block(unit)

	# Урон.
	var dmg := base_damage_range(unit)
	_damage_value.text = "%d–%d" % [dmg.x, dmg.y]
	_damage_note.text = "без учёта брони цели"
	if active != null and active != unit:
		var my_group := battle.group_of(unit)
		var active_group := battle.group_of(active)
		if my_group != null and active_group != null and my_group.side != active_group.side:
			var vs := BattleRules.preview_damage_range(unit, active)
			_damage_note.text = "против «%s»: %d–%d" % [active.def.display_name, vs.x, vs.y]

	# Очки действий.
	_ap_value.text = "%d / %d" % [ap.x, ap.y]
	_ap_pips.current = ap.x
	_ap_pips.total = ap.y
	_ap_note.text = "шаг до %d клеток · удар" % unit.def.speed


func _update_portrait(side_color: Color, is_player: bool) -> void:
	if _portrait_pawn != null:
		_portrait_pawn.queue_free()
	_portrait_pawn = Pawn.new()
	_portrait_pawn.setup(unit, side_color, 1.0 if is_player else -1.0)
	_portrait_pawn.scale = Vector2.ONE * 1.3
	_portrait_pawn.position = Vector2(_portrait.custom_minimum_size.x / 2.0,
		_portrait.custom_minimum_size.y - 8.0)
	_portrait.add_child(_portrait_pawn)


# --- Положение и анимация -----------------------------------------------------

## Ставит окно справа от фигурки (или слева, если справа не помещается).
func _place_near_unit() -> void:
	if board == null or unit == null:
		return
	# Слой с фигурками («World» — со сдвигом и масштабом камеры).
	var layer := board.get_node_or_null("World") as Node2D
	if layer == null:
		layer = board.get_node_or_null("Units") as Node2D
	if layer == null:
		return
	var anchor := layer.get_global_transform() * board.cell_to_local(unit.coord)
	var view := get_viewport_rect().size
	var panel_size := size
	var pos := anchor + Vector2(PAWN_GAP, -panel_size.y * 0.75)
	if pos.x + panel_size.x > view.x - 8.0:
		pos.x = anchor.x - PAWN_GAP - panel_size.x
	pos.x = clampf(pos.x, 8.0, maxf(8.0, view.x - panel_size.x - 8.0))
	pos.y = clampf(pos.y, 64.0, maxf(64.0, view.y - panel_size.y - 84.0))
	global_position = pos


func _play_open() -> void:
	pivot_offset = Vector2(0, size.y / 2.0)
	scale = Vector2(0.92, 0.92)
	modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, 0.1)


# --- Построение интерфейса ----------------------------------------------------

func _build() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	# Шапка: портрет, имя, сторона, крестик.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _portrait_style())
	header.add_child(frame)
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(84, 104)
	_portrait.clip_contents = true
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_portrait)

	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", 2)
	header.add_child(titles)
	_name_label = _label("", 24, GOLD)
	titles.add_child(_name_label)
	_side_label = _label("", 15, TEXT_DIM)
	titles.add_child(_side_label)
	_turn_tag = _label("Сейчас его ход", 13, AP_COLOR)
	titles.add_child(_turn_tag)

	var close_button := Button.new()
	close_button.text = "×"
	close_button.flat = true
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.add_theme_font_size_override("font_size", 22)
	close_button.add_theme_color_override("font_color", TEXT_DIM)
	close_button.add_theme_color_override("font_hover_color", GOLD)
	close_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	close_button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	close_button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	close_button.pressed.connect(close)
	header.add_child(close_button)

	root.add_child(_divider())

	# Строки характеристик.
	var hp_row := _stat_row(_StatIcon.Kind.HEART, HP_COLOR, "Здоровье")
	_hp_value = hp_row[1]
	root.add_child(hp_row[0])
	_hp_bar = _Bar.new()
	_hp_bar.custom_minimum_size = Vector2(0, 10)
	root.add_child(_indent(_hp_bar))

	var armor_row := _stat_row(_StatIcon.Kind.SHIELD, ARMOR_COLOR, "Броня")
	_armor_value = armor_row[1]
	root.add_child(armor_row[0])
	_armor_note = _label("", 13, TEXT_DIM)
	root.add_child(_indent(_armor_note))

	var damage_row := _stat_row(_StatIcon.Kind.SWORD, DAMAGE_COLOR, "Урон (примерно)")
	_damage_value = damage_row[1]
	root.add_child(damage_row[0])
	_damage_note = _label("", 13, TEXT_DIM)
	root.add_child(_indent(_damage_note))

	var ap_row := _stat_row(_StatIcon.Kind.BOLT, AP_COLOR, "Очки действий")
	_ap_value = ap_row[1]
	root.add_child(ap_row[0])
	var ap_line := HBoxContainer.new()
	ap_line.add_theme_constant_override("separation", 10)
	_ap_pips = _Pips.new()
	_ap_pips.custom_minimum_size = Vector2(44, 14)
	_ap_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ap_line.add_child(_ap_pips)
	_ap_note = _label("", 13, TEXT_DIM)
	ap_line.add_child(_ap_note)
	root.add_child(_indent(ap_line))

	root.add_child(_divider())
	var hint := _label("ПКМ по бойцу — характеристики · Esc — закрыть", 12, TEXT_DIM.darkened(0.2))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)


## Строка «иконка, название … значение». Возвращает [строка, метка значения].
func _stat_row(kind: int, color: Color, title: String) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon := _StatIcon.new()
	icon.kind = kind
	icon.color = color
	icon.custom_minimum_size = Vector2(22, 22)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var name_label := _label(title, 17, TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value := _label("", 19, color.lightened(0.15))
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return [row, value]


## Сдвигает подстроку под название характеристики (правее иконки).
func _indent(child: Control) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_top", -6)
	margin.add_child(child)
	return margin


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _divider() -> Control:
	var line := ColorRect.new()
	line.color = GOLD_DIM
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func make_window_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = BG
	style.border_color = GOLD_DIM
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(14)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 4)
	return style


func _portrait_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.2, 0.14)
	style.border_color = GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	return style


# --- Мелкие рисованные элементы ------------------------------------------------

## Иконка характеристики, нарисованная примитивами (без картинок и шрифтов).
class _StatIcon extends Control:
	enum Kind { HEART, SHIELD, SWORD, BOLT }
	var kind: int = Kind.HEART
	var color := Color.WHITE

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var c := size / 2.0
		var outline := Color(0, 0, 0, 0.6)
		match kind:
			Kind.HEART:
				var r := s * 0.26
				draw_circle(c + Vector2(-r * 0.95, -r * 0.4), r, color)
				draw_circle(c + Vector2(r * 0.95, -r * 0.4), r, color)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 1.9, -r * 0.15), c + Vector2(r * 1.9, -r * 0.15),
					c + Vector2(0, s * 0.45)]), color)
			Kind.SHIELD:
				var pts := PackedVector2Array([
					c + Vector2(-s * 0.4, -s * 0.42), c + Vector2(s * 0.4, -s * 0.42),
					c + Vector2(s * 0.36, s * 0.05), c + Vector2(0, s * 0.46),
					c + Vector2(-s * 0.36, s * 0.05)])
				draw_colored_polygon(pts, color)
				var line := pts.duplicate()
				line.append(pts[0])
				draw_polyline(line, outline, 1.2, true)
				draw_line(c + Vector2(0, -s * 0.36), c + Vector2(0, s * 0.36), color.darkened(0.35), 2.0)
			Kind.SWORD:
				var tip := c + Vector2(s * 0.4, -s * 0.4)
				var hilt := c + Vector2(-s * 0.2, s * 0.2)
				draw_line(hilt, tip, color.lightened(0.3), 3.0, true)
				draw_line(c + Vector2(-s * 0.36, s * 0.04), c + Vector2(-s * 0.04, s * 0.36), color, 3.0, true)
				draw_line(hilt, c + Vector2(-s * 0.42, s * 0.42), color.darkened(0.4), 3.0, true)
			Kind.BOLT:
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(s * 0.1, -s * 0.48), c + Vector2(-s * 0.3, s * 0.06),
					c + Vector2(-s * 0.02, s * 0.06), c + Vector2(-s * 0.12, s * 0.48),
					c + Vector2(s * 0.3, -s * 0.08), c + Vector2(s * 0.02, -s * 0.08)]), color)


## Полоска здоровья: зелёная, жёлтая или красная по остатку.
class _Bar extends Control:
	var ratio := 1.0:
		set(value):
			ratio = clampf(value, 0.0, 1.0)
			queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color(0, 0, 0, 0.55))
		var fill := Color(0.35, 0.8, 0.35)
		if ratio < 0.3:
			fill = Color(0.85, 0.3, 0.25)
		elif ratio < 0.6:
			fill = Color(0.9, 0.75, 0.3)
		var inner := rect.grow(-1.0)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * ratio, inner.size.y)), fill)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * ratio, inner.size.y * 0.4)), Color(1, 1, 1, 0.15))
		draw_rect(rect, Color(0.45, 0.38, 0.22), false, 1.0)


## Кружки очков действий: заполненные — доступные, пустые — потраченные.
class _Pips extends Control:
	var current := 0:
		set(value):
			current = value
			queue_redraw()
	var total := 0:
		set(value):
			total = value
			queue_redraw()

	func _draw() -> void:
		var r := size.y / 2.0 - 1.0
		for i in total:
			var center := Vector2(r + 1.0 + i * (r * 2.0 + 6.0), size.y / 2.0)
			if i < current:
				draw_circle(center, r, Color(0.95, 0.82, 0.35))
				draw_circle(center + Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.35))
			else:
				draw_arc(center, r - 0.5, 0, TAU, 20, Color(0.55, 0.5, 0.4), 1.5, true)
