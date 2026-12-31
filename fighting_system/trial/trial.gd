extends Control
## Проба боевой системы: настройка бойцов и бой на маленьком поле.
## Правил здесь нет: экран шлёт команды в FightingSystem и показывает ответ.

const PRESETS: Array[FighterDef] = [
	preload("res://fighting_system/data/fighters/dodger.tres"),
	preload("res://fighting_system/data/fighters/brute.tres"),
	preload("res://fighting_system/data/fighters/stalwart.tres"),
	preload("res://fighting_system/data/fighters/archer.tres"),
]
const T := FightMoves.Technique
const WEAPONS: Array[FightGear] = [
	preload("res://fighting_system/data/gear/light_sword.tres"),
	preload("res://fighting_system/data/gear/rapier.tres"),
	preload("res://fighting_system/data/gear/heavy_sword.tres"),
	preload("res://fighting_system/data/gear/great_axe.tres"),
	preload("res://fighting_system/data/gear/hammer.tres"),
	preload("res://fighting_system/data/gear/spear.tres"),
	preload("res://fighting_system/data/gear/halberd.tres"),
	preload("res://fighting_system/data/gear/bow.tres"),
]
## Что можно повесить на пояс. null — ничего.
const BELT: Array[FightGear] = [
	null,
	preload("res://fighting_system/data/gear/throwing_knife.tres"),
	preload("res://fighting_system/data/gear/throwing_axe.tres"),
	preload("res://fighting_system/data/gear/light_sword.tres"),
	preload("res://fighting_system/data/gear/bow.tres"),
]
const FIELD_RADIUS := 4
const MIN_ATTRIBUTE := 4
const MAX_ATTRIBUTE := 18
const ATTRIBUTES: Array[String] = ["strength", "agility", "constitution"]

const GOLD := Color(0.85, 0.71, 0.35)
const TEXT := Color(0.9, 0.88, 0.82)
const DIM := Color(0.66, 0.64, 0.58)

## Бойцы, которых правит игрок. Обе стороны выходят с одинаковыми.
var defs: Array[FighterDef] = []
## Кто выходит в бой: [игрок, враг], по флагу на каждого бойца из PRESETS.
## Стрелок сначала отдыхает: проба начинается с боя мечников три на три.
var teams := [[true, true, true, false], [true, true, true, false]]
var fight: Fight
## Приём, который сработает по щелчку на враге.
var chosen: int = T.STRIKE

var _busy := false
var _shown_fighter: Fighter
var _setup: Control
var _screen: Control
var _board: FightTrialBoard
var _turn_label: Label
var _hint: Label
var _log: RichTextLabel
var _cards: Array[VBoxContainer] = [null, null]
var _technique_buttons := {}
var _defense_button: CheckButton
var _end_button: Button
var _result: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for preset in PRESETS:
		defs.append(preset.duplicate())
	var back := ColorRect.new()
	back.color = Color(0.07, 0.08, 0.1)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	theme = _compact_theme()
	_build_fight_screen()
	_show_setup()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()
	elif _my_turn() and event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_SPACE: _do(FightCommand.end())
			KEY_Q: _do(FightCommand.turn((fight.active().facing + 1) % 6))
			KEY_E: _do(FightCommand.turn((fight.active().facing + 5) % 6))
			_: return
		get_viewport().set_input_as_handled()


func _on_back() -> void:
	if _screen.visible:
		_show_setup()
	else:
		Game.go_to_main_menu()


# --- Настройка бойцов ---

