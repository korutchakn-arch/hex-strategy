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
## Столбцы, где встают отряды (в смещённых координатах), и ряды бойцов.
## Отряды начинают в ~9 клетках друг от друга: за 2-3 хода сходятся.
const PLAYER_COLUMN := 11
const ENEMY_COLUMN := 20
const SQUAD_ROWS := [13, 15, 17]
## Вокруг каждого бойца на старте нет деревьев и камней в этом радиусе.
const CLEAR_RADIUS := 2


## Бой на клетке мировой карты с ландшафтом terrain_id ("forest", ...).
## Это точка входа для карты мира: передайте сюда ландшафт клетки, где начался бой.
static func create_battle(battle_seed: int, terrain_id: String = BattlefieldDefs.DEFAULT_TERRAIN) -> Battle:
	var battle := Battle.new(battle_seed)
	battle.set_rect_field(FIELD_WIDTH, FIELD_HEIGHT)

	var player := UnitGroup.new(SIDE_PLAYER, UnitGroup.Controller.PLAYER)
	var enemy := UnitGroup.new(SIDE_ENEMY, UnitGroup.Controller.AI)
	var keep_clear: Dictionary = {}
	for row: int in SQUAD_ROWS:
		var p := Hex.offset_to_axial(Vector2i(PLAYER_COLUMN, row))
		var e := Hex.offset_to_axial(Vector2i(ENEMY_COLUMN, row))
		player.add(Unit.new(SWORDSMAN, p))
		enemy.add(Unit.new(SKELETON, e))
		for c in Hex.cells_in_radius(CLEAR_RADIUS, p) + Hex.cells_in_radius(CLEAR_RADIUS, e):
			keep_clear[c] = true

	# Свой seed для генерации, чтобы раскладка не сдвигала броски в бою.
	var def := BattlefieldDefs.for_terrain(terrain_id)
	ArenaGenerator.generate(battle, def, hash([battle_seed, "arena"]), keep_clear)

	battle.groups.append(player)
	battle.groups.append(enemy)
	BattleRules.start_battle(battle)
	return battle


## Тестовый бой из главного меню: пока всегда лес.
static func create_test_battle(battle_seed: int, terrain_id: String = BattlefieldDefs.DEFAULT_TERRAIN) -> Battle:
	return create_battle(battle_seed, terrain_id)
