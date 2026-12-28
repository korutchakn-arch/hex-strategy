class_name FightMoves
extends RefCounted
## Приёмы хотбара: за ход один, после движения. Названия и подсказки в data/texts.tres.

enum Technique { STRIKE, CHARGE, FEINT, FLURRY, ALL_OUT, TOTAL_DEFENSE, COUNTER, REST, RETREAT,
	GAP, CRUSH, WALL, PULL, PUSH, AIM, THROW, SWAP }

## Приёмы, для которых нужно особое оружие.
const TRICKS := {
	Technique.GAP: FightGear.Trick.GAP,
	Technique.CRUSH: FightGear.Trick.CRUSH,
	Technique.WALL: FightGear.Trick.WALL,
	Technique.PULL: FightGear.Trick.HOOK,
	Technique.PUSH: FightGear.Trick.HOOK,
	Technique.AIM: FightGear.Trick.AIM,
}
## Приёмы без урона: после них с «Атакой на бегу» не отойти.
const HARMLESS := [Technique.FEINT, Technique.TOTAL_DEFENSE, Technique.COUNTER, Technique.REST,
	Technique.WALL, Technique.SWAP]
## Приёмы, невозможные с луком в руках.
const MELEE_ONLY := [Technique.CHARGE, Technique.FEINT, Technique.FLURRY, Technique.ALL_OUT,
	Technique.COUNTER]

## Ключи текстов в FightTexts, в порядке кнопок.
const TECHNIQUES := {
	Technique.STRIKE: "technique_strike",
	Technique.GAP: "technique_gap",
	Technique.CRUSH: "technique_crush",
	Technique.WALL: "technique_wall",
	Technique.PULL: "technique_pull",
	Technique.PUSH: "technique_push",
	Technique.AIM: "technique_aim",
	Technique.THROW: "technique_throw",
	Technique.SWAP: "technique_swap",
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
		Technique.GAP: return b.gap_cost
		Technique.CRUSH: return b.crush_cost
		Technique.WALL: return b.wall_cost
		Technique.PULL, Technique.PUSH: return b.hook_cost
		Technique.AIM: return b.aim_cost
		Technique.THROW: return b.throw_cost
		_: return 0


## Нужно ли выбирать врага.
static func needs_target(id: int) -> bool:
	return id not in [Technique.TOTAL_DEFENSE, Technique.COUNTER, Technique.REST, Technique.RETREAT,
		Technique.WALL, Technique.SWAP]


## Даёт ли этот приём снаряжение бойца: оружие в руках или пояс.
static func gear_allows(id: int, d: FighterDef) -> bool:
	var weapon := FightStats.weapon(d)
	if TRICKS.has(id):
		return weapon != null and weapon.trick == TRICKS[id]
	match id:
		Technique.THROW: return FightStats.thrown(d) != null
		Technique.SWAP: return FightStats.spare_weapon(d) != null
	return not (id in MELEE_ONLY and weapon != null and weapon.ranged)
