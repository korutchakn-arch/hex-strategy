extends Node2D
## Слой 4, отображение. Сцена карты мира в изометрии. Время идёт в реальном
## времени: каждый кадр правила двигают отряд (MovementRules) и пересчитывают
## обзор (VisionRules), а сцена только показывает результат.
## ЛКМ: идти сюда. ПКМ или СКМ: двигать карту. Пробел: к отряду.

const PLAYER := 0
const FOG_UPDATE_INTERVAL := 0.1
const SquadView := preload("res://scenes/world_map/squad_view.gd")

@onready var ground: Node2D = $Ground
@onready var hover_fill: Polygon2D = $Ground/HoverFill
@onready var hover_line: Line2D = $Ground/HoverLine
@onready var path_line: Line2D = $Ground/PathLine
@onready var things: Node2D = $Things
@onready var fog: Node2D = $Fog
@onready var camera: Camera2D = $Camera
@onready var seed_edit: LineEdit = %SeedEdit
@onready var new_map_button: Button = %NewMapButton
@onready var zones_check: CheckButton = %ZonesCheck
@onready var fog_check: CheckButton = %FogCheck
@onready var menu_button: Button = %MenuButton
@onready var info_label: Label = %InfoLabel

var map: WorldMap
var _hovered: MapRegion = null
var _squad_views: Array = []
var _fog_timer := 0.0


func _ready() -> void:
	new_map_button.pressed.connect(func() -> void: _show_map(Game.new_world()))
	seed_edit.text_submitted.connect(_on_seed_submitted)
	zones_check.toggled.connect(ground.set_show_zones)
	fog_check.toggled.connect(func(on: bool) -> void: fog.visible = on)
	menu_button.pressed.connect(Game.go_to_main_menu)
	# Запуск сцены напрямую (F6) без главного меню: карта создаётся тут.
	_show_map(Game.world_map if Game.world_map else Game.new_world())


func _show_map(new_map: WorldMap) -> void:
	map = new_map
	ground.set_map(map)
	things.set_map(map)
	var noise: Texture2D = (ground.get_node("Terrain").material as ShaderMaterial).get_shader_parameter("detail_noise")
	fog.set_map(map, ground.height_texture, noise)
	for v in _squad_views:
		v.queue_free()
	_squad_views.clear()
	for squad in map.squads:
		var view := SquadView.new()
		view.squad = squad
		things.add_child(view)
		view.sync()
		_squad_views.append(view)
	seed_edit.text = str(map.seed_value)
	var corners := [Vector2.ZERO, Vector2(map.size.x, 0), map.size, Vector2(0, map.size.y)]
	var bounds := Rect2(Iso.to_screen(corners[0]), Vector2.ZERO)
	for c: Vector2 in corners:
		bounds = bounds.expand(Iso.to_screen(c))
	camera.bounds = bounds
	camera.zoom = Vector2.ONE
	_focus_squad()
	_set_hovered(null)
	_update_fog(true)
	info_label.text = "Seed %d · регионов %d · объектов %d\nЛКМ: идти · ПКМ: двигать карту · колесо: масштаб · пробел: к отряду. Стоя на месте, отряд смотрит на курсор." % [
		map.seed_value, map.regions.size(), map.objects.size()]


func _player_squad() -> Squad:
	for s in map.squads:
		if s.owner == PLAYER:
			return s
	return null


func _focus_squad() -> void:
	var squad := _player_squad()
	if squad:
		camera.position = Iso.to_screen(squad.position)


func _on_seed_submitted(text: String) -> void:
	if text.strip_edges().is_valid_int():
		_show_map(Game.new_world(absi(text.strip_edges().to_int())))
	seed_edit.release_focus()


func _process(delta: float) -> void:
	if map == null:
		return
	var squad := _player_squad()
	if squad and not squad.is_moving():
		VisionRules.look_at(squad, _mouse_map_pos())
	for s in map.squads:
		MovementRules.advance(map, s, delta)
	_fog_timer -= delta
	if _fog_timer <= 0.0:
		_fog_timer = FOG_UPDATE_INTERVAL
		_update_fog(false)
	for v in _squad_views:
		v.sync()
		# Чужие отряды видны только в текущем обзоре игрока.
		v.visible = v.squad.owner == PLAYER or map.fog[PLAYER].is_visible(v.squad.region_id)
	if squad:
		fog.update_view(squad)
		_update_path_line(squad)


func _update_fog(force: bool) -> void:
	if VisionRules.update_fog(map, PLAYER) or force:
		fog.refresh_explored()


func _update_path_line(squad: Squad) -> void:
	if not squad.is_moving():
		path_line.visible = false
		return
	path_line.visible = true
	var pts := PackedVector2Array([squad.position])
	pts.append_array(squad.waypoints)
	path_line.points = pts


func _mouse_map_pos() -> Vector2:
	return Iso.to_map(get_global_mouse_position())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Game.go_to_main_menu()
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_SPACE:
		_focus_squad()
		return
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		var squad := _player_squad()
		if squad:
			MovementRules.order_move(map, squad, _mouse_map_pos())
		return
	if event is InputEventMouseMotion:
		_set_hovered(map.region_at(_mouse_map_pos()) if map else null)


func _set_hovered(region: MapRegion) -> void:
	if region == _hovered:
		return
	_hovered = region
	var known := region != null and map.fog[PLAYER].is_explored(region.id)
	hover_fill.visible = known
	hover_line.visible = known
	if not known:
		if region != null:
			info_label.text = "Неразведанная земля"
		return
	hover_fill.polygon = region.polygon
	var outline := region.polygon.duplicate()
	outline.append(region.polygon[0])
	hover_line.points = outline
	info_label.text = _describe(region)


func _describe(r: MapRegion) -> String:
	var zone := "нейтральная" if r.zone < 0 else "стартовая, игрок %d" % (r.zone + 1)
	if r.is_water():
		zone = "—"
	var lines := PackedStringArray()
	lines.append("%s · зона: %s" % [r.biome.display_name, zone])
	if not r.is_water():
		lines.append("Скорость отряда здесь: ×%.2f%s" % [
			1.0 / r.biome.move_cost, "" if r.on_mainland else " · остров"])
	for o in map.objects_in_region(r.id):
		var owner := "" if o.owner < 0 else " (игрок %d)" % (o.owner + 1)
		lines.append("%s%s: %s" % [o.def.display_name, owner, o.def.description])
	return "\n".join(lines)