func _show_setup() -> void:
	fight = null
	_screen.visible = false
	if _setup != null:
		_setup.queue_free()
	_setup = MarginContainer.new()
	_setup.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		_setup.add_theme_constant_override("margin_" + side, 28)
	add_child(_setup)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	_setup.add_child(col)
	col.add_child(_label("Проба боевой системы", 30, GOLD, true))
	col.add_child(_label("Меняй атрибуты и оружие: числа ниже сразу пересчитываются. У врага будут такие же бойцы.", 16, DIM, true))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 18)
	col.add_child(cards)
	for i in defs.size():
		cards.add_child(_setup_card(i))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	row.add_child(_button("Сбросить", func() -> void:
		for i in PRESETS.size():
			defs[i] = PRESETS[i].duplicate()
		_show_setup()))
	var start := _button("В бой", _start_fight)
	start.disabled = not (teams[0].has(true) and teams[1].has(true))
	row.add_child(start)
	row.add_child(_button("В меню", Game.go_to_main_menu))


func _setup_card(index: int) -> Control:
	var d := defs[index]
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	panel.add_child(col)
	col.add_child(_label("%s (%d)" % [d.title(), d.strength + d.agility + d.constitution], 24, GOLD, true))
	for attribute in ATTRIBUTES:
		var row := HBoxContainer.new()
		var title := _label(FightTexts.of(attribute), 17, TEXT)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var value: int = d.get(attribute)
		for change: int in [-1, 1]:
			if change == 1:
				var number := _label(str(value), 19, GOLD, true)
				number.custom_minimum_size.x = 34
				row.add_child(number)
			var b := _button("+" if change == 1 else "−", func() -> void:
				d.set(attribute, clampi(value + change, MIN_ATTRIBUTE, MAX_ATTRIBUTE))
				_show_setup())
			b.custom_minimum_size = Vector2(36, 26)
			b.add_theme_font_size_override("font_size", 14)
			row.add_child(b)
		col.add_child(row)
	col.add_child(_label("%s · %s" % [_stat("health", FightStats.max_hp(d)),
		_stat("armor", FightStats.max_armor(d))], 15, TEXT))
	col.add_child(_label("%s, +%d в ход" % [_stat("stamina", FightStats.max_stamina(d)), FightStats.regen(d)], 15, TEXT))
	var weapon := FightStats.weapon(d)
	var breaking := FightStats.armor_break(d) if weapon.trick == FightGear.Trick.CRUSH else 0
	col.add_child(_label(_stat("damage", FightStats.damage(d))
		+ (", %s +%d" % [FightTexts.word("technique_crush"), breaking] if breaking > 0 else ""), 15, TEXT))
	col.add_child(_label("%s · %s" % [_stat("initiative", FightStats.initiative(d)),
		_stat("move", FightStats.move(d))], 15, TEXT))
	var penalty := FightStats.weight_penalty(d)
	col.add_child(_label("%s кг, %s%s" % [_kg(FightStats.weight(d)),
		FightTexts.of("light" if FightStats.is_light(d) else "heavy"),
		": %s −%d" % [FightTexts.word("stamina"), penalty] if penalty > 0 else ""], 15, TEXT))
	var charges := FightStats.defense_charges(d)
	col.add_child(_label("%s ×%d%s" % [FightTexts.of(_defense_key(d, FightStats.max_shield(d))), charges,
		", " + FightTexts.word("glance") if FightStats.is_light(d) else ""], 15, TEXT))
	var perk := CheckBox.new()
	perk.text = "Перк: " + FightTexts.of("technique_retreat")
	perk.button_pressed = d.hit_and_run
	perk.focus_mode = Control.FOCUS_NONE
	perk.add_theme_font_size_override("font_size", 15)
	perk.toggled.connect(func(on: bool) -> void:
		d.hit_and_run = on
		_show_setup())
	col.add_child(perk)
	var arms := OptionButton.new()
	arms.fit_to_longest_item = false
	arms.clip_text = true
	arms.focus_mode = Control.FOCUS_NONE
	arms.add_theme_font_size_override("font_size", 15)
	for w in WEAPONS:
		arms.add_item(_weapon_title(w))
	arms.select(WEAPONS.find(weapon))
	var worn := d.gear.filter(func(g: FightGear) -> bool: return g.damage == 0)
	var belt := FightStats.thrown(d) if FightStats.thrown(d) != null else FightStats.spare_weapon(d)
	arms.item_selected.connect(func(index_chosen: int) -> void:
		_equip(d, WEAPONS[index_chosen], worn, belt))
	col.add_child(arms)
	var pouch: OptionButton = arms.duplicate(0)
	pouch.clear()
	for w in BELT:
		pouch.add_item("Пояс: " + (_weapon_title(w) if w != null else "пусто"))
	pouch.select(BELT.find(belt))
	pouch.item_selected.connect(func(index_chosen: int) -> void:
		_equip(d, weapon, worn, BELT[index_chosen]))
	col.add_child(pouch)
	var gear := _label(", ".join(worn.map(func(g: FightGear) -> String: return g.title())), 14, DIM)
	gear.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(gear)
	var sides := HBoxContainer.new()
	for side in 2:
		var check := CheckBox.new()
		check.text = ["В моём отряде", "У врага"][side]
		check.button_pressed = teams[side][index]
		check.focus_mode = Control.FOCUS_NONE
		check.add_theme_font_size_override("font_size", 15)
		check.toggled.connect(func(on: bool) -> void:
			teams[side][index] = on
			_show_setup())
		sides.add_child(check)
	col.add_child(sides)
	return panel


