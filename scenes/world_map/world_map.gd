extends Node2D
## Слой 4, отображение. Сцена карты мира в изометрии. Пока отряд идёт,
## каждый кадр игровые часы продвигаются (ClockRules): правила двигают отряд
## (MovementRules) и пересчитывают обзор (VisionRules), а сцена только
## показывает результат. Стоит отряд — время стоит.
## ЛКМ: идти сюда. ПКМ или СКМ: двигать карту. Пробел: к отряду.

const PLAYER := 0
const FOG_UPDATE_INTERVAL := 0.1
const SquadView := preload("res://scenes/world_map/squad_view.gd")
const ClockPanel := preload("res://scenes/world_map/clock_panel.gd")
const SquadPanel := preload("res://scenes/world_map/squad_panel.gd")
const NightView := preload("res://scenes/world_map/night_view.gd")
const ResourceBar := preload("res://scenes/world_map/resource_bar.gd")
const ObjectPanel := preload("res://scenes/world_map/object_panel.gd")
const CaravanView := preload("res://scenes/world_map/caravan_view.gd")
## Как быстро свет догоняет время на часах (в секундах до ~63%): смена
## хода перескакивает с вечера на утро, свет при этом меняется плавно.
const LIGHT_SMOOTH_TIME := 0.6
## Сколько игровых минут проходит за секунду на экране при скорости ×1.
## Сутки хода на ×1 длятся 12 секунд.
const GAME_MINUTES_PER_SECOND := 120.0
const ROUTE_TODAY_COLOR := Color(0.85, 0.75, 0.45, 0.8)
const ROUTE_LATER_COLOR := Color(0.75, 0.3, 0.22, 0.55)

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
var _clock_panel: ClockPanel
var _squad_panel: SquadPanel
## Маршрут под курсором: путь, время до каждой точки и ключ, по которому
## понятно, что его пора пересчитать (регион цели и регион отряда).
var _preview_route: Dictionary = {}
var _preview_key := Vector2i(-1, -1)
var _preview_today: Line2D
var _preview_later: Line2D
var _path_later: Line2D
var _banner: Label
var _game_over: PanelContainer
var _resource_bar: ResourceBar
var _object_panel: ObjectPanel
var _messages: VBoxContainer
## id каравана -> CaravanView.
var _caravan_views := {}
var _was_moving := false
var _night: Node2D
var _lights: Node2D
## Текущий свет на экране (догоняет время на часах).
var _ambient := Color.WHITE


func _ready() -> void:
	new_map_button.pressed.connect(func() -> void: _show_map(Game.new_world()))
	seed_edit.text_submitted.connect(_on_seed_submitted)
	zones_check.toggled.connect(ground.set_show_zones)
	fog_check.toggled.connect(func(on: bool) -> void: fog.visible = on)
	menu_button.pressed.connect(Game.go_to_main_menu)
	_build_clock_ui()
	_build_squad_ui()
	_build_day_cycle()
	_build_economy_ui()
	# Запуск сцены напрямую (F6) без главного меню: карта создаётся тут.
	_show_map(Game.world_map if Game.world_map else Game.new_world())


func _show_map(new_map: WorldMap) -> void:
	map = new_map
	if Game.clock == null:
		Game.clock = GameClock.new(map.start_regions.size(), Game.MATCH_DAYS)
	ground.set_map(map)
	things.set_map(map)
	_night.set_map(map)
	_night.set_lights(things.light_points)
	_ambient = DayCycle.ambient(Game.clock.time_of_day_minutes())
	var noise: Texture2D = (ground.get_node("Terrain").material as ShaderMaterial).get_shader_parameter("detail_noise")
	fog.set_map(map, ground.height_texture, noise)
	for v in _squad_views:
		v.queue_free()
	_squad_views.clear()
	for id: int in _caravan_views:
		_caravan_views[id].queue_free()
	_caravan_views.clear()
	_object_panel.visible = false
	_was_moving = false
	for squad in map.squads:
		var view := SquadView.new()
		view.squad = squad
		things.add_child(view)
		view.sync()
		_squad_views.append(view)
	_squad_panel.show_squad(_player_squad())
	seed_edit.text = str(map.seed_value)
	_preview_route = {}
	_preview_key = Vector2i(-1, -1)
	if _game_over:
		_game_over.visible = Game.clock.finished
	var corners := [Vector2.ZERO, Vector2(map.size.x, 0), map.size, Vector2(0, map.size.y)]
	var bounds := Rect2(Iso.to_screen(corners[0]), Vector2.ZERO)
	for c: Vector2 in corners:
		bounds = bounds.expand(Iso.to_screen(c))
	camera.bounds = bounds
	camera.zoom = Vector2.ONE
	_focus_squad()
	_set_hovered(null)
	_update_fog(true)
	info_label.text = "Seed %d · регионов %d · объектов %d\nЛКМ: идти · ПКМ: двигать карту · колесо: масштаб · пробел: к отряду. Часы идут, только пока отряд в пути." % [
		map.seed_value, map.regions.size(), map.objects.size()]
	_show_battle_report()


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
	var clock := Game.clock
	_skip_other_players()
	var squad := _player_squad()
	if squad and not squad.is_moving():
		VisionRules.look_at(squad, _mouse_map_pos())
	if squad and squad.is_moving() and clock.active_player == PLAYER and not clock.finished:
		ClockRules.advance_world(map, clock, delta * GAME_MINUTES_PER_SECOND * Settings.game_speed)
	# Часы кончились в пути или сгорели после поражения.
	if clock.active_player == PLAYER and clock.is_turn_over() and not clock.finished:
		_end_turn()
	if squad:
		if _was_moving and not squad.is_moving():
			_on_squad_arrived(squad)
		_was_moving = squad.is_moving()
	_sync_caravans(delta)
	_resource_bar.show_player(map, PLAYER)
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
		_update_preview(squad)
	_update_light(delta, squad)


