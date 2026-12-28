class_name BattleSetup
extends RefCounted
## Слой 3, правила. Создание боя: поле 32 x 32 клетки (как в Battle Brothers),
## объекты на нём по ландшафту мировой карты и два отряда друг напротив друга.

const SWORDSMAN := preload("res://data/units/test_swordsman.tres")
const SKELETON := preload("res://data/units/test_skeleton.tres")

const SIDE_PLAYER := 0
const SIDE_ENEMY := 1

## Размер арены в клетках.
const FIELD_WIDTH := 32
const FIELD_HEIGHT := 32
## Столбцы, где встают отряды (в смещённых координатах), и средний ряд.
## Отряды начинают в ~9 клетках друг от друга: за 2-3 хода сходятся.
const PLAYER_COLUMN := 11
const ENEMY_COLUMN := 20
const CENTER_ROW := 15
const SQUAD_SIZE := 3
## Вокруг каждого бойца на старте нет деревьев и камней в этом радиусе.
const CLEAR_RADIUS := 2


## Бой на клетке мировой карты с ландшафтом terrain_id ("forest", ...).
## Это точка входа для карты мира: передайте сюда ландшафт клетки, где начался бой.
## enemy_defs: бойцы врага (охрана объекта); пусто = три скелета тестового боя.
## player_units: живые бойцы отряда игрока. В бой идут они сами, а не копии,
## поэтому раны и смерть остаются после боя; пусто = три новых мечника.
static func create_battle(battle_seed: int, terrain_id: String = BattlefieldDefs.DEFAULT_TERRAIN,
		enemy_defs: Array[UnitDef] = [], player_units: Array[Unit] = []) -> Battle:
	var battle := Battle.new(battle_seed)
	battle.set_rect_field(FIELD_WIDTH, FIELD_HEIGHT)

	var player := UnitGroup.new(SIDE_PLAYER, UnitGroup.Controller.PLAYER)
	var enemy := UnitGroup.new(SIDE_ENEMY, UnitGroup.Controller.AI)
	var keep_clear: Dictionary = {}
	var fighters := player_units.duplicate()
	var enemies: Array[Unit] = []
	for def in enemy_defs:
		enemies.append(Unit.new(def))
	for i in SQUAD_SIZE:
		if player_units.is_empty():
			fighters.append(Unit.new(SWORDSMAN))
		if enemy_defs.is_empty():
			enemies.append(Unit.new(SKELETON))
	_line_up(player, fighters, PLAYER_COLUMN, keep_clear)
	_line_up(enemy, enemies, ENEMY_COLUMN, keep_clear)

	# Свой seed для генерации, чтобы раскладка не сдвигала броски в бою.
	var def := BattlefieldDefs.for_terrain(terrain_id)
	ArenaGenerator.generate(battle, def, hash([battle_seed, "arena"]), keep_clear)

	battle.groups.append(player)
	battle.groups.append(enemy)
	BattleRules.start_battle(battle)
	return battle


## Ставит бойцов в столбец через один ряд, симметрично относительно CENTER_ROW.
static func _line_up(group: UnitGroup, units: Array[Unit], column: int, keep_clear: Dictionary) -> void:
	for i in units.size():
		var cell := Hex.offset_to_axial(Vector2i(column, CENTER_ROW - (units.size() - 1) + i * 2))
		units[i].coord = cell
		units[i].id = -1  # номера в бою раздаёт BattleRules.start_battle
		group.add(units[i])
		for c in Hex.cells_in_radius(CLEAR_RADIUS, cell):
			keep_clear[c] = true


## Тестовый бой из главного меню: пока всегда лес.
static func create_test_battle(battle_seed: int, terrain_id: String = BattlefieldDefs.DEFAULT_TERRAIN) -> Battle:
	return create_battle(battle_seed, terrain_id)