func _equip(d: FighterDef, weapon: FightGear, worn: Array, belt: FightGear) -> void:
	var changed: Array[FightGear] = [weapon]
	changed.append_array(worn)
	if belt != null:
		changed.append(belt)
	d.gear = changed
	_show_setup()


static func _weapon_title(w: FightGear) -> String:
	if w.throws > 0:
		return "%s ×%d" % [w.title(), w.throws]
	var parts: PackedStringArray = []
	if w.reach > w.good_from:
		parts.append("%d–%d гексов" % [w.good_from, w.reach])
	elif w.reach > 1:
		parts.append("%d гекса" % w.reach)
	for id: int in FightMoves.TRICKS:
		if FightMoves.TRICKS[id] == w.trick:
			parts.append(FightTexts.word(FightMoves.TECHNIQUES[id]))
	return w.title() + (": " + ", ".join(parts) if not parts.is_empty() else "")


## Чем боец отбивается: уворотом, щитом или оружием.
static func _defense_key(d: FighterDef, shield: int) -> String:
	if FightStats.can_dodge(d):
		return "dodge"
	return "block" if shield > 0 else "parry"


static func _stat(key: String, value: int) -> String:
	return "%s %d" % [FightTexts.of(key), value]


static func _kg(value: float) -> String:
	return str(snappedf(value, 0.1)).trim_suffix(".0")


# --- Экран боя ---

