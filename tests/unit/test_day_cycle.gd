extends GutTest
## Тесты смены суток на карте мира (scenes/world_map/day_cycle.gd).


func _at(hour: float) -> Color:
	return DayCycle.ambient(hour * 60.0)


func test_noon_is_plain_daylight() -> void:
	assert_eq(_at(12.0), Color(1, 1, 1))
	assert_eq(DayCycle.night_amount(_at(12.0)), 0.0)


func test_midnight_is_dark_and_lights_on() -> void:
	assert_lt(_at(0.0).get_luminance(), 0.4)
	assert_eq(DayCycle.night_amount(_at(0.0)), 1.0)
	assert_eq(DayCycle.night_amount(_at(3.0)), 1.0)


func test_turn_start_is_dawn() -> void:
	# Ход начинается в 06:00: уже светает, огни гаснут, но ещё не день.
	var dawn := _at(GameClock.DAY_START_HOUR)
	assert_gt(dawn.get_luminance(), _at(0.0).get_luminance())
	assert_lt(dawn.get_luminance(), 1.0)
	assert_gt(dawn.r, dawn.b, "рассвет тёплый")


func test_sunset_is_warm() -> void:
	var dusk := _at(19.5)
	assert_gt(dusk.r, dusk.b)
	assert_between(DayCycle.night_amount(dusk), 0.0, 1.0)


func test_light_changes_smoothly() -> void:
	# Соседние минуты не дают скачка яркости.
	for m in range(0, GameClock.MINUTES_PER_DAY, 5):
		var a := DayCycle.ambient(m).get_luminance()
		var b := DayCycle.ambient(m + 5).get_luminance()
		assert_almost_eq(a, b, 0.05, "скачок света в %d мин" % m)


func test_day_wraps_around() -> void:
	assert_eq(DayCycle.ambient(0.0), DayCycle.ambient(GameClock.MINUTES_PER_DAY))
	assert_eq(DayCycle.ambient(-60.0), DayCycle.ambient(23.0 * 60.0))


func test_part_of_day_names() -> void:
	assert_eq(DayCycle.part_of_day(7 * 60), "Утро")
	assert_eq(DayCycle.part_of_day(13 * 60), "День")
	assert_eq(DayCycle.part_of_day(19 * 60), "Вечер")
	assert_eq(DayCycle.part_of_day(23 * 60), "Ночь")
	assert_eq(DayCycle.part_of_day(2 * 60), "Ночь")
