class_name TurnOrderBar
extends PanelContainer
## Слой 4, отображение. Шкала очерёдности ходов внизу экрана боя.
## Слева номер раунда и легенда сторон, справа карточки бойцов в порядке
## ходов: первая (крупная, с золотой рамкой) ходит сейчас. Ход следующего
## раунда отделён подписью «Раунд N». Состояние только читает.

## Мышь над карточкой: подсветить этого бойца на поле (null, когда ушла).
signal unit_hovered(unit: Unit)

const SIDE_NAMES := ["ваш отряд", "противник"]
const CARD_STEP := 68.0
const SEPARATOR_WIDTH := 56.0

## Цвета сторон задаёт сцена боя, чтобы они совпадали с фишками на поле.
var side_colors: Array = [Color.WHITE, Color.WHITE]:
	set(value):
		side_colors = value
		for side in _swatches.size():
			_swatches[side].color = side_colors[side % side_colors.size()]

var _battle: Battle
var _row: HBoxContainer
var _round_label: Label
## Обрезающая рамка без минимального размера: иначе карточки растягивали бы
## панель, панель пересобирала бы шкалу, и так по кругу.
var _cards_clip: Control
var _cards: HBoxContainer
var _shown_count := 0
var _highlight: Unit
var _swatches: Array[ColorRect] = []


func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.11, 0.92)
	style.border_color = Color(0.45, 0.38, 0.22)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", style)

	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
	add_child(_row)

	var legend := VBoxContainer.new()
	legend.custom_minimum_size.x = 120
	legend.alignment = BoxContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("separation", 2)
	_row.add_child(legend)
	_round_label = Label.new()
	_round_label.add_theme_font_size_override("font_size", 18)
	legend.add_child(_round_label)
	for side in 2:
		legend.add_child(_legend_line(side))

	_row.add_child(VSeparator.new())

	_cards_clip = Control.new()
	_cards_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_clip.custom_minimum_size.y = TurnCard.SIZE_CURRENT.y
	_cards_clip.clip_contents = true
	_cards_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_cards_clip)

	_cards = HBoxContainer.new()
	_cards.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_cards.add_theme_constant_override("separation", 6)
	_cards_clip.add_child(_cards)

	_cards_clip.resized.connect(_on_resized)


## Перестроить шкалу по текущему состоянию боя.
func show_turns(battle: Battle) -> void:
	_battle = battle
	for child in _cards.get_children():
		child.queue_free()
	if battle == null:
		return
	_round_label.text = "Раунд %d" % battle.round_number

	var count := _fitting_count()
	_shown_count = count
	var current := TurnOrder.current_unit(battle)
	var shown_round := battle.round_number
	var first := true
	for entry in TurnOrder.preview(battle, count):
		if entry.round != shown_round:
			shown_round = entry.round
			_cards.add_child(_round_separator(shown_round))
		var unit: Unit = entry.unit
		var side := battle.group_of(unit).side
		var card := TurnCard.new()
		card.setup(unit, side_colors[side % side_colors.size()], first and unit == current,
			SIDE_NAMES[side % SIDE_NAMES.size()])
		card.highlighted = unit == _highlight
		card.mouse_entered.connect(func() -> void: unit_hovered.emit(unit))
		card.mouse_exited.connect(func() -> void: unit_hovered.emit(null))
		_cards.add_child(card)
		first = false


## Сколько карточек влезет; с запасом на одну, лишнее обрежется.
func _fitting_count() -> int:
	return maxi(3, int(_cards_clip.size.x / CARD_STEP) + 1)


func _on_resized() -> void:
	if _battle and _fitting_count() != _shown_count:
		show_turns(_battle)


## Подсветить карточки бойца (без перестройки шкалы).
func set_highlight(unit: Unit) -> void:
	_highlight = unit
	for child in _cards.get_children():
		if child is TurnCard:
			child.highlighted = child.unit == unit


func _legend_line(side: int) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var swatch := ColorRect.new()
	swatch.color = side_colors[side]
	swatch.custom_minimum_size = Vector2(12, 12)
	_swatches.append(swatch)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(swatch)
	var label := Label.new()
	label.text = "Ваш отряд" if side == 0 else "Противник"
	label.add_theme_font_size_override("font_size", 13)
	line.add_child(label)
	return line


func _round_separator(round_number: int) -> Control:
	var label := Label.new()
	label.text = "Раунд\n%d" % round_number
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(SEPARATOR_WIDTH, 0)
	label.size_flags_vertical = Control.SIZE_FILL
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.3, 0.8))
	return label
