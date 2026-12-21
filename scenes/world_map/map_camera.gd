extends Camera2D
## Слой 4, отображение. Камера карты мира: перетаскивание правой кнопкой,
## WASD или стрелки, колесо для приближения к курсору.

const PAN_SPEED := 900.0
const ZOOM_STEP := 1.15
const MIN_ZOOM := 0.35
const MAX_ZOOM := 2.5

var bounds := Rect2()
var _dragging := false


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		dir.x -= 1
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		dir.x += 1
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		dir.y -= 1
	if Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		dir.y += 1
	if dir != Vector2.ZERO:
		position += dir.normalized() * PAN_SPEED * delta / zoom.x
		_clamp()


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button:
		if button.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = button.pressed
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(ZOOM_STEP, button.position)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(1.0 / ZOOM_STEP, button.position)
		return
	var motion := event as InputEventMouseMotion
	if motion and _dragging:
		position -= motion.relative / zoom.x
		_clamp()


func _zoom_at(factor: float, screen_point: Vector2) -> void:
	var before := get_canvas_transform().affine_inverse() * screen_point
	var z := clampf(zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	zoom = Vector2(z, z)
	force_update_scroll()
	var after := get_canvas_transform().affine_inverse() * screen_point
	position += before - after
	_clamp()


func _clamp() -> void:
	if bounds.has_area():
		position = position.clamp(bounds.position, bounds.end)
