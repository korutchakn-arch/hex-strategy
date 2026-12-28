class_name FightCommand
extends RefCounted
## Одно действие активного бойца. Игрок и ИИ пользуются одними командами.

enum Kind { MOVE, ACT, TURN, DEFENSE_READY, END }

var kind: Kind
## Приём, направление или 0/1 — смотря по kind.
var value: int = 0
## id цели приёма, -1 — без цели.
var target: int = -1
var cell: Vector2i


func _init(command_kind: Kind, command_value: int = 0) -> void:
	kind = command_kind
	value = command_value


static func move(to: Vector2i) -> FightCommand:
	var cmd := FightCommand.new(Kind.MOVE)
	cmd.cell = to
	return cmd


static func act(technique: int, target_id: int = -1) -> FightCommand:
	var cmd := FightCommand.new(Kind.ACT, technique)
	cmd.target = target_id
	return cmd


static func turn(direction: int) -> FightCommand:
	return FightCommand.new(Kind.TURN, direction)


static func defense_ready(on: bool) -> FightCommand:
	return FightCommand.new(Kind.DEFENSE_READY, int(on))


static func end() -> FightCommand:
	return FightCommand.new(Kind.END)
