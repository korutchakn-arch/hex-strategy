extends Node
## Настройки игрока (слой отображения). Хранятся в user://settings.cfg
## отдельно от сохранений игры, потому что к состоянию мира не относятся.

signal changed

const PATH := "user://settings.cfg"

var fullscreen := false
var master_volume := 0.8  # 0..1
var music_volume := 0.6  # 0..1, громкость музыки относительно общей
## Скорость игры на карте мира: множитель того, как быстро на экране идут
## часы и анимируется движение. Сколько игрового времени стоит переход,
## от неё не зависит.
const GAME_SPEEDS: Array[int] = [1, 2, 4]
var game_speed := 1


func _ready() -> void:
	load_settings()
	apply()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	fullscreen = cfg.get_value("video", "fullscreen", fullscreen)
	master_volume = cfg.get_value("audio", "master_volume", master_volume)
	music_volume = cfg.get_value("audio", "music_volume", music_volume)
	game_speed = cfg.get_value("game", "speed", game_speed)
	if not GAME_SPEEDS.has(game_speed):
		game_speed = 1


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("game", "speed", game_speed)
	cfg.save(PATH)


func apply() -> void:
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
	AudioServer.set_bus_mute(bus, master_volume <= 0.0)
	changed.emit()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	apply()
	save_settings()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	apply()
	save_settings()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	changed.emit()
	save_settings()


## Громкость музыки в дБ для AudioStreamPlayer (0 -> тишина).
func music_volume_db() -> float:
	return linear_to_db(maxf(music_volume, 0.0001))


func set_game_speed(value: int) -> void:
	if not GAME_SPEEDS.has(value) or value == game_speed:
		return
	game_speed = value
	save_settings()
	changed.emit()
