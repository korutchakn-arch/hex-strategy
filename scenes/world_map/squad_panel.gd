extends PanelContainer
## Слой 4, отображение. Панель отряда на карте мира: карточка на каждого бойца
## (портрет, имя, класс, здоровье). Клик по карточке открывает окно бойца,
## повторный клик или Esc закрывает. Панель только читает Squad.group и сама
## замечает, что состав или здоровье изменились.

const UnitWindow := preload("res://scenes/world_map/squad_unit_window.gd")
const PANEL_WIDTH := 236.0
const CARD_HEIGHT := 66.0
const CARD_GAP := 6
## Окно бойца ниже верха панели: над ним остаётся видна полоса ресурсов.
const WINDOW_DROP := 68.0
## Сколько места оставить снизу под строку с описанием местности.
const BOTTOM_MARGIN := 160.0

var squad: Squad
var window: UnitWindow

var _count_label: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _cards: Array[Card] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	add_theme_stylebox_override("panel", SquadUI.make_panel_style(10))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := SquadUI.make_label(18, SquadUI.GOLD)
	title.text = "Отряд"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_count_label = SquadUI.make_label(14, SquadUI.TEXT_DIM)
	head.add_child(_count_label)

	# Большой отряд прокручивается колесом, панель не вылезает за экран.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", CARD_GAP)
	_scroll.add_child(_list)

	# top_level: окно стоит рядом с панелью и не влияет на её размер.
	window = UnitWindow.new()
	window.name = "SquadUnitWindow"
	window.top_level = true
	add_child(window)
	window.closed.connect(_update_selection)
	get_viewport().size_changed.connect(_fit_height)


func show_squad(new_squad: Squad) -> void:
	squad = new_squad
	window.close()
	_rebuild()


func _process(_delta: float) -> void:
	if squad == null:
		return
	if not _cards_match():
		if window.unit != null and window.unit not in squad.group.units:
			window.close()
		_rebuild()
	for card in _cards:
		card.sync()
	_update_count()
	window.position = global_position + Vector2(size.x + 8.0, WINDOW_DROP)


func _cards_match() -> bool:
	var units := squad.group.units
	if units.size() != _cards.size():
		return false
	for i in units.size():
		if _cards[i].unit != units[i]:
			return false
	return true


func _rebuild() -> void:
	for card in _cards:
		_list.remove_child(card)
		card.queue_free()
	_cards.clear()
	visible = squad != null
	if squad == null:
		return
	for unit in squad.group.units:
		var card := Card.new(unit)
		card.pressed.connect(_on_card_pressed.bind(unit))
		_list.add_child(card)
		card.sync()
		_cards.append(card)
	_update_count()
	_update_selection()
	_fit_height()


func _update_count() -> void:
	var total := squad.group.units.size()
	var alive := squad.group.alive_units().size()
	_count_label.text = "бойцов: %d" % total if alive == total else "в строю: %d из %d" % [alive, total]


func _fit_height() -> void:
	var wanted := _cards.size() * (CARD_HEIGHT + CARD_GAP) - CARD_GAP
	var room := get_viewport_rect().size.y - position.y - BOTTOM_MARGIN
	_scroll.custom_minimum_size.y = clampf(wanted, 0.0, maxf(CARD_HEIGHT, room))
	reset_size()


func _on_card_pressed(unit: Unit) -> void:
	if window.visible and window.unit == unit:
		window.close()
	else:
		window.show_unit(unit)
	_update_selection()


func _update_selection() -> void:
	for card in _cards:
		card.button_pressed = window.visible and window.unit == card.unit


## Карточка бойца. Кнопка без фокуса: пробел на карте не должен её нажимать.
class Card extends Button:
	var unit: Unit
	var _bar: UnitStatsPanel._Bar
	var _hp_label: Label
	var _shown_hp := -1

	func _init(for_unit: Unit) -> void:
		unit = for_unit
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(0, CARD_HEIGHT)
		tooltip_text = "Показать характеристики и экипировку"
		add_theme_stylebox_override("normal", _style(Color(0.13, 0.15, 0.19), SquadUI.GOLD_DIM))
		add_theme_stylebox_override("hover", _style(Color(0.19, 0.22, 0.28), SquadUI.GOLD))
		add_theme_stylebox_override("pressed", _style(Color(0.2, 0.19, 0.14), SquadUI.GOLD))
		add_theme_stylebox_override("hover_pressed", _style(Color(0.24, 0.22, 0.16), SquadUI.GOLD))

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		row.add_child(SquadUI.make_portrait(unit, Vector2(48, 54), 1.5, 98.0))

		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		row.add_child(col)
		var name_label := SquadUI.make_label(16, SquadUI.TEXT)
		name_label.text = unit.unit_name if unit.unit_name != "" else unit.def.display_name
		name_label.clip_text = true
		col.add_child(name_label)
		var info := HBoxContainer.new()
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(info)
		var class_label := SquadUI.make_label(13, SquadUI.TEXT_DIM)
		class_label.text = unit.def.display_name
		class_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(class_label)
		_hp_label = SquadUI.make_label(13, SquadUI.TEXT)
		info.add_child(_hp_label)
		_bar = UnitStatsPanel._Bar.new()
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.custom_minimum_size = Vector2(0, 8)
		col.add_child(_bar)

	func sync() -> void:
		if unit.hp == _shown_hp:
			return
		_shown_hp = unit.hp
		_hp_label.text = "%d/%d" % [unit.hp, unit.def.max_hp] if unit.is_alive() else "погиб"
		_bar.ratio = float(unit.hp) / float(maxi(1, unit.def.max_hp))
		modulate = Color.WHITE if unit.is_alive() else Color(0.55, 0.5, 0.5)

	static func _style(bg: Color, border: Color) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.border_color = border
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		return style
