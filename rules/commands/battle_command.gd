class_name BattleCommand
extends RefCounted
## Слой 3, правила. Базовый класс команды боя.
## Команды передаются от игрока или ИИ в BattleRules: это даёт единый поток
## проверки/применения, детерминированный повтор и основу для мультиплеера.

var unit_id: int


func _init(actor_id: int) -> void:
	unit_id = actor_id
