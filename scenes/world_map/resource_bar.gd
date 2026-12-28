extends PanelContainer
## Слой 4, отображение. Ресурсы игрока на карте мира: сколько на складе,
## доход за сутки и сколько едет в караванах. Только показывает состояние.

const TEXT_DIM := Color(0.62, 0.6, 0.55)

var _rows := {}
var _shown := []


func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.12, 0.92)
	style.border_color = Color(0.45, 0.38, 0.22)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	add_child(row)
	for def in ResourceDefs.ALL:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 7)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(cell)
		var gem := Gem.new()
		gem.color = def.color
		cell.add_child(gem)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -3)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(col)
		var amount := _label(18, def.color.lightened(0.25))
		col.add_child(amount)
		var note := _label(12, TEXT_DIM)
		col.add_child(note)
		_rows[def.id] = {"cell": cell, "amount": amount, "note": note}


func show_player(map: WorldMap, player: int) -> void:
	var stock := map.treasuries[player]
	var income := EconomyRules.daily_income(map, player)
	var transit := EconomyRules.in_transit(map, player)
	var key := [stock.amounts.duplicate(), income, transit]
	if key == _shown:
		return
	_shown = key
	for def in ResourceDefs.ALL:
		var row: Dictionary = _rows[def.id]
		var per_day := int(income.get(def.id, 0))
		var moving := int(transit.get(def.id, 0))
		row.amount.text = "%s: %d" % [def.display_name, stock.amount(def.id)]
		row.note.text = ("+%d/сут" % per_day if per_day > 0 else "нет дохода") \
			+ (" · едет %d" % moving if moving > 0 else "")
		row.cell.tooltip_text = "%s. %s" % [def.display_name,
			"Везёт караван: на склад попадает, когда он дойдёт до замка." if def.by_caravan
			else "Зачисляется сразу в начале суток."]


func _label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Значок ресурса: цветной ромб. Временный, см. AI_CONTENT.md.
class Gem extends Control:
	var color := Color.WHITE

	func _init() -> void:
		custom_minimum_size = Vector2(16, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var pts := PackedVector2Array([c + Vector2(0, -9), c + Vector2(7, 0), c + Vector2(0, 9), c + Vector2(-7, 0)])
		draw_colored_polygon(pts, color)
		draw_colored_polygon(PackedVector2Array([pts[0], c, pts[3]]), color.lightened(0.35))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.03, 0.03, 0.05), 1.5, true)
