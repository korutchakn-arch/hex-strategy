extends GutTest
## Тесты захвата объектов, дохода и караванов
## (rules/capture_rules.gd, rules/economy_rules.gd).

var map: WorldMap
var clock: GameClock
var squad: Squad


func before_each() -> void:
	map = WorldMapGenerator.generate(42)
	clock = GameClock.new(map.start_regions.size(), 7)
	squad = map.squads[0]


func _object(id: String, player: int = 0) -> MapObject:
	for o in map.objects_of_type(id):
		if map.region(o.region_id).zone == player:
			return o
	return null


func _stand_at(object: MapObject) -> void:
	squad.region_id = object.region_id
	squad.position = CaptureRules.approach_point(map, object)
	squad.waypoints.clear()


func test_every_start_zone_has_guarded_neutral_objects() -> void:
	for s in [1, 2, 3, 42, 777, 2026, 12345]:
		var m := WorldMapGenerator.generate(s)
		assert_eq(WorldMapGenerator.validate(m), PackedStringArray(), "seed %d" % s)
		for id in ["lumber_mill", "ore_mine", "altar"]:
			assert_eq(m.objects_of_type(id).size(), 2, "seed %d: %s" % [s, id])
			for o in m.objects_of_type(id):
				assert_eq(o.owner, -1)
				assert_true(CaptureRules.is_guarded(o))


func test_approach_point_is_in_region_and_in_reach() -> void:
	for o in map.objects:
		if o.def.capturable:
			_stand_at(o)
			assert_true(CaptureRules.can_capture(squad, o))
			assert_true(Geometry2D.is_point_in_polygon(squad.position, map.region(o.region_id).polygon))


func test_cannot_capture_from_afar_or_own() -> void:
	var mill := _object("lumber_mill")
	assert_false(CaptureRules.can_capture(squad, mill), "отряд ещё далеко")
	_stand_at(mill)
	mill.owner = 0
	assert_false(CaptureRules.can_capture(squad, mill), "объект уже свой")
	assert_false(CaptureRules.can_capture(squad, null))


func test_guarded_object_needs_battle() -> void:
	var mill := _object("lumber_mill")
	_stand_at(mill)
	assert_false(CaptureRules.capture(squad, mill))
	assert_eq(mill.owner, -1)


func test_battle_uses_guards_of_object() -> void:
	var altar := _object("altar")
	var battle := CaptureRules.create_battle(map, clock, squad, altar)
	var names := battle.groups[1].units.map(func(u: Unit) -> String: return u.def.id)
	assert_eq(names, ["guard_cultist", "guard_crypt_knight", "guard_cultist"])
	var again := CaptureRules.create_battle(map, clock, squad, altar)
	assert_eq(battle.seed_value, again.seed_value, "тот же час, тот же бой")


func test_victory_captures_and_removes_guards() -> void:
	var mine := _object("ore_mine")
	_stand_at(mine)
	CaptureRules.apply_battle(map, clock, squad, mine, CaptureRules.Outcome.VICTORY)
	assert_eq(mine.owner, 0)
	assert_false(CaptureRules.is_guarded(mine))
	assert_eq(EconomyRules.daily_income(map, 0), {"gold": 100, "iron": 10})


func test_defeat_sends_squad_home_and_burns_day() -> void:
	var mine := _object("ore_mine")
	_stand_at(mine)
	var battle := CaptureRules.create_battle(map, clock, squad, mine)
	battle.groups[1].units[0].hp = 0
	CaptureRules.apply_battle(map, clock, squad, mine, CaptureRules.Outcome.DEFEAT)
	assert_eq(mine.owner, -1)
	assert_eq(mine.garrison.alive_units().size(), mine.def.guards.size(), "охрана снова в полном составе")
	assert_true(map.region(map.start_regions[0]).neighbors.has(squad.region_id))
	assert_true(clock.is_turn_over())


func test_wounds_and_deaths_stay_after_battle() -> void:
	var mine := _object("ore_mine")
	_stand_at(mine)
	var team := squad.group.units.duplicate()
	var battle := CaptureRules.create_battle(map, clock, squad, mine)
	assert_eq(battle.groups[0].units, team, "в бою сами бойцы отряда")
	team[0].hp = 0
	team[1].hp = 5
	CaptureRules.apply_battle(map, clock, squad, mine, CaptureRules.Outcome.VICTORY)
	assert_eq(squad.group.alive_units().size(), 2)
	var next := CaptureRules.create_battle(map, clock, squad, _object("altar"))
	assert_eq(next.groups[0].units.size(), 2, "погибший в следующий бой не выходит")
	SquadSetup.new_day(map)
	assert_eq(squad.group.units.size(), 2)
	assert_eq(team[1].hp, 15, "за ночь треть здоровья")
	assert_eq(team[2].hp, team[2].def.max_hp, "не больше полного")


func test_fallen_squad_is_replaced() -> void:
	for unit in squad.group.units:
		unit.hp = 0
	CaptureRules.apply_battle(map, clock, squad, _object("altar"), CaptureRules.Outcome.DEFEAT)
	assert_eq(squad.group.alive_units().size(), SquadSetup.STARTING_UNITS.size())