# --- Захват объектов и доход ------------------------------------------------------

func _build_economy_ui() -> void:
	var ui := $UI
	var top_bar: Control = $UI/TopBar
	_resource_bar = ResourceBar.new()
	ui.add_child(_resource_bar)
	_messages = VBoxContainer.new()
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_messages)
	# Полоса ресурсов вплотную слева от панели часов: левый край карты свободен.
	var place := func() -> void:
		_resource_bar.position = Vector2(_clock_panel.position.x - _resource_bar.size.x - 8.0, top_bar.size.y + 8.0)
		_messages.position = _resource_bar.position + Vector2(4.0, _resource_bar.size.y + 6.0)
	_clock_panel.item_rect_changed.connect(place)
	top_bar.resized.connect(place)
	_resource_bar.resized.connect(place)
	place.call()
	_object_panel = ObjectPanel.new()
	ui.add_child(_object_panel)
	# Ниже центра: объект и охрана рядом с отрядом остаются видны.
	_object_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_object_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_object_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_object_panel.offset_top = -104
	_object_panel.offset_bottom = -104
	_object_panel.confirmed.connect(_on_capture_confirmed)


## Отряд остановился: если он пришёл к чужому объекту, предложить захват.
func _on_squad_arrived(squad: Squad) -> void:
	var object := CaptureRules.capturable_in_region(map, squad.region_id)
	if not Game.clock.finished and CaptureRules.can_capture(squad, object):
		_object_panel.open(object)


func _on_capture_confirmed(object: MapObject) -> void:
	var squad := _player_squad()
	if not CaptureRules.can_capture(squad, object):
		return
	if CaptureRules.is_guarded(object):
		Game.start_object_battle(object)
	elif CaptureRules.capture(squad, object):
		_announce_capture(object)


func _show_battle_report() -> void:
	var report := Game.battle_report
	Game.battle_report = {}
	if report.is_empty():
		return
	var object: MapObject = report.object
	match report.outcome:
		CaptureRules.Outcome.VICTORY:
			_announce_capture(object)
		CaptureRules.Outcome.DEFEAT:
			_add_message("Отряд погиб. У замка собран новый, день потерян", Color(0.95, 0.5, 0.4))
		CaptureRules.Outcome.RETREAT:
			_add_message("Отряд отступил, охрана осталась на месте", Color(0.9, 0.88, 0.82))


func _announce_capture(object: MapObject) -> void:
	_show_banner("Захвачено: %s" % object.def.display_name)
	_add_message("%s: %s в сутки, первый караван выйдет утром" % [
		object.def.display_name, ResourceDefs.format_amounts(object.def.income)], Color(0.95, 0.82, 0.45))