func _build_fight_screen() -> void:
	_screen = MarginContainer.new()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		_screen.add_theme_constant_override("margin_" + side, 10)
	add_child(_screen)
	var col := VBoxContainer.new()
	_screen.add_child(col)

	var top := HBoxContainer.new()
	col.add_child(top)
	_turn_label = _label("", 18, GOLD)
	_turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_turn_label)
	_result = _label("", 22, GOLD)
	top.add_child(_result)
	var back := _button("К настройке", _show_setup)
	back.add_theme_font_size_override("font_size", 15)
	top.add_child(back)

	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(middle)
	_board = FightTrialBoard.new()
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.cell_hovered.connect(func(_c: Vector2i) -> void: _update_hint())
	_board.cell_clicked.connect(_on_cell_clicked)
	_board.cell_turned.connect(_on_cell_turned)
	for side in 2:
		_cards[side] = VBoxContainer.new()
		_cards[side].custom_minimum_size.x = 226
		middle.add_child(_cards[side])
		if side == 0:
			middle.add_child(_board)

	_hint = _label("", 16, TEXT, true)
	_hint.custom_minimum_size.y = 69
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_hint)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	col.add_child(bottom)
	var actions := VBoxContainer.new()
	bottom.add_child(actions)
	actions.add_theme_constant_override("separation", 6)
	var techniques := HFlowContainer.new()
	techniques.custom_minimum_size = Vector2(830, 64)  # два ряда, чтобы поле не прыгало
	actions.add_child(techniques)
	for id: int in FightMoves.TECHNIQUES:
		var cost := FightMoves.cost(id, FightStats.BALANCE)
		var b := _action_button(FightMoves.title(id) + (" (%d)" % cost if cost > 0 else ""), _technique_hint(id))
		b.pressed.connect(_on_technique.bind(id))
		_technique_buttons[id] = b
		techniques.add_child(b)
	var last := HBoxContainer.new()
	actions.add_child(last)
	_defense_button = CheckButton.new()
	_defense_button.text = FightTexts.of("defense")
	_defense_button.tooltip_text = FightTexts.of("defense_hint")
	_defense_button.focus_mode = Control.FOCUS_NONE
	_defense_button.add_theme_font_size_override("font_size", 15)
	_defense_button.pressed.connect(func() -> void: _do(FightCommand.defense_ready(_defense_button.button_pressed)))
	_defense_button.mouse_entered.connect(func() -> void: _hint.text = _defense_button.tooltip_text)
	last.add_child(_defense_button)
	_end_button = _button("Закончить ход (пробел)", func() -> void: _do(FightCommand.end()))
	_end_button.add_theme_font_size_override("font_size", 15)
	last.add_child(_end_button)
	_log = RichTextLabel.new()
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", 13)
	bottom.add_child(_log)


static func _technique_hint(id: int) -> String:
	var cost := FightMoves.cost(id, FightStats.BALANCE)
	return "%s%s. %s" % [FightMoves.title(id), " (выносливость %d)" % cost if cost > 0 else "",
		FightMoves.hint(id, FightStats.BALANCE)]


## Приём по врагу ждёт щелчка на цели, остальные срабатывают сразу.
func _on_technique(id: int) -> void:
	if FightMoves.needs_target(id):
		chosen = id
		_refresh()
	else:
		_do(FightCommand.act(id))


func _start_fight() -> void:
	fight = Fight.new()
	_shown_fighter = null
	for cell in Hex.cells_in_radius(FIELD_RADIUS):
		fight.cells[cell] = true
	var starts := [[Vector2i(-3, 0), Vector2i(-2, -2), Vector2i(-4, 2), Vector2i(-4, 0)],
		[Vector2i(3, 0), Vector2i(4, -2), Vector2i(2, 2), Vector2i(4, 0)]]
	for side in 2:
		var place := 0
		for i in defs.size():
			if teams[side][i]:
				fight.add(Fighter.new(defs[i], side, starts[side][place], 0 if side == 0 else 3))
				place += 1
	FightingSystem.start(fight)
	_setup.visible = false
	_screen.visible = true
	_result.text = ""
	_log.text = ""
	_board.setup(fight)
	_refresh()
	_run_ai()


func _my_turn() -> bool:
	return fight != null and not _busy and fight.winner() < 0 and fight.active().side == 0


## Единый путь команд игрока и ИИ: правила, анимация, обновление экрана.
func _do(cmd: FightCommand) -> void:
	if _my_turn():
		await _execute(cmd)
		_run_ai()


func _execute(cmd: FightCommand) -> bool:
	var current := fight
	var result := FightingSystem.execute(fight, cmd)
	if result["error"] != "":
		_refresh()
		_hint.text = result["error"]
		return false
	_busy = true
	_refresh_buttons()
	for event: Dictionary in result["events"]:
		_write_log(event)
		await _board.play(event)
		if not is_inside_tree() or fight != current:
			_busy = false
			return false
	_busy = false
	_board.sync()
	_refresh()
	return true


