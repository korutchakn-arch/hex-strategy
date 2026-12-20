extends Control
## Главное меню. Только отображение: кнопки вызывают методы синглтона Game.

@onready var main_buttons: VBoxContainer = %MainButtons
@onready var start_button: Button = %StartButton
@onready var world_map_button: Button = %WorldMapButton
@onready var continue_button: Button = %ContinueButton
@onready var settings_button: Button = %SettingsButton
@onready var quit_button: Button = %QuitButton

@onready var settings_panel: PanelContainer = %SettingsPanel
@onready var fullscreen_check: CheckButton = %FullscreenCheck
@onready var volume_slider: HSlider = %VolumeSlider
@onready var volume_value: Label = %VolumeValue
@onready var back_button: Button = %BackButton

@onready var version_label: Label = %VersionLabel


func _ready() -> void:
	start_button.pressed.connect(_on_start_pressed)
	world_map_button.pressed.connect(_on_world_map_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	settings_button.pressed.connect(_open_settings)
	quit_button.pressed.connect(_on_quit_pressed)
	back_button.pressed.connect(_close_settings)
	fullscreen_check.toggled.connect(Settings.set_fullscreen)
	volume_slider.value_changed.connect(_on_volume_changed)

	continue_button.disabled = not Game.has_save()
	version_label.text = "v" + str(ProjectSettings.get_setting("application/config/version", "0.1"))
	_close_settings()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and settings_panel.visible:
		_close_settings()
		get_viewport().set_input_as_handled()


func _on_start_pressed() -> void:
	# Временно: сразу тестовый бой, без лобби, выбора фракций и карты мира.
	Game.start_test_battle()


func _on_world_map_pressed() -> void:
	# Временно: сразу карта мира, без лобби и выбора фракций.
	Game.start_new_game()


func _on_continue_pressed() -> void:
	Game.continue_game()


func _on_quit_pressed() -> void:
	Game.quit_game()


func _open_settings() -> void:
	fullscreen_check.set_pressed_no_signal(Settings.fullscreen)
	volume_slider.set_value_no_signal(Settings.master_volume * 100.0)
	_update_volume_label(volume_slider.value)
	main_buttons.visible = false
	settings_panel.visible = true
	fullscreen_check.grab_focus()


func _close_settings() -> void:
	settings_panel.visible = false
	main_buttons.visible = true
	start_button.grab_focus()


func _on_volume_changed(value: float) -> void:
	Settings.set_master_volume(value / 100.0)
	_update_volume_label(value)


func _update_volume_label(value: float) -> void:
	volume_value.text = "%d%%" % int(value)
