class_name FightMoves
extends RefCounted
## Список манёвров (один на ход, бесплатно) и приёмов (за выносливость).
## Названия и подсказки лежат в data/texts.tres.

enum Maneuver { ATTACK, ON_THE_MOVE, ALL_OUT_ATTACK, ALL_OUT_DEFENSE, FEINT, COUNTER, REST }
enum Technique { NONE, RUSH, POWER, FLURRY }

## Ключи текстов в FightTexts.
const MANEUVERS := {
	Maneuver.ATTACK: "maneuver_attack",
	Maneuver.ON_THE_MOVE: "maneuver_on_the_move",
	Maneuver.ALL_OUT_ATTACK: "maneuver_all_out_attack",
	Maneuver.ALL_OUT_DEFENSE: "maneuver_all_out_defense",
	Maneuver.FEINT: "maneuver_feint",
	Maneuver.COUNTER: "maneuver_counter",
	Maneuver.REST: "maneuver_rest",
}
const TECHNIQUES := {
	Technique.RUSH: "technique_rush",
	Technique.POWER: "technique_power",
	Technique.FLURRY: "technique_flurry",
}


static func maneuver_name(id: int) -> String:
	return FightTexts.of(MANEUVERS[id])


static func maneuver_hint(id: int, b: FightBalance) -> String:
	var bonus := 0
	match id:
		Maneuver.ALL_OUT_ATTACK: bonus = b.all_out_attack_bonus
		Maneuver.ALL_OUT_DEFENSE: bonus = b.all_out_defense_bonus
		Maneuver.REST: bonus = b.rest_stamina
	return FightTexts.of(MANEUVERS[id] + "_hint", {"bonus": bonus})


static func technique_name(id: int) -> String:
	return FightTexts.of(TECHNIQUES[id])


static func technique_hint(id: int, b: FightBalance) -> String:
	return FightTexts.of(TECHNIQUES[id] + "_hint", {"bonus": b.power_bonus})


static func technique_cost(id: int, b: FightBalance) -> int:
	match id:
		Technique.RUSH: return b.rush_cost
		Technique.POWER: return b.power_cost
		Technique.FLURRY: return b.flurry_cost
		_: return 0


static func can_strike(maneuver: int) -> bool:
	return maneuver in [Maneuver.ATTACK, Maneuver.ON_THE_MOVE, Maneuver.ALL_OUT_ATTACK, Maneuver.FEINT]


## Приёмы сочетаются с атакой, а рывок и мощный удар ещё и с тотальной атакой.
static func allows_technique(maneuver: int, technique: int) -> bool:
	match maneuver:
		Maneuver.ATTACK: return true
		Maneuver.ALL_OUT_ATTACK: return technique != Technique.FLURRY
		_: return technique == Technique.NONE