func test_retreat_changes_nothing() -> void:
	var mine := _object("ore_mine")
	_stand_at(mine)
	var at := squad.position
	CaptureRules.apply_battle(map, clock, squad, mine, CaptureRules.Outcome.RETREAT)
	assert_eq([mine.owner, squad.position, clock.minutes_spent], [-1, at, 0.0])
	assert_true(CaptureRules.is_guarded(mine))


func test_gold_is_instant_and_iron_rides_caravan() -> void:
	_object("ore_mine").owner = 0
	EconomyRules.collect_income(map)
	assert_eq(map.treasuries[0].amount("gold"), 100)
	assert_eq(map.treasuries[0].amount("iron"), 0, "железо ещё в пути")
	assert_eq(EconomyRules.in_transit(map, 0), {"iron": 10})
	assert_eq(map.caravans.size(), 1)
	EconomyRules.advance_caravans(map, 1, 100000.0)
	assert_eq(map.caravans.size(), 1, "чужие часы мой караван не двигают")
	EconomyRules.advance_caravans(map, 0, 30.0)
	assert_eq(map.treasuries[0].amount("iron"), 0)
	EconomyRules.advance_caravans(map, 0, 100000.0)
	assert_eq(map.treasuries[0].amount("iron"), 10)
	assert_eq(map.caravans.size(), 0)


func test_caravan_moves_with_squad_clock() -> void:
	_object("lumber_mill").owner = 0
	EconomyRules.collect_income(map)
	var start := map.caravans[0].position
	assert_eq(ClockRules.advance_world(map, clock, 60.0), 0.0)
	assert_eq(map.caravans[0].position, start, "отряд стоит, время стоит")
	MovementRules.order_move(map, squad, map.region(map.start_regions[1]).center)
	ClockRules.advance_world(map, clock, 60.0)
	assert_ne(map.caravans[0].position, start)


func test_week_of_income_through_game() -> void:
	Game.new_world(42)
	for o in Game.world_map.objects:
		if o.def.id == "ore_mine" and Game.world_map.region(o.region_id).zone == 0:
			o.owner = 0
	while not Game.clock.finished:
		Game.end_turn()
	# Шесть утр между семью сутками; последний караван успевает за сутки.
	assert_eq(Game.world_map.treasuries[0].amount("gold"), 600)
	assert_eq(Game.world_map.treasuries[0].amount("iron"), 60)


func test_treasury_round_trip() -> void:
	var t := Treasury.new()
	t.add("wood", 7)
	assert_eq(Treasury.from_dict(t.to_dict()).amount("wood"), 7)


func test_income_uses_known_resources() -> void:
	for o in map.objects:
		for id: String in o.def.income:
			assert_not_null(ResourceDefs.by_id(id), id)


func test_placeholder_art_is_listed_and_fits_atlas() -> void:
	var listed := FileAccess.get_file_as_string("res://AI_CONTENT.md")
	for file in DirAccess.get_files_at("res://data/units"):
		var def := load("res://data/units/" + file) as UnitDef
		if def == null or not def.placeholder_art:
			continue
		assert_string_contains(listed, file)
		for part in def.sprite_body:
			var tex: Texture2D = load(part.path_join(CharacterSheet.ATLAS_FILE))
			assert_eq(tex.get_size(), Vector2(CharacterSheet.atlas_columns(), 8) * CharacterSheet.FRAME, file)


## Баланс: полный отряд, который просто идёт вперёд и бьёт первого попавшегося,
## должен брать любой объект. ИИ за игрока воюет лучше живого новичка, поэтому
## по боям ИИ против ИИ судить нельзя.
func test_plain_charge_beats_every_guard() -> void:
	for id in ["lumber_mill", "ore_mine", "altar"]:
		var guards: Array[UnitDef] = _object(id).def.guards
		var wins := 0
		for s in 8:
			var battle := BattleSetup.create_battle(s * 31 + 3, "forest", guards)
			for step in 700:
				if BattleRules.is_finished(battle):
					break
				var by_ai := battle.group_of(battle.active_unit()).side == BattleSetup.SIDE_ENEMY
				BattleRules.execute(battle, BattleAI.choose_command(battle) if by_ai else _charge(battle))
			if BattleRules.winner_side(battle) == BattleSetup.SIDE_PLAYER:
				wins += 1
		assert_gte(wins, 7, "%s: побед %d из 8" % [id, wins])


func _charge(battle: Battle) -> BattleCommand:
	var unit := battle.active_unit()
	var targets := BattleRules.attackable_targets(battle, unit)
	if not targets.is_empty():
		return AttackCommand.new(unit.id, targets[0].id)
	var goal := battle.center_cell()
	var nearest := 1000
	for enemy in Vision.visible_enemies(battle, BattleSetup.SIDE_PLAYER):
		if Hex.distance(unit.coord, enemy.coord) < nearest:
			nearest = Hex.distance(unit.coord, enemy.coord)
			goal = enemy.coord
	var best := unit.coord
	for cell: Vector2i in BattleRules.reachable_cells(battle, unit):
		if Hex.distance(cell, goal) < Hex.distance(best, goal):
			best = cell
	return MoveCommand.new(unit.id, best) if best != unit.coord else WaitCommand.new(unit.id)
