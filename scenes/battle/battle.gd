extends Control
## Слой 4, отображение. Сцена боя: читает состояние Game.current_battle,
## переводит клики игрока в команды для BattleRules и проигрывает их результат.
## Поле и фигурки бойцов рисует BoardView (изометрия, прыжки по клеткам).

const AI_STEP_DELAY := 0.35
## Окно характеристик бойца по ПКМ (отдельная сцена).
const UNIT_STATS_PANEL := preload("res://scenes/battle/unit_stats_panel.tscn")

@onready var board: BoardView = %Board
@onready var info_label: Label = %InfoLabel
@onready var wait_button: Button = %WaitButton
@onready var exit_button: Button = %ExitButton
@onready var log_label: Label = %LogLabel
@onready var hover_label: Label = %HoverLabel
@onready var result_overlay: CenterContainer = %ResultOverlay
@onready var result_title: Label = %ResultTitle
@onready var result_summary: Label = %ResultSummary
@onready var play_again_button: Button = %PlayAgainButton
@onready var menu_button: Button = %MenuButton

var battle: Battle
var hovered := Vector2i(9999, 9999)
var _active_unit: Unit = null
var _is_player_turn := false
var _ai_running := false
var _reachable: Dictionary = {}
var _attackable_ids: Dictionary = {}
## Вражеская зона контроля для активного бойца игрока (видимые враги).
var _enemy_zone: Dictionary = {}
## Пока проигрывается анимация команды, клики не принимаются.
var _animating := false


func _ready() -> void:
	battle = Game.current_battle
	wait_button.pressed.connect(_on_wait_pressed)
	exit_button.pressed.connect(Game.leave_battle)
	play_again_button.pressed.connect(_on_play_again_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	result_overlay.visible = false
	if Game.battle_object != null:
		# Бой за объект карты: «Новый бой» тут не нужен, выход ведёт на карту.
		play_again_button.visible = false
		menu_button.text = "На карту"
		exit_button.text = "Отступить"

	if battle == null:
		info_label.text = "Нет активного боя"
		wait_button.disabled = true
		return

	_add_vignette()
	board.cell_hovered.connect(_on_board_hovered)
	board.cell_clicked.connect(_on_board_clicked)
	board.setup(battle)
	var stats_panel: UnitStatsPanel = UNIT_STATS_PANEL.instantiate()
	add_child(stats_panel)
	stats_panel.attach(board, battle)
	log_label.text = "Бой начался"
	hover_label.text = ""
	_refresh_turn_state()
	_maybe_start_ai()


## Затемнение по краям экрана: мрачная атмосфера и фокус на центре поля.
func _add_vignette() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0))
	gradient.set_color(1, Color(0.02, 0.025, 0.02, 0.78))
	gradient.add_point(0.55, Color(0, 0, 0, 0.08))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.08, 1.08)
	var vignette := TextureRect.new()
	vignette.name = "Vignette"
	vignette.texture = tex
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(vignette)
	move_child(vignette, board.get_index() + 1)


func _on_board_hovered(cell: Vector2i) -> void:
	hovered = cell
	_update_hover_label()
	_update_board()


func _on_board_clicked(cell: Vector2i) -> void:
	_handle_left_click(cell)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Game.leave_battle()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		if _is_player_turn and not _ai_running and not _animating:
			_on_wait_pressed()
			get_viewport().set_input_as_handled()


func _handle_left_click(cell: Vector2i) -> void:
	if not _is_player_turn or _ai_running or _animating or _active_unit == null:
		return
	var target_unit := battle.unit_at(cell)
	if target_unit != null and _attackable_ids.has(target_unit.id):
		_apply_player_command(AttackCommand.new(_active_unit.id, target_unit.id))
		return

	if _reachable.has(cell):
		var moving_unit := _active_unit
		if not await _apply_player_command(MoveCommand.new(moving_unit.id, cell)):
			return
		# Если после шага рядом нет врагов, автоматически завершаем ход бойца.
		if not BattleRules.is_finished(battle) and battle.active_unit() == moving_unit:
			if BattleRules.attackable_targets(battle, moving_unit).is_empty():
				_apply_player_command(WaitCommand.new(moving_unit.id))


func _on_wait_pressed() -> void:
	if not _is_player_turn or _ai_running or _animating or _active_unit == null:
		return
	_apply_player_command(WaitCommand.new(_active_unit.id))


func _on_play_again_pressed() -> void:
	Game.start_test_battle(-1, battle.terrain if battle != null else BattlefieldDefs.DEFAULT_TERRAIN)


func _on_menu_pressed() -> void:
	var winner := BattleRules.winner_side(battle) if battle != null else -1
	var rounds := battle.round_number if battle != null else 0
	Game.finish_battle({"winner_side": winner, "rounds": rounds})


func _apply_player_command(cmd: BattleCommand) -> bool:
	var res := await _run_command(cmd)
	if not res.get("ok", false):
		log_label.text = str(res.get("error", "Недопустимый ход"))
		return false
	_maybe_start_ai()
	return true


