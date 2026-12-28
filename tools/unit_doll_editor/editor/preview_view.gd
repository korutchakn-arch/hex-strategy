class_name PreviewView
extends Control
## Окно предпросмотра: боец крупно, клик ставит точку хвата.
## Колесо: масштаб, средняя или правая кнопка: сдвиг.

signal point_picked(pixel: Vector2i, is_new_stroke: bool)

const MARK := {"weapon": Color(1.0, 0.75, 0.25), "shield": Color(0.35, 0.8, 1.0)}

var doll := UnitDoll.new()
var active_item := "weapon"
var zoom := 4.0

var _pan := Vector2.ZERO
var _picking := false


func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	doll.show_behind_parent = true
	add_child(doll)
	resized.connect(refresh)


func refresh() -> void:
	if doll.preset != null:
		doll.scale = Vector2.ONE * zoom
		doll.position = _origin() + doll.preset.anchor * zoom
	doll.queue_redraw()
	queue_redraw()


## Левый верхний угол кадра на экране.
func _origin() -> Vector2:
	return (size / 2.0 - Vector2(doll.preset.frame_size) * zoom / 2.0 + _pan).round()


func to_pixel(at: Vector2) -> Vector2i:
	return Vector2i(((at - _origin()) / zoom).round())


func to_screen(pixel: Vector2) -> Vector2:
	return _origin() + pixel * zoom


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_zoom_at(event.position, 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
			MOUSE_BUTTON_LEFT:
				_picking = event.pressed
				if event.pressed:
					point_picked.emit(to_pixel(event.position), true)
	elif event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT):
			_pan += event.relative
			refresh()
		elif _picking:
			point_picked.emit(to_pixel(event.position), false)


func stop_picking() -> void:
	_picking = false


func _zoom_at(at: Vector2, step: float) -> void:
	var under := (at - _origin()) / zoom
	zoom = clampf(zoom + step, 1.0, 16.0)
	_pan += at - (_origin() + under * zoom)
	refresh()


func _draw() -> void:
	if doll.preset == null:
		return
	var frame := Rect2(_origin(), Vector2(doll.preset.frame_size) * zoom)
	draw_rect(frame, Color(1, 1, 1, 0.12), false, 1.0)
	var feet := to_screen(doll.preset.anchor)
	draw_line(feet - Vector2(14, 0), feet + Vector2(14, 0), Color(0.5, 1, 0.5, 0.6), 1.0)
	draw_line(feet - Vector2(0, 6), feet + Vector2(0, 6), Color(0.5, 1, 0.5, 0.6), 1.0)
	for item in UnitPreset.ITEM_LAYERS:
		if doll.hidden_layers.get(item, false) or doll.preset.layers[item]["as_body"]:
			continue
		var s := doll.preset.socket(item, doll.anim, doll.dir, doll.frame)
		var at := to_screen(Vector2(s["x"], s["y"]))
		var color: Color = MARK[item]
		if item != active_item:
			color.a = 0.45
		# Сплошной круг: точка поставлена. Пунктир: взята с соседнего кадра.
		if s["set"]:
			draw_arc(at, 8.0, 0.0, TAU, 32, color, 2.0, true)
		else:
			for i in 6:
				draw_arc(at, 8.0, TAU * i / 6.0, TAU * (i + 0.5) / 6.0, 6, color, 2.0, true)
		if item == active_item:
			for v: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_line(at + v * 3.0, at + v * 14.0, color, 1.0)
