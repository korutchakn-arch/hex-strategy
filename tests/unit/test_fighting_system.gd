extends GutTest
## Тесты модуля fighting_system: атрибуты, нагрузка, взгляд, манёвры, приёмы, ИИ.

const M := FightMoves.Maneuver
const T := FightMoves.Technique
const DODGER := preload("res://fighting_system/data/fighters/dodger.tres")
const BRUTE := preload("res://fighting_system/data/fighters/brute.tres")
const STALWART := preload("res://fighting_system/data/fighters/stalwart.tres")

var b: FightBalance = FightStats.BALANCE


func _gear(props: Dictionary) -> FightGear:
	var g := FightGear.new()
	for key: String in props:
		g.set(key, props[key])
	return g


## Атака 10 против защиты 10 даёт ровно 100% урона, оружие 8.
func _def(strength := 10, agility := 10, constitution := 10, gear: Array[FightGear] = [],
		attack := 10, defense := 10) -> FighterDef:
	var d := FighterDef.new()
	d.strength = strength
	d.agility = agility
	d.constitution = constitution
	if gear.is_empty():
		gear = [_gear({"damage": 8})]
	d.gear = gear
	d.attack = attack
	d.defense = defense
	return d


## Первый ходит (ловкость 12), второй стоит на distance клеток и смотрит на него.
func _duel(first: FighterDef, second: FighterDef, distance := 1) -> Fight:
	var fight := Fight.new()
	for cell in Hex.cells_in_radius(5):
		fight.cells[cell] = true
	fight.add(Fighter.new(first, 0, Vector2i.ZERO, 0))
	fight.add(Fighter.new(second, 1, Vector2i(distance, 0), 3))
	FightingSystem.start(fight)
	return fight


func _skilled(attack: int, agility := 10, defense := 10) -> FighterDef:
	return _def(10, agility, 10, [], attack, defense)


func _do(fight: Fight, cmd: FightCommand) -> Array[Dictionary]:
	var result := FightingSystem.execute(fight, cmd)
	assert_eq(result["error"], "")
	return result["events"]


func _hits(events: Array[Dictionary]) -> Array[Dictionary]:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == "hit")


func test_each_attribute_gives_its_own_numbers() -> void:
	var base := _def()
	var strong := _def(12)
	assert_eq(FightStats.damage(strong), FightStats.damage(base) + 2)
	assert_gt(FightStats.free_weight(strong), FightStats.free_weight(base))
	var quick := _def(10, 12)
	assert_gt(FightStats.initiative(quick), FightStats.initiative(base))
	assert_eq(FightStats.damage(quick), FightStats.damage(base), "ближний урон только от силы")
	var tough := _def(10, 10, 12)
	assert_gt(FightStats.max_hp(tough), FightStats.max_hp(base))
	assert_gt(FightStats.max_stamina(tough), FightStats.max_stamina(base))
	for d: FighterDef in [strong, quick, tough]:
		assert_eq(FightStats.attack(d), 10, "атака не зависит от атрибутов")
		assert_eq(FightStats.defense(d), 10, "защита не зависит от атрибутов")

func test_load_steps_slow_down_and_strength_helps() -> void:
	var level := func(strength: int, kg: float) -> int:
		return FightStats.load_level(_def(strength, 10, 10, [_gear({"weight": kg})]))
	assert_eq(level.call(10, 15.0), 0)
	assert_eq(level.call(10, 15.1), 1)
	assert_eq(level.call(12, 18.0), 0)
	assert_eq(level.call(10, 100.0), 3)
	var heavy := _def(10, 10, 10, [_gear({"weight": 31.0})])
	assert_eq(FightStats.move(heavy), b.base_move - 2)
	assert_eq(FightStats.defense(heavy), FightStats.defense(_def()) - 2 * b.defense_per_load)


func test_arcs() -> void:
	var f := Fighter.new(_def(), 0, Vector2i.ZERO, 0)
	var arcs := Hex.DIRECTIONS.map(func(d: Vector2i) -> int: return FightingSystem.arc_of(f, d))
	assert_eq(arcs, [0, 0, 1, 2, 1, 0])