## Общий путь команды игрока и ИИ: применить правила, проиграть анимацию
## (прыжки по клеткам, выпад, падение), записать в журнал и обновить подсветку.
func _run_command(cmd: BattleCommand) -> Dictionary:
	var actor := battle.active_unit()
	var res := BattleRules.execute(battle, cmd)
	if not res.get("ok", false):
		return res

	_animating = true
	_record_log(res)
	board.set_highlights(null, {}, {})
	board.set_zone({})
	match str(res.get("type", "")):
		"move":
			await _animate_move_with_strikes(actor, res)
		"attack":
			var target := battle.unit_by_id(int(res.get("target_id", -1)))
			await board.animate_attack(actor, target, bool(res.get("killed", false)))
	_animating = false
	if is_inside_tree():
		board.sync()
		_refresh_turn_state()
	return res


## Прыжки по пройденным клеткам; атаки по возможности проигрываются в тот
## момент, когда боец покидает зону контроля врага.
func _animate_move_with_strikes(actor: Unit, res: Dictionary) -> void:
	var walked: Array[Vector2i] = []
	walked.assign(res.get("path", []))
	var shown := 0
	for strike: Dictionary in res.get("opportunity_attacks", []):
		var upto := int(strike["after_steps"])
		if upto > shown:
			await board.animate_move(actor, walked.slice(shown, upto))
			shown = upto
		var hitter := battle.unit_by_id(int(strike["attacker_id"]))
		if hitter != null:
			# Удар в спину: уходящий боец не оборачивается.
			await board.animate_attack(hitter, actor, bool(strike["killed"]), false)
	if shown < walked.size():
		await board.animate_move(actor, walked.slice(shown))


func _maybe_start_ai() -> void:
	if _ai_running or battle == null or BattleRules.is_finished(battle):
		return
	var actor := battle.active_unit()
	if actor == null:
		return
	var group := battle.group_of(actor)
	if group != null and group.controller == UnitGroup.Controller.AI:
		_run_ai_turns()


func _run_ai_turns() -> void:
	_ai_running = true
	_refresh_turn_state()
	while is_inside_tree() and battle != null and not BattleRules.is_finished(battle):
		var actor := battle.active_unit()
		if actor == null:
			break
		var group := battle.group_of(actor)
		if group == null or group.controller != UnitGroup.Controller.AI:
			break
		await get_tree().create_timer(AI_STEP_DELAY).timeout
		if not is_inside_tree() or battle == null or BattleRules.is_finished(battle):
			break
		var cmd := BattleAI.choose_command(battle)
		if cmd == null:
			break
		var res := await _run_command(cmd)
		if not res.get("ok", false):
			break
	_ai_running = false
	if is_inside_tree() and battle != null:
		_refresh_turn_state()


func _refresh_turn_state() -> void:
	if battle == null:
		return
	var finished := BattleRules.is_finished(battle)
	_active_unit = null if finished else battle.active_unit()
	_is_player_turn = false
	_reachable.clear()
	_attackable_ids.clear()
	_enemy_zone.clear()

	if not finished and _active_unit != null:
		var group := battle.group_of(_active_unit)
		_is_player_turn = group != null and group.controller == UnitGroup.Controller.PLAYER
		if _is_player_turn and not _ai_running:
			_reachable = BattleRules.reachable_cells(battle, _active_unit)
			_enemy_zone = BattleRules.enemy_zone_of_control(battle, _active_unit,
				-1 if board.reveal_all else BattleSetup.SIDE_PLAYER)
			for target in BattleRules.attackable_targets(battle, _active_unit):
				_attackable_ids[target.id] = true

	wait_button.disabled = not _is_player_turn or _ai_running
	_update_info_label(finished)
	_update_hover_label()
	_update_board()
	if finished:
		_show_result()


## Передаёт полю подсветку хода и маршрут до клетки под курсором.
func _update_board() -> void:
	if battle == null or _animating:
		return
	var steps: Array[Vector2i] = []
	if _is_player_turn and _active_unit != null and _reachable.has(hovered):
		steps = BattleRules.move_path(battle, _active_unit, hovered)
	board.set_highlights(_active_unit, _reachable, _attackable_ids, steps)
	board.set_zone(_enemy_zone)


func _update_info_label(finished: bool) -> void:
	if finished:
		info_label.text = "Бой завершён · Раунд %d · seed %d" % [battle.round_number, battle.seed_value]
		return
	if _active_unit == null:
		info_label.text = "Раунд %d · seed %d" % [battle.round_number, battle.seed_value]
		return
	var owner_text := "Ваш ход" if _is_player_turn else "Ход ИИ"
	var phase := "выберите цель или Пробел" if battle.has_moved else "шаг или атака"
	var suffix := " (%s)" % phase if _is_player_turn else ""
	info_label.text = "Раунд %d · %s: %s%s · seed %d" % [
		battle.round_number, owner_text, _active_unit.def.display_name, suffix, battle.seed_value]


