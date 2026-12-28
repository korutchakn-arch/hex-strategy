class_name SquadUI
extends RefCounted
## Слой 4, отображение. Общие детали интерфейса отряда на карте мира:
## цвета, подписи, рамка панели и портрет бойца.

const GOLD := Color(0.85, 0.71, 0.35)
const GOLD_DIM := Color(0.45, 0.38, 0.22)
const TEXT := Color(0.92, 0.9, 0.84)
const TEXT_DIM := Color(0.62, 0.6, 0.55)


static func make_label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


static func make_panel_style(margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.12, 0.92)
	style.border_color = GOLD_DIM
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(margin)
	return style


## Портрет: настоящая фигурка бойца с его экипировкой, обрезанная рамкой.
static func make_portrait(unit: Unit, box: Vector2, zoom: float, feet_y: float) -> Control:
	var clip := Control.new()
	clip.custom_minimum_size = box
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := ColorRect.new()
	back.color = Color(0.16, 0.2, 0.14)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	clip.add_child(back)
	var pawn := Pawn.new()
	pawn.show_labels = false
	pawn.setup(unit, BoardView.SIDE_COLORS[0], 1.0)
	pawn.scale = Vector2.ONE * zoom
	pawn.position = Vector2(box.x * 0.5, feet_y)
	clip.add_child(pawn)
	return clip
