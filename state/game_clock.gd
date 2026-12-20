class_name GameClock
extends RefCounted
## Слой 2, состояние. Игровые часы партии.
## Партия длится days_total игровых суток. Один ход = одни сутки игрока:
## в начале хода у него 24 игровых часа, и тратит их только передвижение
## отряда (см. ClockRules, MovementRules). Игроки ходят по очереди, после
## последнего игрока наступает новый день (WorldTick).
## Время хранится в игровых минутах. Реальное время (лимит на ход) сюда
## не входит: оно живёт в слое отображения и сети.

const MINUTES_PER_DAY := 24 * 60
## Во сколько по игровым часам начинается ход (только для показа на экране).
const DAY_START_HOUR := 6

## Сколько суток длится партия (позже задаётся в лобби).
var days_total: int = 7
## Сколько игроков ходят по очереди.
var player_count: int = 1
## Текущий день, начиная с 1.
var day: int = 1
## Чей сейчас ход (индекс игрока).
var active_player: int = 0
## Сколько игровых минут потрачено в текущем ходу.
var minutes_spent: float = 0.0
## true после конца последнего хода последнего дня.
var finished: bool = false


func _init(players: int = 1, days: int = 7) -> void:
	player_count = maxi(1, players)
	days_total = maxi(1, days)


func minutes_left() -> float:
	return maxf(0.0, MINUTES_PER_DAY - minutes_spent)


func is_turn_over() -> bool:
	return minutes_left() <= 0.0


## Сколько игровых минут прошло с начала партии (по часам активного игрока).
func total_minutes() -> float:
	return (day - 1) * MINUTES_PER_DAY + minutes_spent


## Время суток на часах активного игрока: от 0 до MINUTES_PER_DAY.
func time_of_day_minutes() -> float:
	return fmod(DAY_START_HOUR * 60.0 + minutes_spent, MINUTES_PER_DAY)


func to_dict() -> Dictionary:
	return {
		"days_total": days_total,
		"player_count": player_count,
		"day": day,
		"active_player": active_player,
		"minutes_spent": minutes_spent,
		"finished": finished,
	}


static func from_dict(data: Dictionary) -> GameClock:
	var clock := GameClock.new(data.get("player_count", 1), data.get("days_total", 7))
	clock.day = data.get("day", 1)
	clock.active_player = data.get("active_player", 0)
	clock.minutes_spent = data.get("minutes_spent", 0.0)
	clock.finished = data.get("finished", false)
	return clock
