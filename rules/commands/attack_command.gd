class_name AttackCommand
extends BattleCommand
## Команда атаки соседнего вражеского бойца.

var target_id: int


func _init(actor_id: int, defender_id: int) -> void:
	super(actor_id)
	target_id = defender_id
