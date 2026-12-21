class_name TerrainObjectView
extends Node2D
## Слой 4, отображение. Рисунок объекта на поле боя: гнилое дерево, валун,
## ветки, бурьян... Рисуется процедурно, без текстур: каждый экземпляр слегка
## отличается (seed от координат клетки). Точка (0, 0) — центр клетки.
##
## Стиль — dark fantasy: приглушённые, землистые цвета, гниль, мох, лишайник.
## Когда появятся спрайты художника, достаточно заменить _draw на Sprite2D
## по полю def.look; правила и генератор от этого не меняются.

const BARK := Color(0.2, 0.165, 0.13)
const BARK_DARK := Color(0.11, 0.09, 0.075)
const DEAD_WOOD := Color(0.22, 0.21, 0.2)
const MOSS := Color(0.25, 0.31, 0.19)
const MOSS_DARK := Color(0.17, 0.22, 0.14)
const LICHEN := Color(0.46, 0.5, 0.4)
const LEAVES := [Color(0.24, 0.25, 0.14), Color(0.3, 0.26, 0.13), Color(0.2, 0.22, 0.13), Color(0.33, 0.23, 0.12)]
const STONE := Color(0.33, 0.33, 0.31)
const STONE_DARK := Color(0.19, 0.19, 0.19)
const STONE_LIGHT := Color(0.43, 0.43, 0.4)
const DRY_GRASS := [Color(0.42, 0.38, 0.24), Color(0.35, 0.33, 0.2), Color(0.3, 0.3, 0.19)]
const SHADOW := Color(0, 0, 0, 0.32)

var def: TerrainObjectDef
var cell: Vector2i
## Прозрачность высоких объектов, когда за ними кто-то стоит (см. BoardView).
var faded := false:
	set(value):
		if faded == value:
			return
		faded = value
		modulate.a = 0.38 if value else 1.0

var _rng := RandomNumberGenerator.new()


func setup(object_def: TerrainObjectDef, at_cell: Vector2i) -> void:
	def = object_def
	cell = at_cell
	queue_redraw()


func _draw() -> void:
	if def == null:
		return
	# Одинаковый рисунок при каждой перерисовке: seed от клетки и типа объекта.
	_rng.seed = hash([cell.x, cell.y, def.id])
	if not def.sprites.is_empty():
		_draw_sprite()
		return
	match def.look:
		"rotten_tree":
			_draw_tree(true)
		"dead_tree":
			_draw_tree(false)
		"mossy_boulder":
			_draw_boulder()
		"fallen_branches":
			_draw_branches()
		"mossy_stones":
			_draw_stones()
		"rotten_stump":
			_draw_stump()
		"dead_grass":
			_draw_dead_grass()
		"toadstools":
			_draw_toadstools()
		_:
			_ellipse(Vector2.ZERO, 10, 5, Color(1, 0, 1))  # неизвестный рисунок


# --- Спрайт художника -------------------------------------------------------------

## Шейдер приглушения цвета для спрайтов: уменьшает насыщенность (dark fantasy).
const DESATURATE_SHADER := """
shader_type canvas_item;
uniform float saturation = 0.6;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(vec3(g), c.rgb, saturation), c.a);
}
"""
static var _materials := {}  # насыщенность -> ShaderMaterial


func _sprite_material(saturation: float) -> ShaderMaterial:
	var key := snappedf(saturation, 0.01)
	if not _materials.has(key):
		var shader := Shader.new()
		shader.code = DESATURATE_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("saturation", key)
		_materials[key] = mat
	return _materials[key]


func _draw_sprite() -> void:
	var tex: Texture2D = def.sprites[absi(hash(cell)) % def.sprites.size()]
	if tex == null:
		return
	if def.sprite_saturation < 0.999 and material == null:
		material = _sprite_material(def.sprite_saturation)
	var k := def.sprite_scale
	if def.sprite_height > 0.0:
		k = def.sprite_height / tex.get_size().y
	var size := tex.get_size() * k
	# Не отражаем: у художника тени нарисованы в одну сторону, свет должен совпадать.
	# Небольшой разброс размера, чтобы одинаковые картинки не выглядели клонами.
	size *= _rng.randf_range(0.9, 1.1)
	size.y *= def.sprite_squash
	draw_texture_rect(tex, Rect2(-size * def.sprite_anchor, size), false, def.sprite_tint)


# --- Деревья ----------------------------------------------------------------------

