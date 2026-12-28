extends Node
## Синглтон Game: менеджер переходов между сценами и контейнер состояния.
## Хранит состояние мира и текущего боя (слой 2), но сам правил не содержит:
## бой создаётся правилами (BattleSetup), а сцены только читают состояние.

signal scene_changed(scene_path: String)
signal world_started
signal battle_started(battle: Battle)
signal battle_finished(result: Dictionary)
## Новый игровой день (WorldTick): сюда подпишутся доход, усталость, нейтралы.
signal day_started(day: int)
## Последний день партии закончился.
signal match_finished

const MAIN_MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const WORLD_MAP_SCENE := "res://scenes/world_map/world_map.tscn"
const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
## Проба новой боевой системы (fighting_system/), отдельно от обычного боя.
const FIGHT_TRIAL_SCENE := "res://fighting_system/trial/trial.tscn"
const SAVE_PATH := "user://savegame.save"
## Длина партии в игровых сутках (позже задаётся в лобби).
const MATCH_DAYS := 7

## Seed текущей партии: от него строится карта и всё случайное в мире.
var world_seed: int = 0
## Состояние мира. Пока null: Squad, Castle появятся позже.
var world_state = null
## Карта мира текущей партии (строится WorldMapGenerator из world_seed).
var world_map: WorldMap = null
## Игровые часы партии: день, чей ход и сколько часов осталось.
var clock: GameClock = null
## Текущий бой или null, если боя нет.
var current_battle: Battle = null
## Куда вернуться после боя.
var _return_scene: String = MAIN_MENU_SCENE
## Объект карты, за который идёт бой, или null (тестовый бой).
var battle_object: MapObject = null
## Чем кончился последний бой за объект: карта покажет это и очистит.
## {"object": MapObject, "outcome": CaptureRules.Outcome}
var battle_report: Dictionary = {}


## Единая точка смены сцены, чтобы переходы было легко отследить.
func goto_scene(scene_path: String) -> void:
	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("Не удалось открыть сцену %s (код %d)" % [scene_path, err])
		return
	scene_changed.emit(scene_path)


func go_to_main_menu() -> void:
	current_battle = null
	battle_object = null
	goto_scene(MAIN_MENU_SCENE)


# --- Карта мира -------------------------------------------------------------

func start_new_game(seed_value: int = -1) -> void:
	new_world(seed_value)
	world_started.emit()
	goto_scene(WORLD_MAP_SCENE)


## Создаёт карту мира по seed (-1 = случайный) без смены сцены.
func new_world(seed_value: int = -1) -> WorldMap:
	world_seed = seed_value if seed_value >= 0 else randi()
	world_map = WorldMapGenerator.generate(world_seed)
	clock = GameClock.new(world_map.start_regions.size(), MATCH_DAYS)
	world_state = null  # TODO: Squad, Castle и остальное состояние мира.
	battle_report = {}
	return world_map


## Закончить ход активного игрока. Единая точка, чтобы сигналы о новом дне
## и конце партии шли из одного места.
func end_turn() -> ClockRules.TurnEnd:
	# Отряд стоит, а сутки догорают: караваны игрока идут до конца дня.
	EconomyRules.advance_caravans(world_map, clock.active_player, clock.minutes_left())
	var result := ClockRules.end_turn(clock)
	match result:
		ClockRules.TurnEnd.NEW_DAY:
			EconomyRules.collect_income(world_map)
			SquadSetup.new_day(world_map)
			# TODO: WorldTick: восстановление усталости, нейтралы.
			day_started.emit(clock.day)
		ClockRules.TurnEnd.GAME_OVER:
			match_finished.emit()
	return result


# --- Бой ----------------------------------------------------------------------

## Бой отряда с охраной объекта карты (захват).
func start_object_battle(object: MapObject) -> void:
	var battle := CaptureRules.create_battle(world_map, clock,
		ClockRules.active_squad(world_map, clock), object)
	start_battle(battle, WORLD_MAP_SCENE)
	battle_object = object


## Временный вход из меню: тестовый бой без лобби и карты мира.
## terrain_id — ландшафт, под который генерируется арена (пока только "forest").
func start_test_battle(seed_value: int = -1, terrain_id: String = BattlefieldDefs.DEFAULT_TERRAIN) -> void:
	var battle_seed := seed_value if seed_value >= 0 else randi()
	start_battle(BattleSetup.create_test_battle(battle_seed, terrain_id), MAIN_MENU_SCENE)


## Бой на клетке мировой карты: арена строится по ландшафту этой клетки.
## terrain_id — id биома региона (BiomeDef.id: "forest", "swamp", ...).
func start_battle_on_terrain(terrain_id: String, return_scene: String = WORLD_MAP_SCENE,
		seed_value: int = -1) -> void:
	var battle_seed := seed_value if seed_value >= 0 else randi()
	start_battle(BattleSetup.create_battle(battle_seed, terrain_id), return_scene)


## Общий вход в бой: состояние боя уже создано правилами.
func start_battle(battle: Battle, return_scene: String) -> void:
	current_battle = battle
	battle_object = null
	_return_scene = return_scene
	battle_started.emit(battle)
	goto_scene(BATTLE_SCENE)


## Конец боя. Исход боя за объект применяется к карте; позже сюда добавятся
## потери, опыт и трофеи.
func finish_battle(result: Dictionary = {}) -> void:
	if battle_object != null:
		var outcome := CaptureRules.Outcome.RETREAT
		match int(result.get("winner_side", -1)):
			BattleSetup.SIDE_PLAYER:
				outcome = CaptureRules.Outcome.VICTORY
			BattleSetup.SIDE_ENEMY:
				outcome = CaptureRules.Outcome.DEFEAT
		CaptureRules.apply_battle(world_map, clock, ClockRules.active_squad(world_map, clock),
			battle_object, outcome)
		battle_report = {"object": battle_object, "outcome": outcome}
		battle_object = null
	current_battle = null
	battle_finished.emit(result)
	goto_scene(_return_scene)


## Выход из боя (кнопка или Esc): отступление, а если бой уже решён, его итог.
func leave_battle() -> void:
	if current_battle != null and BattleRules.is_finished(current_battle):
		finish_battle({"winner_side": BattleRules.winner_side(current_battle),
			"rounds": current_battle.round_number})
		return
	finish_battle({"aborted": true})


# --- Сохранения ---------------------------------------------------------------

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func continue_game() -> void:
	# TODO: загрузить world_state из SAVE_PATH, когда появится сериализация.
	push_warning("Загрузка сохранений ещё не реализована")


func quit_game() -> void:
	get_tree().quit()
