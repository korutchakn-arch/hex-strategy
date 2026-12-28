class_name FightMoves
extends RefCounted
## Словарь манёвров (один на ход, бесплатно) и приёмов (за выносливость).

enum Maneuver { ATTACK, ON_THE_MOVE, ALL_OUT_ATTACK, ALL_OUT_DEFENSE, FEINT, WAIT, REST }
enum Technique { NONE, RUSH, POWER, FLURRY }

const MANEUVER_NAMES := {
	Maneuver.ATTACK: "Атака",
	Maneuver.ON_THE_MOVE: "На ходу",
	Maneuver.ALL_OUT_ATTACK: "Тотальная атака",
	Maneuver.ALL_OUT_DEFENSE: "Тотальная защита",
	Maneuver.FEINT: "Финт",
	Maneuver.WAIT: "Ожидание",
	Maneuver.REST: "Передышка",
}

const TECHNIQUE_NAMES := {
	Technique.NONE: "Без приёма",
	Technique.RUSH: "Героический рывок",
	Technique.POWER: "Мощный удар",
	Technique.FLURRY: "Шквал ударов",
}


static func maneuver_hint(id: int, b: FightBalance) -> String:
	match id:
		Maneuver.ATTACK:
			return "Шаг на 1 клетку и удар в полную силу."
		Maneuver.ON_THE_MOVE:
			return "Весь ход и удар вполсилы. Уходя от врага, получишь удар вдогонку."
		Maneuver.ALL_OUT_ATTACK:
			return "До 2 клеток и удар +%d. До своего следующего хода ты без защиты, щита и уворота." % b.all_out_attack_bonus
		Maneuver.ALL_OUT_DEFENSE:
			return "Шаг на 1 клетку, без удара. Защита +%d до своего следующего хода." % b.all_out_defense_bonus
		Maneuver.FEINT:
			return "Шаг на 1 клетку и обман врага рядом, если твоя атака выше его атаки. Разница снизит его защиту на один следующий удар, твой или союзника."
		Maneuver.WAIT:
			return "Шаг на 1 клетку и ждать. Первый враг, который подойдёт к тебе спереди, сразу получит удар."
		_:
			return "Стоять без удара и вернуть %d выносливости." % b.rest_stamina


static func technique_hint(id: int, b: FightBalance) -> String:
	match id:
		Technique.RUSH:
			return "Весь ход и удар без штрафа. Уходя от врага, получишь удар вдогонку."
		Technique.POWER:
			return "Удар +%d. У силача с двуручным оружием щит от него не спасает." % b.power_bonus
		Technique.FLURRY:
			return "Два удара подряд."
		_:
			return ""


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
