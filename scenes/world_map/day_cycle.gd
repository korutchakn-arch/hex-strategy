class_name DayCycle
extends RefCounted
## Слой 4, отображение. Свет на карте мира по времени суток на игровых часах.
## Чистые функции: по минутам суток дают цвет общего освещения (на него
## умножается вся карта) и «ночность» от 0 до 1 (насколько горят огни
## в окнах и фонарь отряда). Правил игры не касается.

## Ключевые точки суток: [час, цвет освещения]. Между ними цвет плавно
## смешивается. В полдень белый: карта выглядит как без смены суток.
const KEYS := [
	[0.0, Color(0.30, 0.34, 0.52)],
	[4.5, Color(0.30, 0.34, 0.52)],
	[5.5, Color(0.52, 0.47, 0.60)],
	[6.5, Color(0.95, 0.72, 0.58)],   # рассвет
	[8.0, Color(1.0, 0.93, 0.84)],
	[10.0, Color(1.0, 1.0, 1.0)],
	[16.0, Color(1.0, 1.0, 1.0)],
	[18.0, Color(1.0, 0.88, 0.72)],
	[19.5, Color(0.92, 0.58, 0.45)],  # закат
	[20.5, Color(0.52, 0.45, 0.60)],
	[21.5, Color(0.30, 0.34, 0.52)],
	[24.0, Color(0.30, 0.34, 0.52)],
]
## Яркость освещения, ниже которой ночь полная, и выше которой огней нет.
const NIGHT_LUMA := 0.36
const DAY_LUMA := 0.85


## Цвет освещения в minutes_of_day (0..1440, см. GameClock.time_of_day_minutes).
static func ambient(minutes_of_day: float) -> Color:
	var hour := fposmod(minutes_of_day, GameClock.MINUTES_PER_DAY) / 60.0
	for i in range(1, KEYS.size()):
		var b: Array = KEYS[i]
		if hour <= b[0]:
			var a: Array = KEYS[i - 1]
			var t := inverse_lerp(a[0], b[0], hour)
			return (a[1] as Color).lerp(b[1], smoothstep(0.0, 1.0, t))
	return KEYS[KEYS.size() - 1][1]


## 0 днём, 1 глубокой ночью. Сумерки дают промежуточные значения.
static func night_amount(light: Color) -> float:
	return clampf(inverse_lerp(DAY_LUMA, NIGHT_LUMA, light.get_luminance()), 0.0, 1.0)


## «Утро», «День», «Вечер», «Ночь» для подписи на панели часов.
static func part_of_day(minutes_of_day: float) -> String:
	var hour := fposmod(minutes_of_day, GameClock.MINUTES_PER_DAY) / 60.0
	if hour >= 5.0 and hour < 10.0:
		return "Утро"
	if hour >= 10.0 and hour < 17.0:
		return "День"
	if hour >= 17.0 and hour < 21.5:
		return "Вечер"
	return "Ночь"