func _draw_tree(with_leaves: bool) -> void:
	var height := _rng.randf_range(78.0, 104.0)
	var lean := _rng.randf_range(-9.0, 9.0)
	var base_w := _rng.randf_range(8.0, 10.5)
	var wood: Color = BARK if with_leaves else DEAD_WOOD.darkened(0.25)
	var flip := -1.0 if _rng.randf() < 0.5 else 1.0

	_ellipse(Vector2(4, 1), 30, 11, SHADOW)

	# Корни расходятся по земле.
	for i in 5:
		var a := -PI * 0.05 + PI * 1.1 * i / 4.0
		var tip := Vector2(cos(a) * _rng.randf_range(16, 24), sin(a) * 5.0 + 2.0)
		_branch_line(Vector2(0, -3), tip, 5.0, 1.5, wood.darkened(0.15))

	# Ствол: изогнутый, сужается кверху.
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var segments := 7
	var wobble := _rng.randf_range(2.0, 5.0)
	for i in segments + 1:
		var k := float(i) / segments
		var w := lerpf(base_w, base_w * 0.42, k)
		var x := lean * k * k + sin(k * PI * 1.6 + flip) * wobble
		var y := -k * height * 0.72
		left.append(Vector2(x - w, y))
		right.append(Vector2(x + w, y))
	var trunk := left.duplicate()
	right.reverse()
	trunk.append_array(right)
	draw_colored_polygon(trunk, wood)
	# Тёмная сторона ствола и трещины коры.
	var shade := PackedVector2Array()
	right.reverse()
	for i in right.size():
		shade.append(right[i])
	for i in range(right.size() - 1, -1, -1):
		shade.append(right[i].lerp(left[i], 0.4))
	draw_colored_polygon(shade, BARK_DARK)
	for i in 4:
		var y0 := -_rng.randf_range(6.0, height * 0.6)
		var x0 := _rng.randf_range(-base_w * 0.5, base_w * 0.3) + lean * pow(-y0 / height, 2)
		draw_line(Vector2(x0, y0), Vector2(x0 + _rng.randf_range(-1.5, 1.5), y0 - _rng.randf_range(6, 12)),
			BARK_DARK, 1.2)

	# Мох и лишайник у основания.
	for i in 4:
		_ellipse(Vector2(_rng.randf_range(-base_w, base_w * 0.6), -_rng.randf_range(2.0, 14.0)),
			_rng.randf_range(3.0, 6.0), _rng.randf_range(2.0, 3.5), MOSS if i % 2 == 0 else MOSS_DARK)
	# Дупло.
	if _rng.randf() < 0.45:
		var hy := -height * _rng.randf_range(0.25, 0.45)
		_ellipse(Vector2(lean * 0.2 + _rng.randf_range(-2, 2), hy), 2.6, 4.2, Color(0.04, 0.03, 0.03))
	# Трутовики на стволе.
	for i in _rng.randi_range(0, 3):
		var fy := -height * _rng.randf_range(0.15, 0.55)
		var fx := (base_w * 0.8) * (-1.0 if _rng.randf() < 0.5 else 1.0) + lean * pow(-fy / height, 2)
		draw_colored_polygon(_half_ellipse(Vector2(fx, fy), 5.0, 2.6), Color(0.52, 0.46, 0.34))
		draw_line(Vector2(fx - 5, fy), Vector2(fx + 5, fy), Color(0.3, 0.25, 0.18), 1.0)

	# Сучья: от верхней части ствола, ветвятся.
	var top := Vector2(lean + sin(PI * 1.6 + flip) * wobble, -height * 0.72)
	var tips: Array[Vector2] = []
	var main_count := _rng.randi_range(3, 5)
	for i in main_count:
		var k := _rng.randf_range(0.55, 1.0)
		var start := Vector2(0, 0).lerp(top, k)
		var ang := -PI / 2 + _rng.randf_range(-1.15, 1.15)
		if i == 0:
			ang = -PI / 2 + _rng.randf_range(-0.25, 0.25)
			start = top
		var length := _rng.randf_range(22.0, 36.0)
		_grow_branch(start, ang, length, base_w * 0.55, 3, wood, tips)

	if with_leaves:
		# Редкая больная листва клочьями у концов веток.
		for t in tips:
			if _rng.randf() < 0.7:
				var col: Color = LEAVES[_rng.randi_range(0, LEAVES.size() - 1)]
				_blob(t, _rng.randf_range(8.0, 14.0), _rng.randf_range(6.0, 10.0), col)
				if _rng.randf() < 0.4:
					_blob(t + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-4, 4)),
						_rng.randf_range(5.0, 8.0), _rng.randf_range(4.0, 6.0), col.lightened(0.07))
	else:
		# Свисающий мох-«борода» с мёртвых сучьев.
		for t in tips:
			if _rng.randf() < 0.3:
				var length := _rng.randf_range(8, 18)
				for j in 3:
					var x := t.x + j * 1.6 - 1.6
					draw_line(Vector2(x, t.y), Vector2(x + _rng.randf_range(-2, 2), t.y + length - j * 3),
						Color(LICHEN, 0.75), 1.0)


