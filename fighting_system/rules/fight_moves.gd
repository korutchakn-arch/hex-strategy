class_name FightMoves
extends RefCounted
## Приёмы хотбара: за ход один, после движения. Названия и подсказки в data/texts.tres.

enum Technique { STRIKE, CHARGE, FEINT, FLURRY, ALL_OUT, TOTAL_DEFENSE, COUNTER, REST, RETREAT }

## Ключи текстов в FightTexts.
const TECHNIQUES := {
	Technique.STRIKE: "technique_strike",
	Technique.CHARGE: "technique_charge",
	Technique.FEINT: "technique_feint",
	Technique.FLURRY: "technique_flurry",
	Technique.ALL_OUT: "technique_all_out",
	Technique.TOTAL_DEFENSE: "technique_total_defense",
	Technique.COUNTER: "technique_counter",
	Technique.REST: "technique_rest",
	Technique.RETREAT: "technique_retreat",
}


static func title(id: int) -> String:
	return FightTexts.of(TECHNIQUES[id])


static func hint(id: int, b: FightBalance) -> String:
	return FightTexts.of(TECHNIQUES[id] + "_hint", {
		"run": b.run_steps, "weak": b.disadvantage_percent, "charge": b.charge_steps,
		"strong": b.all_out_percent, "block": b.total_defense_absorb,
		"charges": b.total_defense_charges,
		"rest": b.rest_stamina, "retreat": b.retreat_steps})


static func cost(id: int, b: FightBalance) -> int:
	match id:
		Technique.CHARGE: return b.charge_cost
		Technique.FEINT: return b.feint_cost
		Technique.FLURRY: return b.flurry_cost
		Technique.ALL_OUT: return b.all_out_cost
		Technique.RETREAT: return b.retreat_cost
		_: return 0


## Нужно ли выбирать врага.
static func needs_target(id: int) -> bool:
	return id not in [Technique.TOTAL_DEFENSE, Technique.COUNTER, Technique.REST, Technique.RETREAT]
