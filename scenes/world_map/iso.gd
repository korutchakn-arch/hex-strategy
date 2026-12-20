class_name Iso
extends RefCounted
## Слой 4, отображение. Изометрическая проекция карты мира (ромб 2:1).
## Правила и состояние работают в плоских координатах карты, а на экран
## точки переводятся только здесь.

## Масштаб: длина единицы карты по экрану.
const SCALE := 0.8


static func transform() -> Transform2D:
	return Transform2D(Vector2(SCALE, SCALE * 0.5), Vector2(-SCALE, SCALE * 0.5), Vector2.ZERO)


static func to_screen(map_point: Vector2) -> Vector2:
	return transform() * map_point


static func to_map(screen_point: Vector2) -> Vector2:
	return transform().affine_inverse() * screen_point
