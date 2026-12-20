class_name Unit
extends RefCounted
## Слой 2, состояние. Конкретный боец в игре: ссылка на определение
## плюс то, что меняется во время игры. Узлов сцены здесь нет.

var id: int = -1
var def: UnitDef
var hp: int
## Позиция на поле боя в осевых координатах (q, r).
var coord: Vector2i
## Сколько атак по возможности осталось в этом раунде (сбрасывается в начале раунда).
var opportunity_attacks_left: int = 0


func _init(unit_def: UnitDef, at: Vector2i = Vector2i.ZERO, unit_id: int = -1) -> void:
	id = unit_id
	def = unit_def
	hp = unit_def.max_hp
	coord = at
	opportunity_attacks_left = unit_def.opportunity_attacks


func is_alive() -> bool:
	return hp > 0