func _grow_branch(from: Vector2, angle: float, length: float, width: float, depth: int,
		col: Color, tips: Array[Vector2]) -> void:
	# Узловатая ветка из двух отрезков с изломом.
	var mid := from + Vector2.from_angle(angle + _rng.randf_range(-0.35, 0.35)) * length * 0.5
	var end := mid + Vector2.from_angle(angle + _rng.randf_range(-0.45, 0.45)) * length * 0.5
	_branch_line(from, mid, width, width * 0.75, col)
	_branch_line(mid, end, width * 0.75, width * 0.5, col)
	if depth <= 1 or width < 1.2:
		tips.append(end)
		return
	var children := _rng.randi_range(1, 3)
	for i in children:
		var k := _rng.randf_range(0.5, 1.0)
		var start := mid.lerp(end, k) if i > 0 else end
		_grow_branch(start, angle + _rng.randf_range(-0.8, 0.8), length * _rng.randf_range(0.5, 0.75),
			width * 0.6, depth - 1, col, tips)


func _branch_line(a: Vector2, b: Vector2, wa: float, wb: float, col: Color) -> void:
	var n := (b - a).orthogonal().normalized()
	draw_colored_polygon(PackedVector2Array([a + n * wa * 0.5, b + n * wb * 0.5,
		b - n * wb * 0.5, a - n * wa * 0.5]), col)


# --- Камни --------------------------------------------------------------------

func _draw_boulder() -> void:
	_ellipse(Vector2(3, 2), 27, 10, SHADOW)
	var rx := _rng.randf_range(19.0, 24.0)
	var ry := _rng.randf_range(15.0, 20.0)
	var center := Vector2(0, -ry * 0.7)
	var pts := PackedVector2Array()
	var count := 11
	for i in count:
		var a := TAU * i / count
		var r := _rng.randf_range(0.82, 1.08)
		var p := Vector2(cos(a) * rx * r, sin(a) * ry * r)
		if p.y > ry * 0.45:  # плоское основание на земле
			p.y = ry * 0.45 + (p.y - ry * 0.45) * 0.3
		pts.append(center + p)
	draw_colored_polygon(pts, STONE_DARK)
	# Освещённая верхняя грань.
	var lit := PackedVector2Array()
	for p in pts:
		lit.append(center + (p - center) * 0.86 + Vector2(-2, -3))
	draw_colored_polygon(lit, STONE)
	var cap := PackedVector2Array()
	for p in pts:
		if p.y < center.y + 2:
			cap.append(center + (p - center) * 0.7 + Vector2(-3, -5))
	if cap.size() >= 3:
		draw_colored_polygon(cap, STONE_LIGHT)
	# Трещина.
	var c0 := center + Vector2(_rng.randf_range(-6, 6), -ry * 0.4)
	draw_polyline(PackedVector2Array([c0, c0 + Vector2(3, 6), c0 + Vector2(1, 12)]), STONE_DARK.darkened(0.3), 1.2)
	# Мох шапкой сверху и сбоку.
	for i in _rng.randi_range(3, 6):
		var p := center + Vector2(_rng.randf_range(-rx * 0.7, rx * 0.6), _rng.randf_range(-ry * 0.9, -ry * 0.1))
		_blob(p, _rng.randf_range(4.0, 9.0), _rng.randf_range(2.5, 4.5), MOSS if i % 2 == 0 else MOSS_DARK)
	for i in 3:
		var p := center + Vector2(_rng.randf_range(-rx * 0.6, rx * 0.6), _rng.randf_range(-ry * 0.4, ry * 0.2))
		draw_circle(p, _rng.randf_range(1.0, 2.0), LICHEN)


func _draw_stones() -> void:
	for i in _rng.randi_range(3, 5):
		var p := Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-9, 9))
		var rx := _rng.randf_range(3.5, 7.5)
		var ry := rx * _rng.randf_range(0.5, 0.75)
		_ellipse(p + Vector2(1.5, 1.5), rx, ry, SHADOW)
		_ellipse(p, rx, ry, STONE_DARK)
		_ellipse(p + Vector2(-0.8, -1.2), rx * 0.8, ry * 0.7, STONE)
		if _rng.randf() < 0.7:
			_ellipse(p + Vector2(0, -ry * 0.5), rx * 0.6, ry * 0.45, MOSS)


# --- Мелочь на земле -------------------------------------------------------------

