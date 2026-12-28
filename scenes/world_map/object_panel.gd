extends PanelContainer
## Слой 4, отображение. Окно у объекта захвата: кто охраняет, какой доход,
## напасть или отойти. Решение отдаёт сцене карты сигналом.

signal confirmed(object: MapObject)

const GOLD := Color(0.95, 0.82, 0.45)

var _object: MapObject
var _title: Label
var _text: Label
var _accept: Button


func _ready() -> void:
	visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 28)
	_title.add_theme_color_override("font_color", GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_accept = Button.new()
	_accept.pressed.connect(func() -> void:
		visible = false
		confirmed.emit(_object))
	row.add_child(_accept)
	var cancel := Button.new()
	cancel.text = "Отойти"
	cancel.pressed.connect(hide)
	row.add_child(cancel)


func open(object: MapObject) -> void:
	_object = object
	var guarded := CaptureRules.is_guarded(object)
	_title.text = object.def.display_name
	_text.text = "Охрана: %s\nДоход: %s в сутки" % [
		guards_text(object), ResourceDefs.format_amounts(object.def.income)]
	_accept.text = "Напасть" if guarded else "Занять"
	visible = true
	reset_size()


## «Культист × 2, Склепный рыцарь» или «нет».
static func guards_text(object: MapObject) -> String:
	var counts := {}
	for unit in object.garrison.alive_units():
		counts[unit.def.display_name] = int(counts.get(unit.def.display_name, 0)) + 1
	var parts := PackedStringArray()
	for name: String in counts:
		parts.append(name if counts[name] == 1 else "%s × %d" % [name, counts[name]])
	return ", ".join(parts) if not parts.is_empty() else "нет"
