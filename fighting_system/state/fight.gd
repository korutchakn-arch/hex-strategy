class_name Fight
extends RefCounted
## Состояние одного боя: поле, бойцы, очередь ходов. Случайности в системе нет,
## поэтому одинаковые команды всегда дают одинаковый бой.

var cells: Dictionary = {}    # Vector2i -> true
var blocked: Dictionary = {}  # Vector2i -> true: деревья, камни
var fighters: Array[Fighter] = []
var queue: Array[int] = []
var round_number: int = 1
## Что активный боец уже сделал в этот ход: пройденные до приёма клетки, потраченные
## очки хода, сам приём (-1 — ещё нет) и сколько клеток он может отойти после удара.
var steps: int = 0
var move_spent: int = 0
var acted: int = -1
var retreat_left: int = 0
var retreated: bool = false
## Приём был выстрелом или броском: «Атака на бегу» после него не работает.
var shot: bool = false


func add(fighter: Fighter) -> void:
	fighter.id = fighters.size()
	fighters.append(fighter)


func active() -> Fighter:
	return null if queue.is_empty() else fighters[queue[0]]


func at(cell: Vector2i) -> Fighter:
	for f in fighters:
		if f.is_alive() and f.coord == cell:
			return f
	return null


func enemies_of(fighter: Fighter) -> Array[Fighter]:
	var result: Array[Fighter] = []
	for f in fighters:
		if f.is_alive() and f.side != fighter.side:
			result.append(f)
	return result


## Окружён: врагов вплотную слишком много или шагнуть некуда.
func surrounded(fighter: Fighter) -> bool:
	var near := 0
	for enemy in enemies_of(fighter):
		if Hex.distance(enemy.coord, fighter.coord) == 1:
			near += 1
	if near >= FightStats.BALANCE.surround_count:
		return true
	for cell in Hex.neighbors(fighter.coord):
		if cells.has(cell) and not blocked.has(cell) and at(cell) == null:
			return false
	return near > 0


## Клетки, куда нельзя встать бойцу.
func obstacles(except: Fighter) -> Dictionary:
	var result := blocked.duplicate()
	for f in fighters:
		if f.is_alive() and f != except:
			result[f.coord] = true
	return result


## Сторона-победитель или -1, пока бой идёт.
func winner() -> int:
	var sides: Dictionary = {}
	for f in fighters:
		if f.is_alive():
			sides[f.side] = true
	return int(sides.keys()[0]) if sides.size() == 1 else -1


## Копия для прогнозов и ИИ: можно портить, настоящий бой не изменится.
func copy() -> Fight:
	var f := Fight.new()
	f.cells = cells
	f.blocked = blocked
	for fighter in fighters:
		f.fighters.append(fighter.copy())
	f.queue = queue.duplicate()
	f.round_number = round_number
	f.steps = steps
	f.move_spent = move_spent
	f.acted = acted
	f.retreat_left = retreat_left
	f.retreated = retreated
	f.shot = shot
	return f
