class_name ClockRules
extends RefCounted
## Слой 3, правила. Игровые часы: трата времени на переход, конец хода,
## смена дня. Состояние лежит в GameClock, здесь только функции над ним.
##
## Мир продвигается маленькими шагами по STEP_MINUTES игровых минут: на каждом
## шаге двигается активный отряд, затем остальные отряды (позже тут будут
## встречи и засады). Пока отряд игрока стоит, время не идёт.

enum TurnEnd { NEXT_PLAYER, NEW_DAY, GAME_OVER }

const STEP_MINUTES := 10.0


## Списать минуты с часов активного игрока. Возвращает, сколько списано
## (не больше остатка суток).
static func spend(clock: GameClock, minutes: float) -> float:
	if clock.finished:
		return 0.0
	var used := clampf(minutes, 0.0, clock.minutes_left())
	clock.minutes_spent += used
	return used


## Продвинуть мир не больше чем на minutes игровых минут, пока идёт отряд
## активного игрока. Возвращает, сколько минут реально прошло: меньше
## запрошенного, если отряд дошёл или у игрока кончились часы.
static func advance_world(map: WorldMap, clock: GameClock, minutes: float) -> float:
	var squad := active_squad(map, clock)
	if squad == null or clock.finished:
		return 0.0
	var passed := 0.0
	var budget := minf(minutes, clock.minutes_left())
	while budget > 0.0 and squad.is_moving():
		var step := minf(budget, STEP_MINUTES)
		var used := MovementRules.advance(map, squad, step)
		# Остальные отряды живут по тем же часам, что и активный.
		for other in map.squads:
			if other != squad and other.is_moving():
				MovementRules.advance(map, other, used)
		EconomyRules.advance_caravans(map, squad.owner, used)
		spend(clock, used)
		passed += used
		budget -= step
		if used < step:
			break
	return passed


## Отряд игрока, который сейчас ходит.
static func active_squad(map: WorldMap, clock: GameClock) -> Squad:
	for s in map.squads:
		if s.owner == clock.active_player:
			return s
	return null


## Закончить ход: сам игрок, кончились часы или истёк реальный лимит.
## Ход переходит к следующему игроку, после последнего наступает новый день.
static func end_turn(clock: GameClock) -> TurnEnd:
	if clock.finished:
		return TurnEnd.GAME_OVER
	clock.minutes_spent = 0.0
	clock.active_player += 1
	if clock.active_player < clock.player_count:
		return TurnEnd.NEXT_PLAYER
	clock.active_player = 0
	if clock.day >= clock.days_total:
		clock.finished = true
		clock.minutes_spent = GameClock.MINUTES_PER_DAY
		return TurnEnd.GAME_OVER
	clock.day += 1
	return TurnEnd.NEW_DAY


## «5 ч 20 мин», «45 мин», «24 ч». Минуты округляются вверх, чтобы
## «осталось 0 мин» не висело, пока часы ещё не кончились.
static func format_duration(minutes: float) -> String:
	var total := int(ceil(maxf(0.0, minutes) - 0.001))
	var h := int(total / 60.0)
	var m := total % 60
	if h == 0:
		return "%d мин" % m
	if m == 0:
		return "%d ч" % h
	return "%d ч %d мин" % [h, m]


## Время на часах: «06:00», «23:40».
static func format_clock(minutes_of_day: float) -> String:
	var total := int(floor(minutes_of_day)) % GameClock.MINUTES_PER_DAY
	return "%02d:%02d" % [int(total / 60.0), total % 60]