func _run_ai() -> void:
	while fight != null and not _busy and fight.winner() < 0 and fight.active().side == 1:
		var current := fight
		var me := fight.active()
		_busy = true
		await get_tree().create_timer(0.35).timeout
		_busy = false
		if not is_inside_tree() or fight != current:
			return
		var plan := FightAI.choose_turn(fight)
		_log_plan(me, plan)
		for cmd in plan:
			if not await _execute(cmd):
				return
			if fight.winner() >= 0 or fight.active() != me:
				break


func _on_cell_clicked(cell: Vector2i) -> void:
	if not _my_turn():
		return
	var target := fight.at(cell)
	if target != null and target.side == 1:
		_do(FightCommand.act(chosen, target.id))
	elif target == null:
		_do(FightCommand.move(cell))


func _on_cell_turned(cell: Vector2i) -> void:
	if _my_turn() and cell != fight.active().coord:
		_do(FightCommand.turn(FightingSystem.direction_to(fight.active().coord, cell)))


# --- Обновление экрана ---

func _refresh() -> void:
	if fight == null:
		return
	var winner := fight.winner()
	if winner >= 0:
		_result.text = "Победа!  " if winner == 0 else "Поражение.  "
		_turn_label.text = "Бой окончен, раунд %d" % fight.round_number
	else:
		_turn_label.text = "Раунд %d · %s: %s" % [fight.round_number,
			"твой ход" if fight.active().side == 0 else "ход врага", fight.active().def.title()]
	for side in 2:
		for child in _cards[side].get_children():
			child.queue_free()
		for f in fight.fighters:
			if f.side == side:
				_cards[side].add_child(_fighter_card(f))
	_refresh_buttons()
	_update_hint()


func _refresh_buttons() -> void:
	var on := _my_turn()
	var f := fight.active() if fight.winner() < 0 else null
	if not on or FightingSystem.validate_technique(fight, chosen) != "":
		chosen = T.STRIKE
	_board.reachable = FightingSystem.reachable(fight) if on else {}
	_board.targets = {}
	if on:
		for t in FightingSystem.targets(fight, chosen):
			_board.targets[t.id] = true
	_board.queue_redraw()
	var mine := f if on else _last_mine()
	for id: int in _technique_buttons:
		_technique_buttons[id].visible = FightMoves.gear_allows(id, mine.def)
		_technique_buttons[id].disabled = not on or FightingSystem.validate_technique(fight, id) != ""
		_technique_buttons[id].set_pressed_no_signal(on and fight.acted < 0 and chosen == id)
	_technique_buttons[T.THROW].text = "%s ×%d" % [FightMoves.title(T.THROW), mine.throws]
	_end_button.disabled = not on
	_defense_button.disabled = not on
	if on:
		_shown_fighter = f
		_defense_button.set_pressed_no_signal(f.defense_ready)


## Чьи приёмы показывать, пока ходит враг: чтобы кнопки не прыгали, свои прежние.
func _last_mine() -> Fighter:
	if fight.active() != null and fight.active().side == 0:
		_shown_fighter = fight.active()
	return _shown_fighter if _shown_fighter != null else fight.fighters[0]


