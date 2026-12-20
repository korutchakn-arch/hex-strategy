class_name VisionRules
extends RefCounted
## Слой 3, правила. Обзор отрядов на карте мира: конус по направлению
## взгляда (как в Project Zomboid) плюс небольшой круг вокруг отряда.
## Горы закрывают то, что за ними, если отряд сам не стоит в горах.

## Шаг проверки линии видимости в единицах карты.
const RAY_STEP := 24.0
const BLOCKING_TAGS := ["mountain"]


## Точка видна отряду без учёта препятствий (только форма обзора).
static func in_view_shape(squad: Squad, point: Vector2) -> bool:
	var to_point := point - squad.position
	var dist := to_point.length()
	if dist <= squad.vision_near:
		return true
	if dist > squad.vision_range:
		return false
	var half := deg_to_rad(squad.vision_angle_deg) * 0.5
	return absf(squad.facing.angle_to(to_point)) <= half


## Линия видимости от отряда до точки не перекрыта горами.
static func has_line_of_sight(map: WorldMap, squad: Squad, point: Vector2) -> bool:
	var from_region := map.region(squad.region_id)
	if _blocks(from_region):
		return true  # с гор видно всё
	var dist := squad.position.distance_to(point)
	var dir := (point - squad.position) / maxf(dist, 0.001)
	var target_region := map.region_at(point)
	var t := RAY_STEP
	while t < dist - RAY_STEP * 0.5:
		var r := map.region_at(squad.position + dir * t)
		if r != null and r != target_region and r != from_region and _blocks(r):
			return false
		t += RAY_STEP
	return true


static func _blocks(region: MapRegion) -> bool:
	for tag in BLOCKING_TAGS:
		if region.biome.tags.has(tag):
			return true
	return false


## Регион виден, если видна хоть одна его опорная точка: центр или
## вершины, подтянутые к центру (чтобы край конуса задевал регионы честно).
static func is_region_visible(map: WorldMap, squad: Squad, region: MapRegion) -> bool:
	if region.id == squad.region_id:
		return true
	if squad.position.distance_to(region.center) > squad.vision_range + 80.0:
		return false
	var points := PackedVector2Array([region.center])
	for v in region.polygon:
		points.append(region.center.lerp(v, 0.7))
	for p in points:
		if in_view_shape(squad, p) and has_line_of_sight(map, squad, p):
			return true
	return false


## Пересчитать туман игрока по всем его отрядам. Возвращает true, если
## список разведанных регионов изменился (отображению нужно обновиться).
static func update_fog(map: WorldMap, player: int) -> bool:
	var fog := map.fog[player]
	var changed := false
	fog.visible.fill(0)
	for squad in map.squads:
		if squad.owner != player:
			continue
		for r in map.regions:
			if fog.visible[r.id] == 0 and is_region_visible(map, squad, r):
				fog.visible[r.id] = 1
				if fog.explored[r.id] == 0:
					fog.explored[r.id] = 1
					changed = true
	return changed


## Направить взгляд отряда на точку (когда отряд стоит).
static func look_at(squad: Squad, point: Vector2) -> void:
	var dir := point - squad.position
	if dir.length() > 1.0:
		squad.facing = dir.normalized()
