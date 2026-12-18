class_name MoveCommand
extends BattleCommand
## Команда перемещения бойца на свободную достижимую клетку.

var target: Vector2i


func _init(actor_id: int, target_coord: Vector2i) -> void:
	super(actor_id)
	target = target_coord
