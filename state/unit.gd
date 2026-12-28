class_name Unit
extends RefCounted
## Слой 2, состояние. Конкретный боец в игре: ссылка на определение
## плюс то, что меняется во время игры. Узлов сцены здесь нет.

var id: int = -1
var def: UnitDef
## Имя бойца («Ганс»). Пусто, если имени нет: тогда показывается только класс.
var unit_name: String = ""
var hp: int
## Позиция на поле боя в осевых координатах (q, r).
var coord: Vector2i
## Что надето на бойца. Из этого собирается внешний вид пешки.
var equipment := Equipment.new()
## Сколько атак по возможности осталось в этом раунде (сбрасывается в начале раунда).
var opportunity_attacks_left: int = 0


func _init(unit_def: UnitDef, at: Vector2i = Vector2i.ZERO, unit_id: int = -1) -> void:
	id = unit_id
	def = unit_def
	hp = unit_def.max_hp
	coord = at
	opportunity_attacks_left = unit_def.opportunity_attacks
	for item in unit_def.starting_equipment:
		equipment.equip(item)


## Как боец подписан в интерфейсе: «Ганс, мечник» или просто «Мечник».
func title() -> String:
	if unit_name == "":
		return def.display_name
	return "%s, %s" % [unit_name, def.display_name.to_lower()]


func is_alive() -> bool:
	return hp > 0
