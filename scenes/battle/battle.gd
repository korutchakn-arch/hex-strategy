extends Control
## Слой 4, отображение. Сцена боя: рисует поле и бойцов из Game.current_battle,
## внизу шкала очерёдности ходов (TurnOrderBar).
## Сама ничего не решает: клики превращаются в команды для правил.

const MAX_HEX_SIZE := 34.0
const SIDE_COLORS := [Color(0.35, 0.6, 0.95), Color(0.9, 0.35, 0.35)]
const CURRENT_COLOR := Color(0.95, 0.78, 0.3)
## Место под верхнюю панель и под подсказку со шкалой ходов внизу.
const TOP_RESERVED := 64.0
const BOTTOM_RESERVED := 150.0

@onready var info_label: Label = %InfoLabel
@onready var hover_label: Label = %HoverLabel
@onready var exit_button: Button = %ExitButton
@onready var end_turn_button: Button = %EndTurnButton
@onready var turn_bar: TurnOrderBar = %TurnBar

var battle: Battle
var hovered := Vector2i(9999, 9999)
## Боец, подсвеченный наведением на поле или на шкалу ходов.
var highlighted: Unit


func _ready() -> void:
	battle = Game.current_battle
	exit_button.pressed.connect(Game.leave_battle)
	end_turn_button.pressed.connect(_end_turn)
	end_turn_button.focus_mode = Control.FOCUS_NONE
	turn_bar.side_colors = SIDE_COLORS
	turn_bar.unit_hovered.connect(_set_highlight)
	hover_label.text = ""
	if battle == null:
		info_label.text = "Нет активного боя"
		end_turn_button.disabled = true
		turn_bar.hide()
		return
	_refresh_turns()


## Временная кнопка: ходов пока нет, поэтому просто передаём ход дальше.
func _end_turn() -> void:
	TurnOrder.end_turn(battle)
	_refresh_turns()


func _refresh_turns() -> void:
	var current := TurnOrder.current_unit(battle)
	if current:
		var side := battle.group_of(current).side
		var whose := "ваш ход" if side == BattleSetup.SIDE_PLAYER else "ход противника"
		info_label.text = "Раунд %d · %s: %s" % [battle.round_number, whose, current.def.display_name]
	else:
		info_label.text = "Раунд %d · ходить некому" % battle.round_number
	end_turn_button.disabled = current == null
	turn_bar.show_turns(battle)
	queue_redraw()


func _set_highlight(unit: Unit) -> void:
	if unit == highlighted:
		return
	highlighted = unit
	turn_bar.set_highlight(unit)
	queue_redraw()


## Размер клетки подбирается так, чтобы поле влезло между панелями.
func _hex_size() -> float:
	if battle == null:
		return MAX_HEX_SIZE
	var avail := Vector2(size.x - 32.0, size.y - TOP_RESERVED - BOTTOM_RESERVED)
	var by_height := avail.y / (3.0 * battle.radius + 2.0)
	var by_width := avail.x / (sqrt(3.0) * (2.0 * battle.radius + 1.0))
	return clampf(minf(by_height, by_width), 12.0, MAX_HEX_SIZE)


func _board_origin() -> Vector2:
	var middle_y := TOP_RESERVED + (size.y - TOP_RESERVED - BOTTOM_RESERVED) / 2.0
	return Vector2(size.x / 2.0, middle_y)


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if battle == null or motion == null:
		return
	var cell := Hex.from_pixel(motion.position - _board_origin(), _hex_size())
	if cell == hovered:
		return
	hovered = cell
	var unit := battle.unit_at(cell)
	_set_highlight(unit)
	if unit:
		hover_label.text = "%s  ОЗ %d/%d  атака %d  защита %d  инициатива %d  скорость %d" % [
			unit.def.display_name, unit.hp, unit.def.max_hp, unit.def.attack,
			unit.def.defense, unit.def.initiative, unit.def.speed]
	elif Hex.distance(cell, Vector2i.ZERO) <= battle.radius:
		hover_label.text = "Клетка (%d, %d)" % [cell.x, cell.y]
	else:
		hover_label.text = ""
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Game.leave_battle()
	elif battle and event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_SPACE:
		_end_turn()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.12, 0.1))
	if battle == null:
		return
	var hex_size := _hex_size()
	var origin := _board_origin()
	var outline := Hex.corners(hex_size - 1.0)
	outline.append(outline[0])
	var current := TurnOrder.current_unit(battle)
	for cell in Hex.cells_in_radius(battle.radius):
		var center := origin + Hex.to_pixel(cell, hex_size)
		var shape := Hex.corners(hex_size - 1.0)
		for i in shape.size():
			shape[i] += center
		var fill := Color(0.24, 0.33, 0.22) if cell != hovered else Color(0.36, 0.46, 0.3)
		if current and cell == current.coord:
			fill = fill.lerp(CURRENT_COLOR, 0.35)
		draw_colored_polygon(shape, fill)
		var border := PackedVector2Array()
		for p in outline:
			border.append(p + center)
		draw_polyline(border, Color(0.12, 0.17, 0.11), 2.0)

	var font := get_theme_default_font()
	var r := hex_size * 0.6
	for group in battle.groups:
		var color: Color = SIDE_COLORS[group.side % SIDE_COLORS.size()]
		for unit in group.alive_units():
			var center := origin + Hex.to_pixel(unit.coord, hex_size)
			draw_circle(center, r, color)
			if unit == current:
				draw_arc(center, r + 3.0, 0, TAU, 32, CURRENT_COLOR, 4.0)
			elif unit == highlighted:
				draw_arc(center, r + 2.0, 0, TAU, 32, Color.WHITE, 3.0)
			else:
				draw_arc(center, r, 0, TAU, 32, Color(0, 0, 0, 0.6), 2.0)
			var letter := unit.def.display_name.left(1)
			draw_string(font, center + Vector2(-hex_size, 7), letter,
				HORIZONTAL_ALIGNMENT_CENTER, hex_size * 2.0, 20, Color.WHITE)
			draw_string(font, center + Vector2(-hex_size, r + 14), str(unit.hp),
				HORIZONTAL_ALIGNMENT_CENTER, hex_size * 2.0, 13, Color(1, 1, 1, 0.85))
