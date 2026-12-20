extends Node2D
## Прямоугольник размером с карту, на который накладывается шейдер земли.

var size := Vector2.ZERO


func _draw() -> void:
	if size != Vector2.ZERO:
		draw_texture_rect(_white(), Rect2(Vector2.ZERO, size), false)


var _tex: Texture2D


func _white() -> Texture2D:
	if _tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_tex = ImageTexture.create_from_image(img)
	return _tex
