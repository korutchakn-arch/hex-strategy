class_name FightCommand
extends RefCounted
## Одно действие активного бойца. Игрок и ИИ пользуются одними командами.

enum Kind { MANEUVER, TECHNIQUE, DEFENSE_READY, MOVE, STRIKE, TURN, END }

var kind: Kind
## Манёвр, приём, id цели, направление или 0/1 — смотря по kind.
var value: int = 0
var cell: Vector2i


func _init(command_kind: Kind, command_value: int = 0, target_cell: Vector2i = Vector2i.ZERO) -> void:
	kind = command_kind
	value = command_value
	cell = target_cell


static func maneuver(id: int) -> FightCommand:
	return FightCommand.new(Kind.MANEUVER, id)


static func technique(id: int) -> FightCommand:
	return FightCommand.new(Kind.TECHNIQUE, id)


static func defense_ready(on: bool) -> FightCommand:
	return FightCommand.new(Kind.DEFENSE_READY, int(on))


static func move(to: Vector2i) -> FightCommand:
	return FightCommand.new(Kind.MOVE, 0, to)


static func strike(target_id: int) -> FightCommand:
	return FightCommand.new(Kind.STRIKE, target_id)


static func turn(direction: int) -> FightCommand:
	return FightCommand.new(Kind.TURN, direction)


static func end() -> FightCommand:
	return FightCommand.new(Kind.END)
