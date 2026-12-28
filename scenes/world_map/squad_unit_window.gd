extends PanelContainer
## Слой 4, отображение. Окно бойца на карте мира: характеристики и надетые
## предметы. Открывает его панель отряда (squad_panel.gd). Только читает Unit.
## Числа урона и брони считает UnitStatsPanel, как в окне бойца в бою.
##
## TODO: атрибуты, навыки и прокачка, когда для них будет выбрана система.

signal closed

const WINDOW_WIDTH := 310.0
const SLOT_NAMES := {
	ItemDef.Slot.HEAD: "Голова",
	ItemDef.Slot.BODY: "Тело",
	ItemDef.Slot.MAIN_HAND: "Правая рука",
	ItemDef.Slot.OFF_HAND: "Левая рука",
}

var unit: Unit
var _shown_key := ""


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(WINDOW_WIDTH, 0)
	add_theme_stylebox_override("panel", UnitStatsPanel.make_window_style())


func show_unit(new_unit: Unit) -> void:
	unit = new_unit
	_shown_key = ""
	visible = true
	_refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	unit = null
	closed.emit()


func _process(_delta: float) -> void:
	if visible:
		_refresh()


## Esc закрывает окно раньше, чем карта мира выйдет по нему в меню.
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Содержимое строится заново, только если у бойца что-то изменилось.
func _refresh() -> void:
	var key := str(unit.get_instance_id(), "|", unit.hp)
	for item in unit.equipment.all_items():
		key += "|" + item.id
	if key == _shown_key:
		return
	_shown_key = key
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_build()
	reset_size()


func _build() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	col.add_child(_header())
	col.add_child(_divider())

	var hp_text := "%d / %d" % [unit.hp, unit.def.max_hp] if unit.is_alive() else "погиб"
	col.add_child(_row("Здоровье", hp_text, UnitStatsPanel.HP_COLOR))
	var bar := UnitStatsPanel._Bar.new()
	bar.custom_minimum_size = Vector2(0, 10)
	bar.ratio = float(unit.hp) / float(maxi(1, unit.def.max_hp))
	col.add_child(bar)
	col.add_child(_row("Броня", str(unit.def.defense), UnitStatsPanel.ARMOR_COLOR,
		"Снимает %d урона с каждого удара" % UnitStatsPanel.armor_block(unit)))
	var dmg := UnitStatsPanel.base_damage_range(unit)
	col.add_child(_row("Урон", "%d–%d" % [dmg.x, dmg.y], UnitStatsPanel.DAMAGE_COLOR,
		"Без учёта брони цели"))
	col.add_child(_row("Инициатива", str(unit.def.initiative), UnitStatsPanel.AP_COLOR,
		"Чем выше, тем раньше боец ходит в бою"))
	col.add_child(_row("Шаг, клеток", str(unit.def.speed), UnitStatsPanel.TEXT,
		"Сколько клеток боец проходит за ход в бою"))
	col.add_child(_row("Обзор, клеток", str(unit.def.vision), UnitStatsPanel.TEXT,
		"Как далеко боец видит в бою"))

	col.add_child(_divider())
	col.add_child(_text("Экипировка", 17, UnitStatsPanel.GOLD))
	for slot: int in SLOT_NAMES:
		var item := unit.equipment.item_in(slot)
		if item != null:
			col.add_child(_row(SLOT_NAMES[slot], item.display_name, UnitStatsPanel.TEXT, item.description))
		else:
			col.add_child(_row(SLOT_NAMES[slot], "пусто", UnitStatsPanel.TEXT_DIM))


func _header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(SquadUI.make_portrait(unit, Vector2(84, 104), 1.3, 96.0))
	var titles := VBoxContainer.new()
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(titles)
	titles.add_child(_text(unit.unit_name if unit.unit_name != "" else unit.def.display_name, 24, UnitStatsPanel.GOLD))
	if unit.unit_name != "":
		titles.add_child(_text(unit.def.display_name, 15, UnitStatsPanel.TEXT_DIM))
	var x := Button.new()
	x.text = "×"
	x.focus_mode = Control.FOCUS_NONE
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.add_theme_font_size_override("font_size", 22)
	for state in ["normal", "hover", "pressed"]:
		x.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	x.pressed.connect(close)
	row.add_child(x)
	return row


func _row(title: String, value: String, color: Color, hint: String = "") -> Control:
	var row := HBoxContainer.new()
	row.tooltip_text = hint
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var name_label := _text(title, 15, UnitStatsPanel.TEXT_DIM)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(_text(value, 16, color.lightened(0.15)))
	return row


func _text(text: String, font_size: int, color: Color) -> Label:
	var l := SquadUI.make_label(font_size, color)
	l.text = text
	return l


func _divider() -> Control:
	var line := ColorRect.new()
	line.color = UnitStatsPanel.GOLD_DIM
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line