func _fighter_card(f: Fighter) -> Control:
	var panel := PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	panel.add_child(col)
	var color: Color = FightTrialBoard.SIDE_COLORS[f.side].lightened(0.3)
	if not f.is_alive():
		col.add_child(_label(f.def.title() + ": выбыл", 15, DIM))
		return panel
	var active := fight.active() == f
	col.add_child(_label(("▶ " if active else "") + f.def.title(), 17, GOLD if active else color))
	col.add_child(_label("%s %d/%d" % [FightTexts.of("health"), f.hp, FightStats.max_hp(f.def)], 14, TEXT))
	col.add_child(_label("%s %d/%d" % [FightTexts.of("stamina"), f.stamina, FightStats.max_stamina(f.def)], 14, TEXT))
	var protection := "%s %d/%d" % [FightTexts.of("armor"), f.armor, FightStats.max_armor(f.def)]
	if FightStats.max_shield(f.def) > 0:
		protection += " · %s %d/%d" % [FightTexts.of("shield"), f.shield, FightStats.max_shield(f.def)]
	col.add_child(_label(protection, 14, TEXT))
	col.add_child(_label("%s · %s ×%d" % [_stat("damage", FightStats.damage(f.def)),
		FightTexts.of(_defense_key(f.def, f.shield)), f.charges_left()], 14, TEXT))
	var state := _state_text(f)
	if state != "":
		var note := _label(state, 13, Color(0.95, 0.8, 0.5))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(note)
	return panel


func _state_text(f: Fighter) -> String:
	var parts: PackedStringArray = []
	if f.exposed:
		parts.append(FightTexts.word("exposed"))
	if f.total_defense:
		parts.append(FightTexts.word("technique_total_defense"))
	if f.intercept_ready:
		parts.append(FightTexts.word("technique_wall" if f.wall else "technique_counter"))
	if f.feinted:
		parts.append(FightTexts.word("feinted"))
	if fight.surrounded(f):
		parts.append(FightTexts.word("surrounded"))
	return ", ".join(parts)


## Подсказка под полем: точный исход действия под курсором.
func _update_hint() -> void:
	if fight == null or _busy:
		return
	var cell := _board.hovered
	var target := fight.at(cell)
	_board.route = []
	if not _my_turn():
		_hint.text = ""
	elif target != null and _board.targets.has(target.id):
		_hint.text = _act_preview(target)
	elif _board.reachable.has(cell):
		_board.route = FightingSystem.route(fight, cell)
		_hint.text = _move_preview(cell)
	else:
		_hint.text = "%s\nЛКМ: идти или бить. ПКМ по клетке или Q и E: повернуться. Красный край клетки: спина." % (
			_technique_hint(chosen) if fight.acted < 0 else "Приём сделан: повернись и закончи ход.")
	_board.queue_redraw()


## Исход считают сами правила на копии боя, поэтому подсказка всегда точна.
func _act_preview(target: Fighter) -> String:
	if chosen == T.CHARGE:
		_board.route = FightingSystem.route(fight, FightingSystem.charge_cell(fight, target))
	elif chosen == T.FEINT:
		return "ЛКМ: %s. %s" % [FightMoves.title(chosen), FightMoves.hint(chosen, FightStats.BALANCE)]
	return "ЛКМ: %s. " % FightMoves.title(chosen) + _hits_preview(FightCommand.act(chosen, target.id))


func _move_preview(cell: Vector2i) -> String:
	var way: Dictionary = _board.reachable[cell]
	var text := "ЛКМ: идти. Клеток: %d, очков хода: %d." % [way["steps"], way["cost"]]
	if fight.acted < 0 and fight.steps + int(way["steps"]) >= FightStats.BALANCE.run_steps:
		text += " Удар с разбега получит %s." % FightTexts.of("disadvantage")
	return text + " " + _hits_preview(FightCommand.move(cell))


func _hits_preview(cmd: FightCommand) -> String:
	var lines: PackedStringArray = []
	for event: Dictionary in FightingSystem.execute(fight.copy(), cmd)["events"]:
		if event["type"] == "hit":
			var who := ""
			if event["reason"] != "":
				who = "%s ударит %s. " % [fight.fighters[event["attacker"]].def.title(), event["reason"]]
			lines.append(who + _hit_text(event))
	return "\n".join(lines)