## Строка под ресурсами, гаснет сама.
func _add_message(text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_messages.add_child(label)
	var tween := label.create_tween()
	tween.tween_interval(5.0)
	tween.tween_property(label, "modulate:a", 0.0, 0.8)
	tween.tween_callback(label.queue_free)


## Фигурки караванов по состоянию карты: новые появляются, дошедшие исчезают.
func _sync_caravans(delta: float) -> void:
	for c in map.caravans:
		if not _caravan_views.has(c.id):
			var view := CaravanView.new()
			view.caravan = c
			things.add_child(view)
			_caravan_views[c.id] = view
	for id: int in _caravan_views.keys():
		var view: CaravanView = _caravan_views[id]
		if view.caravan.arrived:
			if view.caravan.owner == PLAYER:
				_add_message("Караван дошёл до замка: %s" % ResourceDefs.format_amounts(view.caravan.cargo),
					Color(0.75, 0.88, 0.7))
			view.queue_free()
			_caravan_views.erase(id)
			continue
		view.sync(delta)
		view.visible = view.caravan.owner == PLAYER or map.fog[PLAYER].is_visible(view.caravan.region_id)


## Куда отряд пойдёт по клику: у региона с объектом захвата это место у объекта.
func _aim_point() -> Vector2:
	var point := _mouse_map_pos()
	var region := map.region_at(point)
	if region != null and map.fog[PLAYER].is_explored(region.id):
		var object := CaptureRules.capturable_in_region(map, region.id)
		if object != null:
			return CaptureRules.approach_point(map, object)
	return point


# --- Смена суток ---------------------------------------------------------------

## Слои света между постройками и туманом: затемнение ночи, затем огни.
## Туман остаётся сверху, чтобы огни в неразведанной земле не светились.
func _build_day_cycle() -> void:
	_night = NightView.new()
	_night.name = "Night"
	add_child(_night)
	move_child(_night, fog.get_index())
	_lights = Node2D.new()
	_lights.name = "Lights"
	add_child(_lights)
	move_child(_lights, fog.get_index())
	things.lights_layer = _lights


func _update_light(delta: float, squad: Squad) -> void:
	var target := DayCycle.ambient(Game.clock.time_of_day_minutes())
	_ambient = _ambient.lerp(target, 1.0 - exp(-delta / LIGHT_SMOOTH_TIME))
	var night := DayCycle.night_amount(_ambient)
	_night.set_light(_ambient, night, squad.position if squad else Vector2(-99999, -99999))
	_lights.modulate.a = night
	_lights.visible = night > 0.001


# --- Игровые часы ---------------------------------------------------------------

func _build_clock_ui() -> void:
	var ui := $UI
	_clock_panel = ClockPanel.new()
	ui.add_child(_clock_panel)
	_clock_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_clock_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_clock_panel.offset_left = -12 - 330
	_clock_panel.offset_right = -12
	# Панель висит под верхней полосой, какой бы высоты та ни была.
	var top_bar: Control = $UI/TopBar
	var place := func() -> void: _clock_panel.offset_top = top_bar.size.y + 8.0
	top_bar.resized.connect(place)
	place.call()
	_clock_panel.end_turn_requested.connect(_end_turn)
	_clock_panel.speed_selected.connect(func(s: int) -> void:
		Settings.set_game_speed(s)
		_clock_panel.set_speed(Settings.game_speed))

	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 44)
	_banner.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	_banner.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 215
	_banner.offset_left = -300
	_banner.offset_right = 300
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	ui.add_child(_banner)

	_game_over = _make_game_over_panel()
	ui.add_child(_game_over)
	_game_over.visible = false

	# Линии маршрута: часть, на которую хватит сегодняшних часов, и остаток.
	_path_later = _make_route_line(path_line.width, ROUTE_LATER_COLOR)
	_preview_today = _make_route_line(3.0, Color(1.0, 0.93, 0.7, 0.55))
	_preview_later = _make_route_line(3.0, Color(0.9, 0.4, 0.3, 0.45))
	path_line.default_color = ROUTE_TODAY_COLOR


func _make_route_line(width: float, color: Color) -> Line2D:
	var line := Line2D.new()
	line.width = width
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.visible = false
	ground.add_child(line)
	return line


func _make_game_over_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	panel.add_child(col)
	var title := Label.new()
	title.text = "Партия окончена"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var text := Label.new()
	text.text = "Прошли все %d суток.\nПодсчёт очков появится позже." % Game.MATCH_DAYS
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var again := Button.new()
	again.text = "Новая партия"
	again.pressed.connect(func() -> void: _show_map(Game.new_world()))
	row.add_child(again)
	var to_menu := Button.new()
	to_menu.text = "В меню"
	to_menu.pressed.connect(Game.go_to_main_menu)
	row.add_child(to_menu)
	return panel


## Ход заканчивается сам, когда кончились часы, или по кнопке.
## Неоконченный маршрут сохраняется: в свой следующий ход отряд пойдёт дальше.
func _end_turn() -> void:
	if Game.clock.finished:
		return
	Game.end_turn()
	_skip_other_players()
	_after_turn_change()


## Пока у соперников нет ИИ, их ходы на карте пропускаются сразу.
## TODO: здесь будет быстрый ход ИИ через те же правила.
func _skip_other_players() -> void:
	var clock := Game.clock
	var guard := clock.player_count + 1
	while not clock.finished and clock.active_player != PLAYER and guard > 0:
		Game.end_turn()
		guard -= 1


