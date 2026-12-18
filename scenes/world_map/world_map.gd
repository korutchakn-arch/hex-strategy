extends Control
## Заглушка карты мира. Будет заменена на следующем этапе (генератор карт).

@onready var info_label: Label = %InfoLabel
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	info_label.text = "Карта мира: в разработке\nSeed партии: %d" % Game.world_seed
	menu_button.pressed.connect(Game.go_to_main_menu)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Game.go_to_main_menu()