func test_attack_minus_defense_changes_damage_in_percent() -> void:
	var target := Fighter.new(_def(), 1, Vector2i(1, 0), 3)
	target.defense_ready = false
	for difference: int in [-4, 0, 4]:
		var attacker := Fighter.new(_skilled(10 + difference), 0, Vector2i.ZERO, 0)
		var hit := FightingSystem.forecast(attacker, target)
		assert_eq(hit["percent"], 100 + difference * b.percent_per_point)
		assert_eq(hit["damage"], roundi(8 * hit["percent"] / 100.0))


func test_every_hit_wounds() -> void:
	var weak := Fighter.new(_def(1, 10, 10, [_gear({"damage": 1})], 1), 0, Vector2i.ZERO, 0)
	var fortress := Fighter.new(_def(20, 10, 10, [_gear({"armor": 50, "shield": 25, "weight": 16.0})], 10, 25), 1, Vector2i(1, 0), 3)
	fortress.def.style = FighterDef.Style.STALWART
	fortress.bracing = true
	assert_eq(FightingSystem.forecast(weak, fortress)["percent"], b.min_percent)
	assert_eq(FightingSystem.forecast(weak, fortress)["damage"], 1)


func test_each_hit_taken_wears_defense_until_own_turn() -> void:
	var fight := _duel(_def(10, 12), _def())
	var target := fight.fighters[1]
	target.defense_ready = false
	_do(fight, FightCommand.strike(1))
	assert_eq(FightingSystem.defense_against(target, FightingSystem.Arc.FRONT), 10 - b.defense_per_hit_taken)
	_do(fight, FightCommand.end())
	assert_eq(fight.active(), target)
	assert_eq(FightingSystem.defense_against(target, FightingSystem.Arc.FRONT), 10)

func test_flank_halves_defense_and_back_ignores_it() -> void:
	var target := Fighter.new(_def(10, 10, 10, [_gear({"damage": 8, "shield": 4})]), 1, Vector2i(1, 0), 3)
	target.defense_ready = false
	var attacker := Fighter.new(_def(), 0, Vector2i.ZERO, 0)
	assert_eq(FightingSystem.forecast(attacker, target)["defense"], 14)
	target.facing = 1
	assert_eq(FightingSystem.forecast(attacker, target)["defense"], 7)
	target.facing = 0
	assert_eq(FightingSystem.forecast(attacker, target)["defense"], 0)
	# Начал ход перед лицом цели: за спину за один ход не забежать.
	attacker.turn_start = Vector2i(2, 0)
	assert_eq(FightingSystem.forecast(attacker, target)["arc"], FightingSystem.Arc.SIDE)

func test_flurry_beats_dodge() -> void:
	# Бьёт стойкий с его настоящими числами: первый удар мимо, второй ранит.
	var fight := _duel(STALWART, DODGER)
	while fight.active().id != 0:
		_do(fight, FightCommand.end())
	var target := fight.fighters[1]
	_do(fight, FightCommand.technique(T.FLURRY))
	var hits := _hits(_do(fight, FightCommand.strike(1)))
	assert_eq(hits[0]["reaction"], "dodge")
	assert_eq(hits[0]["damage"], 0)
	assert_eq(hits[1]["reaction"], "")
	assert_gt(hits[1]["damage"], 0)
	assert_eq(target.stamina, FightStats.max_stamina(DODGER) - b.dodge_cost)

func test_dodge_needs_light_armor() -> void:
	var heavy: FighterDef = DODGER.duplicate()
	heavy.gear = [_gear({"armor": 1, "weight": 16.0})] as Array[FightGear]
	assert_false(FightStats.style_active(heavy))
	assert_true(FightStats.style_active(DODGER))


func test_brute_power_ignores_shield() -> void:
	var attacker := Fighter.new(BRUTE, 0, Vector2i.ZERO, 0)
	var target := Fighter.new(STALWART, 1, Vector2i(1, 0), 3)
	target.defense_ready = false
	var shielded := FightStats.defense(STALWART) + FightStats.shield(STALWART)
	assert_gt(FightStats.shield(STALWART), 0)
	assert_eq(FightingSystem.forecast(attacker, target)["defense"], shielded)
	attacker.technique = T.POWER
	assert_eq(FightingSystem.forecast(attacker, target)["defense"], FightStats.defense(STALWART))

func test_stalwart_softens_only_first_hit() -> void:
	var fight := _duel(_def(18, 18), STALWART)
	fight.fighters[1].defense_ready = false
	_do(fight, FightCommand.technique(T.FLURRY))
	var hits := _hits(_do(fight, FightCommand.strike(1)))
	assert_eq(hits[0]["toughness"], b.stalwart_reduction)
	assert_eq(hits[1]["toughness"], 0)