func _draw_branches() -> void:
	for i in _rng.randi_range(2, 4):
		var c := Vector2(_rng.randf_range(-12, 12), _rng.randf_range(-6, 6))
		var a := _rng.randf_range(0, TAU)
		var half := _rng.randf_range(10.0, 20.0)
		var dir := Vector2(cos(a), sin(a) * 0.5).normalized()
		var p0 := c - dir * half
		var p1 := c + dir * half
		var col: Color = BARK.lerp(DEAD_WOOD, _rng.randf())
		draw_line(p0 + Vector2(1, 1.5), p1 + Vector2(1, 1.5), SHADOW, 3.0)
		draw_line(p0, p1, col, 2.5)
		# Сучки.
		for j in _rng.randi_range(1, 3):
			var k := _rng.randf_range(0.2, 0.8)
			var s := p0.lerp(p1, k)
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			var twig := dir.rotated(side * _rng.randf_range(0.5, 1.0)) * _rng.randf_range(4.0, 8.0)
			draw_line(s, s + Vector2(twig.x, twig.y * 0.6), col.darkened(0.1), 1.3)


func _draw_stump() -> void:
	_ellipse(Vector2(3, 2), 16, 6, SHADOW)
	for i in 4:
		var a := PI * 0.1 + PI * 0.8 * i / 3.0
		_branch_line(Vector2(0, -2), Vector2(cos(a) * 14, sin(a) * 4 + 1), 4.0, 1.2, BARK.darkened(0.15))
	var r := _rng.randf_range(8.0, 10.0)
	var h := _rng.randf_range(10.0, 15.0)
	draw_rect(Rect2(-r, -h, r * 2, h), BARK)
	draw_rect(Rect2(r * 0.2, -h, r * 0.8, h), BARK_DARK)
	_ellipse(Vector2(0, 0), r, r * 0.4, BARK)
	# Срез с кольцами, трухлявая серединка.
	_ellipse(Vector2(0, -h), r, r * 0.4, Color(0.36, 0.29, 0.2))
	_ellipse_outline(Vector2(0, -h), r * 0.65, r * 0.26, Color(0.26, 0.2, 0.14), 1.0)
	_ellipse(Vector2(0, -h), r * 0.35, r * 0.14, Color(0.15, 0.11, 0.08))
	_blob(Vector2(-r * 0.6, -h * 0.4), 4.0, 3.0, MOSS)


func _draw_dead_grass() -> void:
	for i in _rng.randi_range(14, 22):
		var base := Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-9, 9))
		var h := _rng.randf_range(7.0, 15.0)
		var bend := _rng.randf_range(-6.0, 6.0)
		var col: Color = DRY_GRASS[_rng.randi_range(0, DRY_GRASS.size() - 1)]
		var mid := base + Vector2(bend * 0.3, -h * 0.55)
		var tip := base + Vector2(bend, -h)
		draw_polyline(PackedVector2Array([base, mid, tip]), col, 1.3, true)


func _draw_toadstools() -> void:
	var sick := _rng.randf() < 0.5
	for i in _rng.randi_range(3, 6):
		var p := Vector2(_rng.randf_range(-16, 16), _rng.randf_range(-7, 7))
		var s := _rng.randf_range(0.7, 1.25)
		var cap_col := Color(0.7, 0.66, 0.54) if sick else Color(0.43, 0.22, 0.15)
		_ellipse(p + Vector2(1, 1), 4 * s, 1.6 * s, SHADOW)
		draw_line(p, p + Vector2(0, -7 * s), Color(0.76, 0.73, 0.64), 2.0 * s)
		draw_colored_polygon(_half_ellipse(p + Vector2(0, -7 * s), 5 * s, 4 * s), cap_col)
		draw_line(p + Vector2(-5 * s, -7 * s), p + Vector2(5 * s, -7 * s), cap_col.darkened(0.35), 1.0)
		if not sick:
			draw_circle(p + Vector2(-1.5 * s, -9 * s), 0.9 * s, Color(0.8, 0.76, 0.66))


# --- Примитивы -----------------------------------------------------------------

## Неровное пятно (крона, мох): эллипс с рваным краем.
func _blob(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var n := 12
	for i in n:
		var a := TAU * i / n
		var r := _rng.randf_range(0.7, 1.15)
		pts.append(center + Vector2(cos(a) * rx * r, sin(a) * ry * r))
	draw_colored_polygon(pts, col)


func _half_ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _ellipse(center: Vector2, rx: float, ry: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, c)


func _ellipse_outline(center: Vector2, rx: float, ry: float, c: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 21:
		var a := TAU * i / 20.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, c, width, true)