func _update_hover_label() -> void:
	if battle == null:
		hover_label.text = ""
		return
	var unit := battle.unit_at(hovered)
	# Врагов в тумане не показываем.
	if unit != null and not board.reveal_all \
			and not Vision.is_unit_visible_to(battle, BattleSetup.SIDE_PLAYER, unit):
		unit = null
	if unit != null:
		var text := "%s  ОЗ %d/%d  атака %d  защита %d  инициатива %d  скорость %d" % [
			unit.def.display_name, unit.hp, unit.def.max_hp, unit.def.attack,
			unit.def.defense, unit.def.initiative, unit.def.speed]
		if unit.def.exerts_zone_of_control():
			text += "  ·  зона контроля, атак по возможности: %d/%d" % [
				unit.opportunity_attacks_left, unit.def.opportunity_attacks]
		if _is_player_turn and _active_unit != null and _attackable_ids.has(unit.id):
			var dmg := BattleRules.preview_damage_range(_active_unit, unit)
			text += "  ·  ЛКМ: атака (%d–%d урона)" % [dmg.x, dmg.y]
		hover_label.text = text
	elif _is_player_turn and _reachable.has(hovered):
		var route := BattleRules.move_path(battle, _active_unit, hovered)
		hover_label.text = "%s · шагов: %d · ЛКМ: переместиться" % [
			_cell_text(hovered), route.size()]
		var names: PackedStringArray = []
		for h in BattleRules.preview_opportunity_attackers(battle, _active_unit, route):
			if board.reveal_all or Vision.is_unit_visible_to(battle, BattleSetup.SIDE_PLAYER, h):
				names.append(h.def.display_name)
		if not names.is_empty():
			hover_label.text += " · выход из зоны контроля, ударит: %s" % ", ".join(names)
	elif battle.has_cell(hovered):
		hover_label.text = _cell_text(hovered)
	else:
		hover_label.text = ""


## Координаты клетки и что на ней лежит.
func _cell_text(cell: Vector2i) -> String:
	var text := "Клетка (%d, %d)" % [cell.x, cell.y]
	var obj := battle.object_at(cell)
	if obj != null:
		text += " · %s (%s)" % [obj.display_name,
			"непроходимо" if obj.blocks_movement else "проходимо"]
	return text


func _record_log(res: Dictionary) -> void:
	var actor := battle.unit_by_id(int(res.get("unit_id", -1)))
	var actor_name := actor.def.display_name if actor != null else "Боец"
	match str(res.get("type", "")):
		"move":
			var to: Vector2i = res["to"]
			if actor != null and not Vision.is_unit_visible_to(battle, BattleSetup.SIDE_PLAYER, actor):
				log_label.text = "В тумане кто-то движется..."
			else:
				log_label.text = "%s перемещается на (%d, %d)" % [actor_name, to.x, to.y]
			for strike: Dictionary in res.get("opportunity_attacks", []):
				var hitter := battle.unit_by_id(int(strike["attacker_id"]))
				var hitter_name := hitter.def.display_name if hitter != null else "Враг"
				log_label.text += " · %s бьёт по возможности: −%d ОЗ%s" % [
					hitter_name, int(strike["damage"]), " (повержен!)" if strike["killed"] else ""]
		"attack":
			var target := battle.unit_by_id(int(res.get("target_id", -1)))
			var target_name := target.def.display_name if target != null else "цель"
			var dmg := int(res.get("damage", 0))
			var killed := bool(res.get("killed", false))
			log_label.text = "%s атакует %s: −%d ОЗ%s" % [
				actor_name, target_name, dmg, " (повержен!)" if killed else ""]
		"wait":
			if actor != null and not Vision.is_unit_visible_to(battle, BattleSetup.SIDE_PLAYER, actor):
				log_label.text = "Противник выжидает в тумане"
			else:
				log_label.text = "%s завершает ход" % actor_name


func _show_result() -> void:
	var winner := BattleRules.winner_side(battle)
	var player_won := winner == BattleSetup.SIDE_PLAYER
	result_title.text = "Победа!" if player_won else "Поражение"
	var survivors := 0
	for group in battle.groups:
		if group.side == winner:
			survivors += group.alive_units().size()
	result_summary.text = "Раундов: %d\nВыжило бойцов у победителя: %d" % [
		battle.round_number, survivors]
	var object := Game.battle_object
	if object != null:
		result_summary.text += "\n%s" % (
			"%s теперь ваш объект" % object.def.display_name if player_won
			else "Отряд погиб. У замка соберётся новый, день потерян")
		exit_button.visible = false
	result_overlay.visible = true
	(menu_button if object != null else play_again_button).grab_focus()


func _draw() -> void:
	var backdrop := Color(0.1, 0.12, 0.1)
	if battle != null:
		backdrop = BattlefieldDefs.for_terrain(battle.terrain).backdrop_color
	draw_rect(Rect2(Vector2.ZERO, size), backdrop)
