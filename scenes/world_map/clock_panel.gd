extends PanelContainer
## Слой 4, отображение. Панель игровых часов на карте мира:
## день партии, полоса суток (24 часа хода), время на часах, сколько часов
## осталось и сколько займёт путь под курсором. Ниже скорость игры и кнопка
## «Закончить день». Панель только показывает GameClock, менять его
## она просит сцену через сигналы.

signal end_turn_requested
signal speed_selected(speed: int)

const GOLD := Color(0.85, 0.71, 0.35)
const GOLD_DIM := Color(0.45, 0.38, 0.22)
const TEXT_DIM := Color(0.62, 0.6, 0.55)
const DANGER := Color(0.85, 0.32, 0.25)

var _day_label: Label
var _turn_label: Label
var _time_label: Label
var _left_label: Label
var _route_label: Label
var _days_strip: DaysStrip
var _day_bar: DayBar
var _end_button: Button
var _speed_buttons: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(330, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.12, 0.92)
	style.border_color = GOLD_DIM
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	add_theme_stylebox_override("panel", style)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	_day_label = _label(22, GOLD)
	_day_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_day_label)
	_time_label = _label(22, Color(0.92, 0.9, 0.84))
	_time_label.tooltip_text = "Время на часах отряда"
	_time_label.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(_time_label)

	_days_strip = DaysStrip.new()
	col.add_child(_days_strip)

	_turn_label = _label(13, TEXT_DIM)
	col.add_child(_turn_label)

	_day_bar = DayBar.new()
	_day_bar.tooltip_text = "24 часа хода. Часы тратит только передвижение отряда:\nпо равнине быстрее, по лесу, болоту и горам медленнее."
	col.add_child(_day_bar)

	_left_label = _label(15, Color(0.92, 0.9, 0.84))
	col.add_child(_left_label)
	_route_label = _label(14, TEXT_DIM)
	_route_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_route_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	col.add_child(row)
	var speed_title := _label(13, TEXT_DIM)
	speed_title.text = "Скорость:"
	row.add_child(speed_title)
	for s in Settings.GAME_SPEEDS:
		var b := _small_button("×%d" % s)
		b.toggle_mode = true
		b.tooltip_text = "Как быстро идут часы и движется отряд на экране.\nСтоимость пути в игровых часах не меняется."
		b.pressed.connect(func() -> void: speed_selected.emit(s))
		row.add_child(b)
		_speed_buttons[s] = b
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_end_button = _small_button("Закончить день")
	_end_button.tooltip_text = "Закончить ход сейчас. Неистраченные часы сгорают."
	_end_button.pressed.connect(func() -> void: end_turn_requested.emit())
	row.add_child(_end_button)
	set_speed(Settings.game_speed)


## Обновить панель. preview_minutes: сколько займёт путь под курсором
## (или оставшийся путь отряда), -1 = показывать нечего.
## preview_is_order: true, если это уже заданный маршрут, а не прицел.
func show_clock(clock: GameClock, preview_minutes: float, preview_is_order: bool) -> void:
	_day_label.text = "День %d из %d" % [mini(clock.day, clock.days_total), clock.days_total]
	_time_label.text = ClockRules.format_clock(clock.time_of_day_minutes())
	_time_label.tooltip_text = "Время на часах отряда: %s" % DayCycle.part_of_day(clock.time_of_day_minutes()).to_lower()
	_days_strip.set_days(clock.day, clock.days_total, clock.finished)
	if clock.player_count > 1:
		_turn_label.text = "Ход игрока %d из %d · один ход = одни сутки" % [clock.active_player + 1, clock.player_count]
	else:
		_turn_label.text = "Один ход = одни сутки"
	var left := clock.minutes_left()
	_left_label.text = "Партия окончена" if clock.finished else "Осталось %s" % ClockRules.format_duration(left)
	_end_button.disabled = clock.finished
	_day_bar.set_values(clock.minutes_spent, preview_minutes)
	if preview_minutes < 0.0 or clock.finished:
		_route_label.text = "Наведите на карту, чтобы узнать время пути"
		_route_label.add_theme_color_override("font_color", TEXT_DIM)
		return
	var what := "До цели" if preview_is_order else "Путь"
	if preview_minutes <= left:
		_route_label.text = "%s: %s" % [what, ClockRules.format_duration(preview_minutes)]
		_route_label.add_theme_color_override("font_color", GOLD)
	else:
		var days := 1 + int(ceil((preview_minutes - left) / GameClock.MINUTES_PER_DAY))
		_route_label.text = "%s: %s · сегодня не успеть, дней в пути: %d" % [
			what, ClockRules.format_duration(preview_minutes), days]
		_route_label.add_theme_color_override("font_color", DANGER.lightened(0.2))


