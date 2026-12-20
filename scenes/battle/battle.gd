extends Control
## Слой 4, отображение. Сцена боя: читает состояние Game.current_battle,
## рисует поле и переводит клики игрока в команды для BattleRules.

const HEX_SIZE := 34.0
const SIDE_COLORS := [Color(0.35, 0.6, 0.95), Color(0.9, 0.35, 0.35)]
const AI_STEP_DELAY := 0.35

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
## Вражеская зона контроля для активного бойца игрока (Vector2i -> true).
var _enemy_zone: Dictionary = {}


func _ready() -> void:
	battle = Game.current_battle
	wait_button.pressed.connect(_on_wait_pressed)
	exit_button.pressed.connect(Game.leave_battle)
	play_again_button.pressed.connect(_on_play_again_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	result_overlay.visible = false

	if battle == null:
		info_label.text = "Нет активного боя"
		wait_button.disabled = true
		return

	log_label.text = "Бой начался"
	hover_label.text = ""
	_refresh_turn_state()
	_maybe_start_ai()


func _board_origin() -> Vector2:
	return size / 2.0 + Vector2(0, 10)


func _gui_input(event: InputEvent) -> void:
	if battle == null:
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		var cell := Hex.from_pixel(motion.position - _board_origin(), HEX_SIZE)
		if cell != hovered:
			hovered = cell
			_update_hover_label()
			queue_redraw()
		return

	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		_handle_left_click(mb.position)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Game.leave_battle()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		if _is_player_turn and not _ai_running:
			_on_wait_pressed()
			get_viewport().set_input_as_handled()


func _handle_left_click(pos: Vector2) -> void:
	if not _is_player_turn or _ai_running or _active_unit == null:
		return
	var cell := Hex.from_pixel(pos - _board_origin(), HEX_SIZE)
	var target_unit := battle.unit_at(cell)
	if target_unit != null and _attackable_ids.has(target_unit.id):
		_apply_player_command(AttackCommand.new(_active_unit.id, target_unit.id))
		return

	if _reachable.has(cell):
		var moving_unit := _active_unit
		if not _apply_player_command(MoveCommand.new(moving_unit.id, cell)):
			return
		# Если после шага рядом нет врагов, автоматически завершаем ход бойца.
		if not BattleRules.is_finished(battle) and battle.active_unit() == moving_unit:
			if BattleRules.attackable_targets(battle, moving_unit).is_empty():
				_apply_player_command(WaitCommand.new(moving_unit.id))


func _on_wait_pressed() -> void:
	if not _is_player_turn or _ai_running or _active_unit == null:
		return
	_apply_player_command(WaitCommand.new(_active_unit.id))


func _on_play_again_pressed() -> void:
	Game.start_test_battle()


func _on_menu_pressed() -> void:
	var winner := BattleRules.winner_side(battle) if battle != null else -1
	var rounds := battle.round_number if battle != null else 0
	Game.finish_battle({"winner_side": winner, "rounds": rounds})


func _apply_player_command(cmd: BattleCommand) -> bool:
	var res := BattleRules.execute(battle, cmd)
	if not res.get("ok", false):
		log_label.text = str(res.get("error", "Недопустимый ход"))
		return false
	_record_log(res)
	_refresh_turn_state()
	_maybe_start_ai()
	return true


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
		var res := BattleRules.execute(battle, cmd)
		if not res.get("ok", false):
			break
		_record_log(res)
		_refresh_turn_state()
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
			_enemy_zone = BattleRules.enemy_zone_of_control(battle, _active_unit)
			for target in BattleRules.attackable_targets(battle, _active_unit):
				_attackable_ids[target.id] = true

	wait_button.disabled = not _is_player_turn or _ai_running
	_update_info_label(finished)
	_update_hover_label()
	if finished:
		_show_result()
	queue_redraw()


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
		hover_label.text = "Клетка (%d, %d) · шагов: %d · ЛКМ: переместиться" % [
			hovered.x, hovered.y, route.size()]
		var hitters := BattleRules.preview_opportunity_attackers(battle, _active_unit, route)
		if not hitters.is_empty():
			var names: PackedStringArray = []
			for h in hitters:
				names.append(h.def.display_name)
			hover_label.text += " · выход из зоны контроля, атака по возможности: %s" % ", ".join(names)
	elif Hex.in_bounds(hovered, battle.radius):
		hover_label.text = "Клетка (%d, %d)" % [hovered.x, hovered.y]
	else:
		hover_label.text = ""


func _record_log(res: Dictionary) -> void:
	var actor := battle.unit_by_id(int(res.get("unit_id", -1)))
	var actor_name := actor.def.display_name if actor != null else "Боец"
	match str(res.get("type", "")):
		"move":
			var to: Vector2i = res["to"]
			var text := "%s перемещается на (%d, %d)" % [actor_name, to.x, to.y]
			for strike in res.get("opportunity_attacks", []):
				var hitter := battle.unit_by_id(int(strike["attacker_id"]))
				var hitter_name := hitter.def.display_name if hitter != null else "Враг"
				text += " · %s бьёт по возможности: −%d ОЗ%s" % [
					hitter_name, int(strike["damage"]), " (повержен!)" if strike["killed"] else ""]
			log_label.text = text
		"attack":
			var target := battle.unit_by_id(int(res.get("target_id", -1)))
			var target_name := target.def.display_name if target != null else "цель"
			var dmg := int(res.get("damage", 0))
			var killed := bool(res.get("killed", false))
			log_label.text = "%s атакует %s: −%d ОЗ%s" % [
				actor_name, target_name, dmg, " (повержен!)" if killed else ""]
		"wait":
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
	result_overlay.visible = true
	play_again_button.grab_focus()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.12, 0.1))
	if battle == null:
		return
	var origin := _board_origin()
	var outline := Hex.corners(HEX_SIZE - 1.0)
	outline.append(outline[0])

	for cell in Hex.cells_in_radius(battle.radius):
		var center := origin + Hex.to_pixel(cell, HEX_SIZE)
		var shape := Hex.corners(HEX_SIZE - 1.0)
		for i in shape.size():
			shape[i] += center
		var unit_here := battle.unit_at(cell)
		var is_active_cell := _active_unit != null and cell == _active_unit.coord
		var is_attack_cell := unit_here != null and _attackable_ids.has(unit_here.id)
		var is_reach_cell := _reachable.has(cell)

		var fill := Color(0.24, 0.33, 0.22)
		var border_col := Color(0.12, 0.17, 0.11)
		var border_width := 2.0
		if is_attack_cell:
			fill = Color(0.56, 0.22, 0.22) if cell != hovered else Color(0.72, 0.28, 0.28)
			border_col = Color(0.95, 0.35, 0.35)
			border_width = 2.5
		elif is_reach_cell:
			fill = Color(0.22, 0.38, 0.48) if cell != hovered else Color(0.3, 0.52, 0.65)
			border_col = Color(0.35, 0.65, 0.85)
		elif is_active_cell:
			fill = Color(0.38, 0.42, 0.22)
			border_col = Color(0.92, 0.78, 0.3)
			border_width = 2.5
		elif cell == hovered:
			fill = Color(0.33, 0.42, 0.28)

		draw_colored_polygon(shape, fill)
		var border := PackedVector2Array()
		for p in outline:
			border.append(p + center)
		draw_polyline(border, border_col, border_width)
		# Клетки вражеской зоны контроля: пунктир внутри гекса.
		if _enemy_zone.has(cell) and unit_here == null:
			_draw_zone_marker(center, is_reach_cell)

	# Предпросмотр маршрута до клетки под курсором.
	if _is_player_turn and _active_unit != null and _reachable.has(hovered):
		var steps := BattleRules.move_path(battle, _active_unit, hovered)
		if not steps.is_empty():
			var line := PackedVector2Array([origin + Hex.to_pixel(_active_unit.coord, HEX_SIZE)])
			for s in steps:
				line.append(origin + Hex.to_pixel(s, HEX_SIZE))
			draw_polyline(line, Color(0.85, 0.95, 1.0, 0.8), 3.0)

	var font := get_theme_default_font()
	for group in battle.groups:
		var color: Color = SIDE_COLORS[group.side % SIDE_COLORS.size()]
		for unit in group.alive_units():
			var center := origin + Hex.to_pixel(unit.coord, HEX_SIZE)
			if unit == _active_unit:
				draw_arc(center, HEX_SIZE * 0.72, 0, TAU, 32, Color(0.95, 0.8, 0.3), 3.0)
			elif _attackable_ids.has(unit.id):
				draw_arc(center, HEX_SIZE * 0.72, 0, TAU, 32, Color(0.95, 0.35, 0.35), 2.5)

			draw_circle(center, HEX_SIZE * 0.58, color)
			draw_arc(center, HEX_SIZE * 0.58, 0, TAU, 32, Color(0, 0, 0, 0.65), 2.0)
			var letter := unit.def.display_name.left(1)
			draw_string(font, center + Vector2(-HEX_SIZE, 7), letter,
				HORIZONTAL_ALIGNMENT_CENTER, HEX_SIZE * 2.0, 20, Color.WHITE)

			# Полоска и число ОЗ.
			var bar_w := HEX_SIZE * 1.1
			var bar_h := 5.0
			var bar_pos := center + Vector2(-bar_w * 0.5, HEX_SIZE * 0.58 + 3.0)
			var hp_ratio := clampf(float(unit.hp) / float(maxi(1, unit.def.max_hp)), 0.0, 1.0)
			draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.1, 0.1, 0.1, 0.85))
			draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, bar_h)), Color(0.35, 0.85, 0.4))
			draw_string(font, center + Vector2(-HEX_SIZE, HEX_SIZE * 0.58 + 20), str(unit.hp),
				HORIZONTAL_ALIGNMENT_CENTER, HEX_SIZE * 2.0, 12, Color(1, 1, 1, 0.9))


## Пунктир внутри клетки вражеской зоны контроля: уход отсюда провоцирует удар.
func _draw_zone_marker(center: Vector2, reachable: bool) -> void:
	var col := Color(0.95, 0.45, 0.3, 0.9 if reachable else 0.45)
	var inner := Hex.corners(HEX_SIZE - 6.0)
	for i in inner.size():
		var a := center + inner[i]
		var b := center + inner[(i + 1) % inner.size()]
		draw_dashed_line(a, b, col, 2.0, 5.0)
