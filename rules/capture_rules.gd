class_name CaptureRules
extends RefCounted
## Слой 3, правила. Захват объектов карты: отряд подходит к объекту,
## побеждает охрану, и объект переходит к игроку. Разбитая охрана больше
## не появляется.

enum Outcome { VICTORY, DEFEAT, RETREAT }

## Насколько близко (в единицах карты) нужно подойти, чтобы взаимодействовать.
const REACH := 60.0
## Где отряд встаёт у объекта: перед ним, ближе к зрителю.
const APPROACH := Vector2(34, 34)


## Объект захвата в регионе или null.
static func capturable_in_region(map: WorldMap, region_id: int) -> MapObject:
	for o in map.objects_in_region(region_id):
		if o.def.capturable:
			return o
	return null


## Точка, куда идёт отряд, чтобы подойти к объекту. Не выходит за его регион.
static func approach_point(map: WorldMap, object: MapObject) -> Vector2:
	var polygon := map.region(object.region_id).polygon
	for k: float in [1.0, 0.75, 0.5]:
		var p := object.position + APPROACH * k
		if Geometry2D.is_point_in_polygon(p, polygon):
			return p
	return object.position


static func is_guarded(object: MapObject) -> bool:
	return not object.garrison.is_defeated()


## Может ли отряд сейчас захватить объект (или напасть на его охрану).
static func can_capture(squad: Squad, object: MapObject) -> bool:
	return object != null and object.def.capturable and object.owner != squad.owner \
			and squad.region_id == object.region_id and not squad.is_moving() \
			and squad.position.distance_to(object.position) <= REACH


## Занять объект без охраны. Возвращает false, если нельзя.
static func capture(squad: Squad, object: MapObject) -> bool:
	if not can_capture(squad, object) or is_guarded(object):
		return false
	object.owner = squad.owner
	return true


## Бой с охраной объекта. Бьются копии бойцов гарнизона: если отряд отступил
## или проиграл, охрана остаётся в полном составе. От отряда выходят сами
## его живые бойцы, поэтому раны и гибель остаются на них после боя.
static func create_battle(map: WorldMap, clock: GameClock, squad: Squad, object: MapObject) -> Battle:
	var battle_seed := hash([map.seed_value, object.id, clock.day, roundi(clock.minutes_spent)])
	var enemies: Array[UnitDef] = []
	for unit in object.garrison.alive_units():
		enemies.append(unit.def)
	return BattleSetup.create_battle(battle_seed, map.region(object.region_id).biome.id, enemies,
		squad.group.alive_units())


## Применить исход боя к карте. Победа: охрана уничтожена, объект захвачен.
## Поражение (погибли все): у замка собирается новый отряд, остаток суток потерян.
## Отступление: отряд остаётся у объекта, охрана на месте.
## Новый отряд даётся бесплатно временно, пока в замке нет найма.
static func apply_battle(map: WorldMap, clock: GameClock, squad: Squad, object: MapObject,
		outcome: Outcome) -> void:
	match outcome:
		Outcome.VICTORY:
			object.garrison.units.clear()
			object.owner = squad.owner
		Outcome.DEFEAT:
			var home := WorldMapGenerator.squad_spot(map, squad.owner)
			MovementRules.stop(squad)
			squad.region_id = home.id
			squad.position = home.center
			SquadSetup.replace_fallen_squad(squad, map.seed_value, clock.day)
			ClockRules.spend(clock, clock.minutes_left())
