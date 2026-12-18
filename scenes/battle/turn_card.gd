class_name TurnCard
extends Control
## Слой 4, отображение. Одна карточка на шкале очерёдности: портрет-кружок
## с буквой, имя и полоска здоровья. Цвет рамки и фона показывает сторону.

const SIZE_CURRENT := Vector2(78, 84)
const SIZE_NORMAL := Vector2(62, 70)
const GOLD := Color(0.95, 0.78, 0.3)

var unit: Unit
var side_color := Color.WHITE
var is_current := false
var highlighted := false:
	set(value):
		highlighted = value
		queue_redraw()


func setup(card_unit: Unit, color: Color, current: bool, side_name: String) -> void:
	unit = card_unit
	side_color = color
	is_current = current
	custom_minimum_size = SIZE_CURRENT if current else SIZE_NORMAL
	size_flags_vertical = Control.SIZE_SHRINK_END
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "%s (%s)\nОЗ %d/%d · инициатива %d" % [
		unit.def.display_name, side_name, unit.hp, unit.def.max_hp, unit.def.initiative]


func _draw() -> void:
	if unit == null:
		return
	var rect := Rect2(Vector2.ZERO, size)
	var box := StyleBoxFlat.new()
	box.bg_color = side_color.darkened(0.65)
	box.set_corner_radius_all(6)
	if is_current:
		box.border_color = GOLD
		box.set_border_width_all(3)
	elif highlighted:
		box.border_color = Color.WHITE
		box.set_border_width_all(2)
	else:
		box.border_color = side_color.darkened(0.25)
		box.set_border_width_all(2)
	if highlighted:
		box.bg_color = box.bg_color.lightened(0.15)
	draw_style_box(box, rect)

	var font := get_theme_default_font()
	var radius := size.x * 0.27
	var center := Vector2(size.x / 2.0, 8.0 + radius)
	draw_circle(center, radius, side_color)
	draw_arc(center, radius, 0, TAU, 24, Color(0, 0, 0, 0.6), 2.0)
	var letter_size := 22 if is_current else 18
	draw_string(font, center + Vector2(-radius, letter_size * 0.36), unit.def.display_name.left(1),
		HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, letter_size, Color.WHITE)

	# Инициатива в правом верхнем углу.
	draw_string(font, Vector2(size.x - 22, 15), str(unit.def.initiative),
		HORIZONTAL_ALIGNMENT_RIGHT, 18, 11, GOLD.lightened(0.3))

	var name_y := center.y + radius + 14.0
	draw_string(font, Vector2(3, name_y), unit.def.display_name,
		HORIZONTAL_ALIGNMENT_CENTER, size.x - 6, 11 if not is_current else 12, Color(1, 1, 1, 0.9))

	# Полоска здоровья у нижнего края.
	var bar := Rect2(6, size.y - 10, size.x - 12, 4)
	draw_rect(bar, Color(0, 0, 0, 0.5))
	var ratio := clampf(float(unit.hp) / maxf(1.0, unit.def.max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)),
		Color(0.4, 0.85, 0.4).lerp(Color(0.9, 0.3, 0.25), 1.0 - ratio))