func test_techniques_cost_stamina_and_ordinary_attack_is_free() -> void:
	var fight := _duel(_def(10, 12), _def())
	var me := fight.fighters[0]
	var before := me.stamina
	_do(fight, FightCommand.strike(1))
	assert_eq(me.stamina, before)
	fight = _duel(_def(10, 12), _def())
	_do(fight, FightCommand.technique(T.POWER))
	_do(fight, FightCommand.strike(1))
	assert_eq(fight.fighters[0].stamina, before - b.power_cost)
	fight = _duel(_def(10, 12), _def())
	fight.fighters[0].stamina = 1
	assert_ne(FightingSystem.validate(fight, FightCommand.technique(T.POWER)), "")


func test_all_out_attack_leaves_open() -> void:
	var fight := _duel(_def(10, 12), _def())
	_do(fight, FightCommand.maneuver(M.ALL_OUT_ATTACK))
	var hit: Dictionary = _hits(_do(fight, FightCommand.strike(1)))[0]
	assert_eq(hit["raw"], 8 + b.all_out_attack_bonus)
	_do(fight, FightCommand.end())
	assert_eq(FightingSystem.forecast(fight.fighters[1], fight.fighters[0])["defense"], 0)


func test_all_out_defense_and_rest() -> void:
	var fight := _duel(_def(10, 12), _def())
	var me := fight.fighters[0]
	_do(fight, FightCommand.maneuver(M.ALL_OUT_DEFENSE))
	assert_ne(FightingSystem.validate(fight, FightCommand.strike(1)), "")
	_do(fight, FightCommand.end())
	assert_eq(FightingSystem.defense_against(me, FightingSystem.Arc.FRONT), 10 + b.all_out_defense_bonus)
	_do(fight, FightCommand.end())
	me.stamina = 0
	_do(fight, FightCommand.maneuver(M.REST))
	_do(fight, FightCommand.end())
	assert_eq(me.stamina, b.rest_stamina)


func _feint(fight: Fight) -> void:
	_do(fight, FightCommand.maneuver(M.FEINT))
	_do(fight, FightCommand.strike(1))


func test_feint_penalty_is_attack_difference() -> void:
	var fight := _duel(_skilled(14, 12), _skilled(11))
	var target := fight.fighters[1]
	target.defense_ready = false
	_feint(fight)
	assert_eq(target.feint_penalty, 3)
	_do(fight, FightCommand.end())
	_do(fight, FightCommand.end())
	assert_eq(FightingSystem.forecast(fight.fighters[0], target)["defense"], 7)

func test_feint_works_for_one_strike_of_any_ally() -> void:
	var fight := _duel(_skilled(14, 12), _skilled(11))
	fight.add(Fighter.new(_skilled(9), 0, Vector2i(1, -1), 5))
	fight.queue.insert(1, 2)
	var target := fight.fighters[1]
	target.defense_ready = false
	target.facing = 2
	_feint(fight)
	_do(fight, FightCommand.end())
	assert_eq(fight.active().id, 2)
	var hit: Dictionary = _hits(_do(fight, FightCommand.strike(1)))[0]
	assert_eq(hit["feint"], 3)
	assert_eq(hit["defense"], 7)
	assert_eq(target.feint_penalty, 0)

func test_feint_needs_higher_attack() -> void:
	var fight := _duel(_skilled(12, 12), _skilled(12))
	_do(fight, FightCommand.maneuver(M.FEINT))
	assert_ne(FightingSystem.validate(fight, FightCommand.strike(1)), "")
	fight.fighters[0].def.attack = 13
	assert_eq(FightingSystem.validate(fight, FightCommand.strike(1)), "")

func test_feint_stops_dodge() -> void:
	var attacker := Fighter.new(_def(18), 0, Vector2i.ZERO, 0)
	var dodger := Fighter.new(DODGER, 1, Vector2i(1, 0), 3)
	assert_eq(FightingSystem.forecast(attacker, dodger)["reaction"], "dodge")
	dodger.feint_penalty = 1
	assert_eq(FightingSystem.forecast(attacker, dodger)["reaction"], "")

