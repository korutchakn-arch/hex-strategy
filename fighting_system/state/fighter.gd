class_name Fighter
extends RefCounted
## Состояние бойца в бою. Производные числа считает FightStats.

var id: int
var side: int
var def: FighterDef
var coord: Vector2i
## Направление взгляда: индекс в Hex.DIRECTIONS.
var facing: int = 0
## Где боец стоял в начале своего хода (для обхода со спины).
var turn_start: Vector2i
var hp: int
var stamina: int
## Общая полоска брони и прочность щита.
var armor: int
var shield: int
## Оставшиеся броски на поясе.
var throws: int = 0
## Тратить ли выносливость на уворот, блок и парирование.
var defense_ready: bool = true
## Потраченные за раунд заряды защиты и увороты среди них (каждый следующий дороже).
var charges_used: int = 0
var dodges_used: int = 0
## Тотальная защита: больше зарядов и сильнее блок до своего хода.
var total_defense: bool = false
## Встречный удар: его получит первый, кто сам подойдёт.
var intercept_ready: bool = false
## Стена копий: удар получит каждый подошедший и остановится.
var wall: bool = false
## После тотальной атаки активной защиты нет до своего следующего хода.
var exposed: bool = false
## Обманут финтом: следующий удар любого врага нельзя отбить, и он сжигает заряд защиты.
## feint_by — кто обманул, feint_turns — сколько ещё концов его хода финт живёт.
var feinted: bool = false
var feint_by: int = -1
var feint_turns: int = 0
## Сколько ходов подряд бойца не касались удары (ИИ по нему теряет терпение).
var idle_turns: int = 0


func _init(fighter_def: FighterDef, fighter_side: int, at: Vector2i, look: int) -> void:
	def = fighter_def
	side = fighter_side
	coord = at
	turn_start = at
	facing = look
	hp = FightStats.max_hp(def)
	stamina = FightStats.max_stamina(def)
	armor = FightStats.max_armor(def)
	shield = FightStats.max_shield(def)
	if FightStats.thrown(def) != null:
		throws = FightStats.thrown(def).throws


func is_alive() -> bool:
	return hp > 0


func charges_left() -> int:
	var bonus := FightStats.BALANCE.total_defense_charges if total_defense else 0
	return maxi(0, FightStats.defense_charges(def) + bonus - charges_used)


func copy() -> Fighter:
	var f := Fighter.new(def, side, coord, facing)
	for key: String in ["id", "turn_start", "hp", "stamina", "armor", "shield", "throws", "defense_ready",
			"charges_used", "dodges_used", "total_defense", "intercept_ready", "wall", "exposed", "feinted", "feint_by",
			"feint_turns", "idle_turns"]:
		f.set(key, get(key))
	return f
