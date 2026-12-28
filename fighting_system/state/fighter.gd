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
## Выносливость, отложенная на выбранный, но ещё не выполненный приём.
## Защита её не трогает, поэтому обещанный приём всегда можно закончить.
var reserved: int = 0
## Сколько ударов принято с начала своего хода: каждый сбивает защиту.
var hits_taken: int = 0
## Тотальная защита действует до своего следующего хода.
var bracing: bool = false
## Встречный удар готов: его получит первый, кто подойдёт спереди.
var countering: bool = false
## Манёвр, выбранный на последнем своём ходу. Действует до следующего хода.
var maneuver: int = FightMoves.Maneuver.ATTACK
var technique: int = FightMoves.Technique.NONE
## Держать наготове защиту за выносливость (уворот или отчаянную защиту).
var defense_ready: bool = true
var defense_used: bool = false
var stalwart_used: bool = false
## Один удар вдогонку за раунд.
var pursuit_left: int = 1
## Сколько ходов подряд бойца не касались удары (ИИ по нему теряет терпение).
var idle_turns: int = 0
## Бойца обманули финтом: штраф его защите на один следующий удар любого врага.
## feint_by — кто обманул, feint_turns — сколько ещё концов его хода штраф живёт.
var feint_penalty: int = 0
var feint_by: int = -1
var feint_turns: int = 0


func _init(fighter_def: FighterDef, fighter_side: int, at: Vector2i, look: int) -> void:
	def = fighter_def
	side = fighter_side
	coord = at
	turn_start = at
	facing = look
	hp = FightStats.max_hp(def)
	stamina = FightStats.max_stamina(def)


func is_alive() -> bool:
	return hp > 0


## Сколько выносливости может потратить защита.
func spare_stamina() -> int:
	return stamina - reserved


func copy() -> Fighter:
	var f := Fighter.new(def, side, coord, facing)
	for key: String in ["id", "turn_start", "hp", "stamina", "reserved", "hits_taken", "bracing", "countering", "maneuver", "technique",
			"defense_ready", "defense_used", "stalwart_used", "pursuit_left", "idle_turns",
			"feint_penalty", "feint_by", "feint_turns"]:
		f.set(key, get(key))
	return f