## Расчёт удара теми же четырьмя шагами, что и в правилах.
static func _hit_text(hit: Dictionary) -> String:
	if hit["defense"] == "dodge":
		return "%s: 0 урона, %s −%d." % [FightTexts.of("dodge"), FightTexts.word("stamina"), hit["cost"]]
	var text := "%s %d" % [FightTexts.of("damage"), hit["raw"]]
	if hit["force"] == 0 and hit["shield_damage"] == 0:
		return "%s отбит: %s, %s −%d." % [FightTexts.of("technique_gap"), FightTexts.word(hit["defense"]),
			FightTexts.word("stamina"), hit["cost"]]
	if hit["all_out"]:
		text += ", %s ×%d%%" % [FightTexts.word("technique_all_out"), FightStats.BALANCE.all_out_percent]
	if hit["disadvantage"]:
		text += ", %s ×%d%%" % [FightTexts.of("disadvantage"), FightStats.BALANCE.disadvantage_percent]
	if hit["open"] != "":
		text += ", без защиты (%s)" % FightTexts.word(hit["open"])
	if hit["defense"] != "":
		text += ", %s −%d (%s −%d)" % [FightTexts.word(hit["defense"]), hit["absorbed"],
			FightTexts.word("stamina"), hit["cost"]]
	if hit["glance"]:
		text += ", %s ×%d%%" % [FightTexts.word("glance"), FightStats.BALANCE.glance_percent]
	text += " = %d. " % hit["force"]
	if hit["shield_damage"] > 0:
		text += "%s −%d. " % [FightTexts.of("shield"), hit["shield_damage"]]
		if hit["force"] == 0:
			return text
	if hit["gap"]:
		return text + "Мимо брони, %s −%d." % [FightTexts.word("health"), hit["damage"]]
	return text + "%s −%d, %s −%d." % [FightTexts.of("armor"), hit["armor_damage"],
		FightTexts.word("health"), hit["damage"]]


# --- Журнал ---

func _name(id: int) -> String:
	var f := fight.fighters[id]
	return "[color=#%s]%s[/color]" % [FightTrialBoard.SIDE_COLORS[f.side].lightened(0.3).to_html(false), f.def.title()]


func _log_line(text: String) -> void:
	_log.append_text(text + "\n")


func _log_plan(f: Fighter, plan: Array[FightCommand]) -> void:
	var names: PackedStringArray = []
	for cmd in plan:
		if cmd.kind == FightCommand.Kind.ACT:
			names.append(FightMoves.title(cmd.value))
	if names.is_empty():
		names.append("двигается")
	_log_line("%s: %s" % [_name(f.id), " + ".join(names)])


func _write_log(event: Dictionary) -> void:
	match event["type"]:
		"hit":
			var reason: String = event["reason"]
			_log_line("%s бьёт%s: %s. %s" % [_name(event["attacker"]),
				" " + reason if reason != "" else "", _name(event["target"]), _hit_text(event)])
		"feint":
			_log_line("%s обманывает: %s" % [_name(event["id"]), _name(event["target"])])
		"stamina":
			_log_line("%s: выносливость +%d" % [_name(event["id"]), event["amount"]])
		"swap":
			_log_line("%s: %s" % [_name(event["id"]), FightTexts.word("technique_swap")])
		"death":
			_log_line("%s выбывает" % _name(event["id"]))


# --- Мелочи интерфейса ---

## Тема игры с узкими полями: на экран пробы нужно уместить много кнопок.
static func _compact_theme() -> Theme:
	var compact: Theme = load("res://ui/main_theme.tres").duplicate(true)
	for type in ["Button", "CheckBox", "CheckButton", "PanelContainer"]:
		for style_name in compact.get_stylebox_list(type):
			var style := compact.get_stylebox(style_name, type)
			style.content_margin_left = 10
			style.content_margin_right = 10
			style.content_margin_top = 5
			style.content_margin_bottom = 5
	return compact


func _label(text: String, font_size: int, color: Color, centered := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b


func _action_button(text: String, hint: String) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.mouse_entered.connect(func() -> void: _hint.text = hint)
	b.mouse_exited.connect(_update_hint)
	return b