func set_speed(speed: int) -> void:
	for s in _speed_buttons:
		(_speed_buttons[s] as Button).button_pressed = s == speed


func _label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	# Без фокуса: пробел на карте не должен нажимать «Закончить день».
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var base := get_theme_stylebox(state if state != "hover_pressed" else "pressed", "Button")
		if base == null:
			continue
		var sb := base.duplicate() as StyleBox
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		b.add_theme_stylebox_override(state, sb)
	return b


## Полоса суток: 24 деления по часу. Потраченное темнеет, оставшееся
## светится золотом, путь под курсором подсвечен поверх. Если путь не
## влезает в сегодняшние часы, конец полосы краснеет.
class DayBar extends Control:
	var spent := 0.0
	var preview := -1.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 26)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func set_values(spent_minutes: float, preview_minutes: float) -> void:
		if is_equal_approx(spent, spent_minutes) and is_equal_approx(preview, preview_minutes):
			return
		spent = spent_minutes
		preview = preview_minutes
		queue_redraw()

	func _draw() -> void:
		var day := float(GameClock.MINUTES_PER_DAY)
		var rect := Rect2(Vector2(0, 4), Vector2(size.x, size.y - 8))
		draw_rect(rect, Color(0.04, 0.05, 0.07))
		var x_spent := rect.size.x * clampf(spent / day, 0.0, 1.0)
		# Оставшиеся часы.
		var left_rect := Rect2(rect.position + Vector2(x_spent, 0), Vector2(rect.size.x - x_spent, rect.size.y))
		draw_rect(left_rect, Color(0.55, 0.43, 0.17))
		draw_rect(Rect2(left_rect.position, Vector2(left_rect.size.x, 3)), Color(0.9, 0.75, 0.38, 0.8))
		# Путь под курсором.
		if preview > 0.0:
			var end := clampf((spent + preview) / day, 0.0, 1.0) * rect.size.x
			var over := spent + preview > day
			var col := Color(1.0, 0.92, 0.62) if not over else Color(0.95, 0.45, 0.32)
			draw_rect(Rect2(rect.position + Vector2(x_spent, 0), Vector2(end - x_spent, rect.size.y)), Color(col, 0.85))
		# Деления по часам, каждые 6 часов крупнее.
		for h in range(1, 24):
			var x := rect.size.x * h / 24.0
			var big := h % 6 == 0
			draw_line(Vector2(x, rect.position.y + (0.0 if big else rect.size.y * 0.45)),
				Vector2(x, rect.end.y), Color(0, 0, 0, 0.55 if big else 0.35), 1.0)
		# Стрелка «сейчас».
		var nx := rect.position.x + x_spent
		draw_line(Vector2(nx, 0), Vector2(nx, size.y), Color(0.95, 0.93, 0.85), 2.0)
		draw_rect(rect, Color(0.45, 0.38, 0.22), false, 1.0)


## Дни партии ромбиками: прошедшие, текущий и будущие.
class DaysStrip extends Control:
	var day := 1
	var total := 7
	var finished := false

	func _init() -> void:
		custom_minimum_size = Vector2(0, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_days(current: int, days_total: int, is_finished: bool) -> void:
		if current == day and days_total == total and is_finished == finished:
			return
		day = current
		total = days_total
		finished = is_finished
		queue_redraw()

	func _draw() -> void:
		var step := 22.0
		for i in total:
			var c := Vector2(8 + i * step, size.y * 0.5)
			var r := 6.0
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
			var n := i + 1
			if n < day or finished:
				draw_colored_polygon(pts, Color(0.45, 0.38, 0.22))
			elif n == day:
				draw_colored_polygon(pts, Color(0.95, 0.8, 0.4))
			else:
				pts.append(pts[0])
				draw_polyline(pts, Color(0.45, 0.38, 0.22), 1.5, true)