func test_unused_feint_expires_after_next_turn() -> void:
	var fight := _duel(_skilled(14, 12), _skilled(11))
	_feint(fight)
	for i in 2:
		_do(fight, FightCommand.end())
	assert_gt(fight.fighters[1].feint_penalty, 0)
	_do(fight, FightCommand.end())
	assert_eq(fight.fighters[1].feint_penalty, 0)


func test_counter_strikes_enemy_who_comes_close() -> void:
	var fight := _duel(_def(10, 12), _def(), 3)
	_do(fight, FightCommand.maneuver(M.COUNTER))
	assert_true(FightingSystem.reachable(fight).is_empty(), "без подшага")
	_do(fight, FightCommand.end())
	_do(fight, FightCommand.maneuver(M.ON_THE_MOVE))
	var hits := _hits(_do(fight, FightCommand.move(Vector2i(1, 0))))
	assert_eq(hits.size(), 1)
	assert_eq(hits[0]["attacker"], 0)
	assert_eq(hits[0]["reason"], "навстречу")

func test_leaving_enemy_provokes_but_careful_step_does_not() -> void:
	var fight := _duel(_def(10, 12), _def())
	assert_eq(_hits(_do(fight, FightCommand.move(Vector2i(-1, 0)))).size(), 0)
	fight = _duel(_def(10, 12), _def())
	_do(fight, FightCommand.maneuver(M.ON_THE_MOVE))
	assert_eq(_hits(_do(fight, FightCommand.move(Vector2i(-2, 0)))).size(), 1)


func test_defense_never_eats_stamina_of_chosen_technique() -> void:
	var fight := _duel(_def(10, 12), _def(14), 3)
	var me := fight.fighters[0]
	me.stamina = b.rush_cost
	fight.fighters[1].countering = true
	_do(fight, FightCommand.technique(T.RUSH))
	_do(fight, FightCommand.move(Vector2i(2, 0)))
	assert_eq(me.stamina, 0)


func test_death_on_own_turn_passes_turn() -> void:
	var fight := _duel(_def(10, 12), _def(18), 3)
	fight.add(Fighter.new(_def(10, 5), 0, Vector2i(-3, 0), 0))
	fight.queue.append(2)
	fight.fighters[0].hp = 1
	fight.fighters[0].stamina = 0
	fight.fighters[1].countering = true
	_do(fight, FightCommand.maneuver(M.ON_THE_MOVE))
	_do(fight, FightCommand.move(Vector2i(2, 0)))
	assert_false(fight.fighters[0].is_alive())
	assert_eq(fight.active().id, 1)


func test_ai_finishes_fight_and_replay_is_identical() -> void:
	var fight := _duel(DODGER, BRUTE, 3)
	var replay := _duel(DODGER, BRUTE, 3)
	for turn in 80:
		var me := fight.active()
		for cmd in FightAI.choose_turn(fight):
			if fight.active() != me:
				break
			_do(fight, cmd)
			_do(replay, cmd)
		if fight.winner() >= 0:
			break
	assert_gte(fight.winner(), 0)
	assert_eq(replay.winner(), fight.winner())
	for f in fight.fighters:
		assert_eq(replay.fighters[f.id].hp, f.hp)
		assert_eq(replay.fighters[f.id].coord, f.coord)
		assert_gte(f.stamina, 0)


func test_all_texts_are_filled_and_used() -> void:
	var texts: FightTexts = load(FightTexts.PATH)
	var gears: Array = []
	for file in DirAccess.get_files_at("res://fighting_system/data/gear"):
		gears.append(load("res://fighting_system/data/gear/" + file.trim_suffix(".remap")))
	for property in texts.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["type"] == TYPE_STRING:
			assert_ne(texts.get(property["name"]), "", property["name"])
	for id: int in FightMoves.MANEUVERS:
		assert_ne(FightMoves.maneuver_name(id), "")
		assert_false("{" in FightMoves.maneuver_hint(id, b), "число подставлено")
	for id: int in FightMoves.TECHNIQUES:
		assert_false("{" in FightMoves.technique_hint(id, b), "число подставлено")
	for d: FighterDef in [DODGER, BRUTE, STALWART]:
		assert_not_null(texts.get("fighter_" + d.id))
		assert_false("{" in FightStats.style_text(d), "число подставлено")
	assert_gt(gears.size(), 0)
	for gear: FightGear in gears:
		assert_not_null(texts.get("gear_" + gear.id), gear.id)