func _after_turn_change() -> void:
	var clock := Game.clock
	if clock.finished:
		_game_over.visible = true
		_show_banner("Конец партии")
		return
	_show_banner("День %d" % clock.day)
	_preview_key = Vector2i(-1, -1)


func _show_banner(text: String) -> void:
	_banner.text = text
	var tween := create_tween()
	_banner.modulate.a = 0.0
	tween.tween_property(_banner, "modulate:a", 1.0, 0.25)
	tween.tween_interval(1.1)
	tween.tween_property(_banner, "modulate:a", 0.0, 0.6)


## Прогноз времени пути до точки под курсором и обновление панели часов.
func _update_preview(squad: Squad) -> void:
	var clock := Game.clock
	var target := _aim_point()
	var region := map.region_at(target)
	var over_ui := get_viewport().gui_get_hovered_control() != null
	var can_aim := region != null and not over_ui and not clock.finished \
			and map.fog[PLAYER].is_explored(region.id) and not region.is_water()
	if can_aim:
		var key := Vector2i(region.id, squad.region_id)
		if key != _preview_key:
			_preview_key = key
			_preview_route = MovementRules.plan_route(map, squad, target)
		elif not _preview_route.is_empty():
			# Цель двигается внутри того же региона: меняем только последнюю точку.
			var pts: PackedVector2Array = _preview_route.points
			pts[pts.size() - 1] = target
			_preview_route.points = pts
	else:
		_preview_key = Vector2i(-1, -1)
		_preview_route = {}
	var preview := -1.0
	var is_order := false
	if not _preview_route.is_empty():
		var timeline := MovementRules.route_timeline(map, squad, _preview_route.points, _preview_route.regions)
		preview = timeline[timeline.size() - 1]
		_draw_split_route(squad, _preview_route.points, timeline, _preview_today, _preview_later)
	else:
		_preview_today.visible = false
		_preview_later.visible = false
		if squad.is_moving():
			preview = MovementRules.remaining_minutes(map, squad)
			is_order = true
	_clock_panel.show_clock(clock, preview, is_order)


## Разбить маршрут на две линии: докуда отряд дойдёт сегодня и остальное.
func _draw_split_route(squad: Squad, points: PackedVector2Array, timeline: PackedFloat32Array,
		today: Line2D, later: Line2D) -> void:
	var cut := MovementRules.route_point_at(squad, points, timeline, Game.clock.minutes_left())
	var first := PackedVector2Array([squad.position])
	for i in cut.index:
		first.append(points[i])
	first.append(cut.point)
	today.points = first
	today.visible = true
	if cut.index >= points.size():
		later.visible = false
		return
	var rest := PackedVector2Array([cut.point])
	for i in range(cut.index, points.size()):
		rest.append(points[i])
	later.points = rest
	later.visible = true


func _update_fog(force: bool) -> void:
	if VisionRules.update_fog(map, PLAYER) or force:
		fog.refresh_explored()


func _update_path_line(squad: Squad) -> void:
	if not squad.is_moving():
		path_line.visible = false
		_path_later.visible = false
		return
	var timeline := MovementRules.route_timeline(map, squad, squad.waypoints, squad.waypoint_regions)
	_draw_split_route(squad, squad.waypoints, timeline, path_line, _path_later)


func _mouse_map_pos() -> Vector2:
	return Iso.to_map(get_global_mouse_position())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _object_panel.visible:
			_object_panel.visible = false
			return
		Game.go_to_main_menu()
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_SPACE:
		_focus_squad()
		return
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		var squad := _player_squad()
		if squad and not Game.clock.finished:
			_object_panel.visible = false
			MovementRules.order_move(map, squad, _aim_point())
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


func _describe_object(o: MapObject) -> String:
	var owner := "" if o.owner < 0 else (" (ваш)" if o.owner == PLAYER else " (игрок %d)" % (o.owner + 1))
	var line := "%s%s: %s" % [o.def.display_name, owner, o.def.description]
	if not o.def.income.is_empty():
		line += " Доход: %s в сутки." % ResourceDefs.format_amounts(o.def.income)
	if CaptureRules.is_guarded(o):
		line += " Охрана: %s." % ObjectPanel.guards_text(o)
	return line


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
		lines.append(_describe_object(o))
	return "\n".join(lines)


# --- Отряд ----------------------------------------------------------------------

## Панель отряда висит слева под верхней полосой, какой бы высоты та ни была.
func _build_squad_ui() -> void:
	_squad_panel = SquadPanel.new()
	_squad_panel.name = "SquadPanel"
	$UI.add_child(_squad_panel)
	var top_bar: Control = $UI/TopBar
	var place := func() -> void: _squad_panel.position = Vector2(12, top_bar.size.y + 8.0)
	top_bar.resized.connect(place)
	place.call()
