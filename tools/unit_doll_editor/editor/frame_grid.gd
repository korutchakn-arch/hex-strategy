class_name FrameGrid
extends Control
## Таблица кадров текущей анимации: ряды это направления, столбцы это кадры.
## Закрашено: точка поставлена. Пусто: взята с соседнего кадра.
## Полоска слева в клетке: предмет за спиной.

signal frame_chosen(dir: String, frame: int)

const CELL := Vector2(30, 19)
const LEFT := 40.0

var preset: UnitPreset
var item := "weapon"
var anim := "idle"
var dir := "S"
var frame := 0


func refresh() -> void:
	custom_minimum_size = Vector2(LEFT + CELL.x * preset.frame_count(anim), CELL.y * 9)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var row := int(event.position.y / CELL.y) - 1
		var column := int((event.position.x - LEFT) / CELL.x)
		if row >= 0 and row < 8 and event.position.x >= LEFT and column < preset.frame_count(anim):
			frame_chosen.emit(UnitPreset.DIRS[row], column)


func _draw() -> void:
	if preset == null:
		return
	var font := get_theme_default_font()
	var accent: Color = PreviewView.MARK[item]
	for k in preset.frame_count(anim):
		draw_string(font, Vector2(LEFT + CELL.x * k, 14), str(k + 1), HORIZONTAL_ALIGNMENT_CENTER, CELL.x, 12, Color(1, 1, 1, 0.55))
	for row in 8:
		var d: String = UnitPreset.DIRS[row]
		var y := CELL.y * (row + 1)
		draw_string(font, Vector2(0, y + 14), d, HORIZONTAL_ALIGNMENT_LEFT, LEFT, 13, Color.WHITE if d == dir else Color(1, 1, 1, 0.55))
		for k in preset.frame_count(anim):
			var s := preset.socket(item, anim, d, k)
			var rect := Rect2(Vector2(LEFT + CELL.x * k, y), CELL).grow(-2.0)
			draw_rect(rect, Color(accent, 0.7) if s["set"] else Color(1, 1, 1, 0.08))
			if not s["front"]:
				draw_rect(Rect2(rect.position, Vector2(5, rect.size.y)), Color(0.75, 0.35, 0.85))
			if d == dir and k == frame:
				draw_rect(rect.grow(1.0), Color.WHITE, false, 2.0)
