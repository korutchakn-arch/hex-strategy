extends Control
## Редактор куклы бойца. Весь интерфейс собирается здесь, в сцене один узел.
## Слева: слои и раскладка листа. По центру: боец и таблица кадров.
## Справа: анимация, направление, точка хвата, экспорт.

const LAYER_NAMES := {
	"body": "Тело", "hair": "Волосы / Борода", "armor": "Броня", "helmet": "Шлем",
	"weapon": "Оружие (8 направлений)", "shield": "Щит (8 направлений)",
}
const ANIM_NAMES := {"idle": "Idle", "walk": "Walk", "attack": "Attack", "hit": "Hit", "death": "Death"}
## Направления как на компасе; пустая строка: середина.
const COMPASS := ["NW", "N", "NE", "W", "", "E", "SW", "S", "SE"]
const SETTINGS := "user://settings.cfg"
const UNDO_LIMIT := 100
enum DepthScope { DIRECTION, ANIM, FRAME }

var preset := UnitPreset.new()
var item := "weapon"
var game_root := ""
var last_dir := ""

var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _syncing := false  # true, пока поля заполняет код, а не человек
var _dirty := false
var _open_dialog: FileDialog
var _sheet_from_json := false  # раскладку дал .json рядом с листом

var view: PreviewView
var grid: FrameGrid
var status: Label
var root_label: Label
var layer_rows := {}  # слой -> {row, files, eye}
var hide_hair: CheckBox
var layout_menu: OptionButton
var fields := {}  # имя -> SpinBox
var dirs_edit: LineEdit
var blocks_edit: LineEdit
var loop_box: CheckBox
var pingpong_box: CheckBox
var play_button: Button
var frame_label: Label
var anim_buttons := {}
var dir_buttons := {}
var item_buttons := {}
var front_button: Button
var back_button: Button
var depth_scope: OptionButton
var as_body: CheckBox
var auto_next: CheckBox
var copy_files: CheckBox
var id_edit: LineEdit
var name_edit: LineEdit


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS) == OK:
		game_root = config.get_value("paths", "game_root", "")
		last_dir = config.get_value("paths", "last_dir", "")
	theme = _make_theme()
	_build_ui()
	get_window().files_dropped.connect(_on_files_dropped)
	get_window().close_requested.connect(_on_close)
	get_tree().auto_accept_quit = false
	SheetLayouts.apply(0, preset)
	use_preset(preset)
	say("Начните с тела: нажмите «Загрузить» или перетащите PNG на строку слоя.")


# --- Интерфейс ------------------------------------------------------------------

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 14
	t.set_color("checkbox_unchecked_color", "CheckBox", Color(3, 3, 3))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("24262b")
	panel.set_content_margin_all(12)
	t.set_stylebox("panel", "PanelContainer", panel)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color({"normal": "363a42", "hover": "444954", "pressed": "8a5a1f", "disabled": "2b2d33"}[state])
		box.set_corner_radius_all(4)
		box.content_margin_left = 10
		box.content_margin_right = 10
		box.content_margin_top = 5
		box.content_margin_bottom = 5
		t.set_stylebox(state, "Button", box)
		t.set_stylebox(state, "OptionButton", box)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	return t


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color("3b4140")
	background.set_anchors_preset(PRESET_FULL_RECT)
	add_child(background)
	var columns := HBoxContainer.new()
	columns.set_anchors_preset(PRESET_FULL_RECT)
	columns.add_theme_constant_override("separation", 0)
	add_child(columns)
	_build_left(_side_panel(columns, 360))
	_build_center(columns)
	_build_right(_side_panel(columns, 370))


func _side_panel(parent: Control, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	parent.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_right", 10)
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	margin.add_child(box)
	return box


func _build_left(box: VBoxContainer) -> void:
	_title(box, "Проект игры")
	root_label = _hint(box, "")
	_button(box, "Выбрать папку игры…", _choose_game_root)
	_title(box, "Слои")
	for layer: String in LAYER_NAMES:
		_build_layer_row(box, layer)
	hide_hair = _check(box, "Шлем скрывает волосы и бороду", func(on: bool) -> void:
		preset.helmet_hides_hair = on
		_changed())
	_title(box, "Раскладка листа тела")
	layout_menu = OptionButton.new()
	layout_menu.focus_mode = FOCUS_NONE
	layout_menu.fit_to_longest_item = false
	layout_menu.clip_text = true
	for layout: Dictionary in SheetLayouts.LIST:
		layout_menu.add_item(layout["name"])
	layout_menu.add_item("Своя раскладка")
	layout_menu.item_selected.connect(_on_layout_selected)
	box.add_child(layout_menu)
	var sheet := _grid(box, 4)
	_field(sheet, "hframes", "hframes", 1, 200, _on_sheet_edited)
	_field(sheet, "vframes", "vframes", 1, 200, _on_sheet_edited)
	_field(sheet, "anchor_x", "Ноги X", 0, 2048, _on_sheet_edited)
	_field(sheet, "anchor_y", "Ноги Y", 0, 2048, _on_sheet_edited)
	_hint(box, "Порядок направлений в листе:")
	dirs_edit = _line(box, _on_dirs_edited)
	_hint(box, "Кадры текущей анимации, «первый кадр + сколько». Счёт с нуля, несколько кусков через запятую:")
	blocks_edit = _line(box, _on_blocks_edited)
	var anim := _grid(box, 4)
	_field(anim, "stride", "Шаг напр.", 0, 5000, _on_sheet_edited)
	fields["stride"].tooltip_text = "На сколько кадров сдвинуто каждое следующее направление.\n0: направления идут подряд. Если направление занимает целый ряд, укажите hframes."
	_field(anim, "fps", "Кадров/с", 1, 60, _on_sheet_edited)
	loop_box = _check(box, "Анимация по кругу", func(_on: bool) -> void: _on_sheet_edited())
	pingpong_box = _check(box, "Туда и обратно (1 2 3 2)", func(_on: bool) -> void: _on_sheet_edited())


func _build_layer_row(box: VBoxContainer, layer: String) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	box.add_child(row)
	var line := HBoxContainer.new()
	row.add_child(line)
	var eye := CheckBox.new()
	eye.focus_mode = FOCUS_NONE
	eye.button_pressed = true
	eye.text = LAYER_NAMES[layer]
	eye.tooltip_text = "Показать или скрыть слой в предпросмотре"
	eye.size_flags_horizontal = SIZE_EXPAND_FILL
	eye.toggled.connect(func(on: bool) -> void:
		view.doll.hidden_layers[layer] = not on
		refresh())
	line.add_child(eye)
	_button(line, "Загрузить", func() -> void: _choose_layer(layer))
	_button(line, "×", func() -> void: set_layer_files(layer, []))
	var files := _hint(row, "")
	layer_rows[layer] = {"row": row, "files": files, "eye": eye}


func _build_center(columns: HBoxContainer) -> void:
	var center := VBoxContainer.new()
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 0)
	columns.add_child(center)
	view = PreviewView.new()
	view.size_flags_vertical = SIZE_EXPAND_FILL
	view.point_picked.connect(_on_point_picked)
	center.add_child(view)
	var bottom := PanelContainer.new()
	center.add_child(bottom)
	var box := VBoxContainer.new()
	bottom.add_child(box)
	var transport := HBoxContainer.new()
	transport.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(transport)
	_button(transport, "◀ Кадр", func() -> void: step_frame(-1))
	play_button = _button(transport, "Play", toggle_play)
	play_button.custom_minimum_size.x = 90
	_button(transport, "Кадр ▶", func() -> void: step_frame(1))
	frame_label = Label.new()
	frame_label.custom_minimum_size.x = 220
	transport.add_child(frame_label)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	grid = FrameGrid.new()
	grid.size_flags_horizontal = SIZE_SHRINK_CENTER | SIZE_EXPAND
	grid.frame_chosen.connect(func(d: String, k: int) -> void: show_frame(view.doll.anim, d, k))
	scroll.add_child(grid)
	status = _hint(box, "")
	status.custom_minimum_size.y = 42


func _build_right(box: VBoxContainer) -> void:
	_title(box, "Анимация")
	var anims := HBoxContainer.new()
	box.add_child(anims)
	for a: String in ANIM_NAMES:
		anim_buttons[a] = _toggle(anims, ANIM_NAMES[a], func() -> void: _select_anim(a))
	_title(box, "Направление")
	var compass := _grid(box, 3)
	for d: String in COMPASS:
		if d == "":
			compass.add_child(Control.new())
			continue
		dir_buttons[d] = _toggle(compass, d, func() -> void: show_frame(view.doll.anim, d, view.doll.frame))
		dir_buttons[d].custom_minimum_size.x = 62
	_title(box, "Точка хвата")
	var items := HBoxContainer.new()
	box.add_child(items)
	item_buttons["weapon"] = _toggle(items, "Оружие", func() -> void: select_item("weapon"))
	item_buttons["shield"] = _toggle(items, "Щит", func() -> void: select_item("shield"))
	var point := _grid(box, 6)
	_field(point, "x", "X", -2048, 4096, _on_point_edited)
	_field(point, "y", "Y", -2048, 4096, _on_point_edited)
	_field(point, "rot", "Угол°", -180, 180, _on_point_edited)
	auto_next = _check(box, "После клика перейти к следующему кадру", func(_on: bool) -> void: pass)
	_check(box, "Предмет полупрозрачный (видно кисть)", func(on: bool) -> void:
		view.doll.item_alpha = 0.45 if on else 1.0
		refresh())
	_button(box, "Скопировать координаты на все кадры текущей анимации", func() -> void: copy_point([view.doll.anim], [view.doll.dir]))
	_button(box, "…на все анимации этого направления", func() -> void: copy_point(UnitPreset.ANIMS, [view.doll.dir]))
	_button(box, "…на все 8 направлений этой анимации", func() -> void: copy_point([view.doll.anim], UnitPreset.DIRS))
	_title(box, "Глубина (z_index)")
	var depth := HBoxContainer.new()
	box.add_child(depth)
	front_button = _toggle(depth, "Перед телом", func() -> void: set_front(true))
	back_button = _toggle(depth, "За спиной", func() -> void: set_front(false))
	depth_scope = OptionButton.new()
	depth_scope.focus_mode = FOCUS_NONE
	for text: String in ["Менять во всём направлении", "Менять в этой анимации направления", "Менять только в этом кадре"]:
		depth_scope.add_item(text)
	box.add_child(depth_scope)
	_title(box, "Лист предмета")
	as_body = _check(box, "Разложен как тело (часть PVGames)", func(on: bool) -> void:
		preset.layers[item]["as_body"] = on
		_changed())
	as_body.tooltip_text = "Меч или щит из набора персонажа уже нарисован в руке.\nТочка хвата ему не нужна, работает только глубина."
	var sheet := _grid(box, 4)
	_field(sheet, "item_h", "hframes", 1, 64, _on_item_sheet_edited)
	_field(sheet, "item_v", "vframes", 1, 64, _on_item_sheet_edited)
	_field(sheet, "pivot_x", "Рукоять X", -2048, 4096, _on_item_sheet_edited)
	_field(sheet, "pivot_y", "Рукоять Y", -2048, 4096, _on_item_sheet_edited)
	_field(sheet, "scale", "Масштаб", 0.05, 8.0, _on_item_sheet_edited, 0.01)
	_title(box, "Конфиг юнита")
	var names := _grid(box, 2)
	_hint(names, "id")
	id_edit = _line(names, func(text: String) -> void:
		preset.id = text.validate_filename().replace(" ", "_")
		_dirty = true)
	_hint(names, "Название")
	name_edit = _line(names, func(text: String) -> void:
		preset.display_name = text
		_dirty = true)
	copy_files = _check(box, "Копировать картинки не из игры в её папку", func(_on: bool) -> void: pass)
	copy_files.button_pressed = true
	var export := HBoxContainer.new()
	box.add_child(export)
	_button(export, "Экспорт .tres", func() -> void: _choose_export("tres"))
	_button(export, "Экспорт .json", func() -> void: _choose_export("json"))
	_button(export, "Открыть…", _choose_open)
	_hint(box, "Стрелки: точка на 1 px (Shift: 10). Q / E: угол. A / D: кадр. Пробел: Play. F: глубина. Delete: убрать точку. Ctrl+Z / Ctrl+Y: отмена и повтор.")


func _title(box: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("e0b568"))
	box.add_child(label)


func _hint(box: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	box.add_child(label)
	return label


func _button(box: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(action)
	box.add_child(button)
	return button


## Кнопка-переключатель. Нажатой её рисует refresh, а не сам клик.
func _toggle(box: Control, text: String, action: Callable) -> Button:
	var button := _button(box, text, action)
	button.toggle_mode = true
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	return button


func _check(box: Control, text: String, action: Callable) -> CheckBox:
	var check := CheckBox.new()
	check.text = text
	check.focus_mode = FOCUS_NONE
	check.toggled.connect(func(on: bool) -> void:
		if not _syncing:
			action.call(on))
	box.add_child(check)
	return check


func _grid(box: Control, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	box.add_child(g)
	return g


func _line(box: Control, action: Callable) -> LineEdit:
	var edit := LineEdit.new()
	edit.size_flags_horizontal = SIZE_EXPAND_FILL
	edit.text_changed.connect(func(text: String) -> void:
		if not _syncing:
			action.call(text))
	edit.text_submitted.connect(func(_text: String) -> void: edit.release_focus())
	box.add_child(edit)
	return edit


func _field(box: Control, key: String, text: String, from: float, to: float, action: Callable, step := 1.0) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	box.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = from
	spin.max_value = to
	spin.step = step
	spin.value_changed.connect(func(_value: float) -> void:
		if not _syncing:
			action.call())
	spin.get_line_edit().text_submitted.connect(func(_text: String) -> void: spin.get_line_edit().release_focus())
	box.add_child(spin)
	fields[key] = spin


## Показывает в полях то, что лежит в пресете.
func refresh() -> void:
	_syncing = true
	var doll := view.doll
	var count := preset.frame_count(doll.anim)
	doll.frame = clampi(doll.frame, 0, maxi(count - 1, 0))
	root_label.text = game_root if game_root != "" else "Не выбрана. Определится сама, если картинка лежит внутри проекта Godot."
	for layer: String in layer_rows:
		var paths: Array = preset.layers[layer]["paths"]
		var files: Label = layer_rows[layer]["files"]
		files.text = "не загружено" if paths.is_empty() else ", ".join(paths.map(_short_name))
		files.tooltip_text = "\n".join(paths)
		files.mouse_filter = MOUSE_FILTER_PASS
	hide_hair.button_pressed = preset.helmet_hides_hair
	var info: Dictionary = preset.animations[doll.anim]
	var values := {"hframes": preset.hframes, "vframes": preset.vframes,
		"anchor_x": preset.anchor.x, "anchor_y": preset.anchor.y,
		"stride": info["stride"], "fps": info["fps"]}
	var s := preset.socket(item, doll.anim, doll.dir, doll.frame)
	values.merge({"x": s["x"], "y": s["y"], "rot": s["rot"]})
	var sheet: Dictionary = preset.layers[item]
	values.merge({"item_h": sheet["hframes"], "item_v": sheet["vframes"],
		"pivot_x": sheet["pivot"][0], "pivot_y": sheet["pivot"][1], "scale": sheet["scale"]})
	for key: String in values:
		fields[key].set_value_no_signal(float(values[key]))
	loop_box.button_pressed = info["loop"]
	pingpong_box.button_pressed = info["pingpong"]
	as_body.button_pressed = sheet["as_body"]
	_set_text(dirs_edit, " ".join(preset.dir_order))
	_set_text(blocks_edit, SheetLayouts.blocks_text(info["blocks"]))
	_set_text(id_edit, preset.id)
	_set_text(name_edit, preset.display_name)
	for a: String in anim_buttons:
		anim_buttons[a].set_pressed_no_signal(a == doll.anim)
	for d: String in dir_buttons:
		dir_buttons[d].set_pressed_no_signal(d == doll.dir)
	for i: String in item_buttons:
		item_buttons[i].set_pressed_no_signal(i == item)
	front_button.set_pressed_no_signal(s["front"])
	back_button.set_pressed_no_signal(not s["front"])
	view.active_item = item
	grid.preset = preset
	grid.item = item
	grid.anim = doll.anim
	_syncing = false
	_refresh_frame()


func _refresh_frame() -> void:
	var doll := view.doll
	grid.dir = doll.dir
	grid.frame = doll.frame
	grid.refresh()
	view.refresh()
	play_button.text = "Pause" if doll.playing else "Play"
	frame_label.text = "%s, %s: кадр %d из %d" % [ANIM_NAMES[doll.anim], doll.dir, doll.frame + 1, preset.frame_count(doll.anim)]


## Не трогает поле, в котором человек печатает.
func _set_text(edit: LineEdit, text: String) -> void:
	if not edit.has_focus():
		edit.text = text


func _short_name(path: String) -> String:
	return path.get_base_dir().get_file().path_join(path.get_file())


func say(text: String, is_error := false) -> void:
	status.text = text
	status.add_theme_color_override("font_color", Color("ff8a7a") if is_error else Color(1, 1, 1, 0.75))


func _changed() -> void:
	_dirty = true
	refresh()


# --- Анимация -------------------------------------------------------------------

func _process(_delta: float) -> void:
	if view.doll.playing or play_button.text == "Pause":
		if grid.frame != view.doll.frame or not view.doll.playing:
			refresh()


func toggle_play() -> void:
	if view.doll.playing:
		view.doll.playing = false
	else:
		view.doll.play(view.doll.anim)
	refresh()


func step_frame(step: int) -> void:
	var count := maxi(preset.frame_count(view.doll.anim), 1)
	show_frame(view.doll.anim, view.doll.dir, posmod(view.doll.frame + step, count))


## Останавливает анимацию на кадре.
func show_frame(anim: String, dir: String, k: int) -> void:
	view.doll.playing = false
	view.doll.anim = anim
	view.doll.dir = dir
	view.doll.frame = k
	refresh()


func _select_anim(anim: String) -> void:
	if view.doll.playing:
		view.doll.play(anim)
		refresh()
	else:
		show_frame(anim, view.doll.dir, 0)


func select_item(new_item: String) -> void:
	item = new_item
	refresh()


# --- Точки хвата ----------------------------------------------------------------

func _on_point_picked(pixel: Vector2i, is_new_stroke: bool) -> void:
	if preset.layers[item]["as_body"]:
		say("Этот лист уже нарисован в руке, точка хвата ему не нужна.")
		return
	if view.doll.playing:
		view.stop_picking()
		show_frame(view.doll.anim, view.doll.dir, view.doll.frame)
		say("Анимация на паузе. Кликните по кисти ещё раз.")
		return
	set_point({"x": pixel.x, "y": pixel.y}, is_new_stroke)
	if auto_next.button_pressed:
		view.stop_picking()
		if view.doll.frame < preset.frame_count(view.doll.anim) - 1:
			step_frame(1)
		else:
			say("Это был последний кадр анимации.")


func _on_point_edited() -> void:
	set_point({"x": int(fields["x"].value), "y": int(fields["y"].value), "rot": int(fields["rot"].value)})


## Меняет точку текущего кадра. new_step = false: продолжение того же движения мышью.
func set_point(values: Dictionary, new_step := true) -> void:
	if preset.frame_count(view.doll.anim) == 0:
		return
	if new_step:
		remember()
	var s := preset.socket(item, view.doll.anim, view.doll.dir, view.doll.frame)
	s.merge(values, true)
	s["set"] = true
	preset.fill_sockets()
	_changed()


func nudge(by: Vector2i) -> void:
	var s := preset.socket(item, view.doll.anim, view.doll.dir, view.doll.frame)
	set_point({"x": s["x"] + by.x, "y": s["y"] + by.y})


func rotate_item(degrees: int) -> void:
	var s := preset.socket(item, view.doll.anim, view.doll.dir, view.doll.frame)
	set_point({"rot": wrapi(s["rot"] + degrees, -180, 180)})


func clear_point() -> void:
	remember()
	preset.socket(item, view.doll.anim, view.doll.dir, view.doll.frame)["set"] = false
	preset.fill_sockets()
	_changed()


## Копирует координаты и угол текущего кадра. Глубина остаётся своей.
func copy_point(anims: Array, dirs: Array) -> void:
	remember()
	var from := preset.socket(item, view.doll.anim, view.doll.dir, view.doll.frame).duplicate()
	var count := 0
	for a: String in anims:
		for d: String in dirs:
			for s: Dictionary in preset.sockets[item][a][d]:
				s.merge({"x": from["x"], "y": from["y"], "rot": from["rot"], "set": true}, true)
				count += 1
	preset.fill_sockets()
	_changed()
	say("Точка (%d, %d) скопирована, кадров: %d. Отменить: Ctrl+Z." % [from["x"], from["y"], count])


func set_front(front: bool) -> void:
	remember()
	var doll := view.doll
	match depth_scope.selected:
		DepthScope.FRAME:
			preset.socket(item, doll.anim, doll.dir, doll.frame)["front"] = front
		DepthScope.ANIM:
			for s: Dictionary in preset.sockets[item][doll.anim][doll.dir]:
				s["front"] = front
		DepthScope.DIRECTION:
			for a in UnitPreset.ANIMS:
				for s: Dictionary in preset.sockets[item][a][doll.dir]:
					s["front"] = front
	_changed()


## Запоминает точки перед изменением, чтобы его можно было отменить.
func remember() -> void:
	_undo.append(preset.sockets.duplicate(true))
	if _undo.size() > UNDO_LIMIT:
		_undo.pop_front()
	_redo.clear()


func undo(from: Array[Dictionary], to: Array[Dictionary]) -> void:
	if from.is_empty():
		return
	to.append(preset.sockets)
	preset.sockets = from.pop_back()
	preset.fill_sockets()
	_changed()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var key: Key = event.physical_keycode
	var step := 10 if event.shift_pressed else 1
	var editable: bool = not preset.layers[item]["as_body"] and not view.doll.playing
	if event.ctrl_pressed:
		match key:
			KEY_Z: undo(_undo, _redo)
			KEY_Y: undo(_redo, _undo)
			_: return
	elif key == KEY_SPACE and not event.echo:
		toggle_play()
	elif key == KEY_A:
		step_frame(-1)
	elif key == KEY_D:
		step_frame(1)
	elif key == KEY_F and not event.echo:
		set_front(not preset.socket(item, view.doll.anim, view.doll.dir, view.doll.frame)["front"])
	elif editable and key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		nudge({KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}[key] * step)
	elif editable and key in [KEY_Q, KEY_E]:
		rotate_item(-step if key == KEY_Q else step)
	elif editable and key == KEY_DELETE:
		clear_point()
	else:
		return
	get_viewport().set_input_as_handled()


# --- Раскладка ------------------------------------------------------------------

func _on_layout_selected(index: int) -> void:
	if index < SheetLayouts.LIST.size():
		remember()
		SheetLayouts.apply(index, preset)
		_layout_changed()


func _on_sheet_edited() -> void:
	preset.hframes = int(fields["hframes"].value)
	preset.vframes = int(fields["vframes"].value)
	preset.anchor = Vector2(fields["anchor_x"].value, fields["anchor_y"].value)
	(preset.animations[view.doll.anim] as Dictionary).merge({
		"stride": int(fields["stride"].value), "fps": fields["fps"].value,
		"loop": loop_box.button_pressed, "pingpong": pingpong_box.button_pressed}, true)
	layout_menu.select(SheetLayouts.LIST.size())
	_layout_changed()


func _on_dirs_edited(text: String) -> void:
	var dirs := text.to_upper().replace(",", " ").split(" ", false)
	var sorted := Array(dirs)
	sorted.sort()
	var expected: Array = UnitPreset.DIRS.duplicate()
	expected.sort()
	if sorted != expected:
		say("Нужны все 8 направлений по одному разу: S SW W NW N NE E SE в порядке листа.", true)
		return
	preset.dir_order = dirs
	layout_menu.select(SheetLayouts.LIST.size())
	say("Порядок направлений принят.")
	_layout_changed()


func _on_blocks_edited(text: String) -> void:
	var blocks := SheetLayouts.parse_blocks(text)
	if blocks.is_empty():
		say("Запись кадров: первый кадр + сколько, например 536+3, 512+3.", true)
		return
	remember()
	preset.animations[view.doll.anim]["blocks"] = blocks
	layout_menu.select(SheetLayouts.LIST.size())
	say("Кадры приняты.")
	_layout_changed()


## Пересчитывает размер кадра и таблицу точек.
func _layout_changed() -> void:
	var body := view.doll.layer_textures("body")
	if not body.is_empty():
		var size: Vector2i = body[0].get_size()
		preset.frame_size = size / Vector2i(preset.hframes, preset.vframes)
		if size.x % preset.hframes != 0 or size.y % preset.vframes != 0:
			say("Лист %d x %d не делится ровно на %d x %d кадров." % [size.x, size.y, preset.hframes, preset.vframes], true)
	preset.fill_sockets()
	_changed()


func _on_item_sheet_edited() -> void:
	(preset.layers[item] as Dictionary).merge({
		"hframes": int(fields["item_h"].value), "vframes": int(fields["item_v"].value),
		"pivot": [int(fields["pivot_x"].value), int(fields["pivot_y"].value)],
		"scale": fields["scale"].value}, true)
	_changed()


# --- Загрузка слоёв -------------------------------------------------------------

func _choose_layer(layer: String) -> void:
	var many := layer in UnitPreset.BODY_LAYERS
	var dialog := _dialog(FileDialog.FILE_MODE_OPEN_FILES if many else FileDialog.FILE_MODE_OPEN_FILE,
		"%s: выберите PNG" % LAYER_NAMES[layer], ["*.png ; Спрайтшит PNG"], last_dir)
	dialog.files_selected.connect(func(paths: PackedStringArray) -> void: set_layer_files(layer, paths))
	dialog.file_selected.connect(func(path: String) -> void: set_layer_files(layer, [path]))


func _on_files_dropped(files: PackedStringArray) -> void:
	for layer: String in layer_rows:
		var row: Control = layer_rows[layer]["row"]
		if row.get_global_rect().has_point(get_global_mouse_position()):
			var images := Array(files).filter(func(f: String) -> bool: return f.get_extension().to_lower() == "png")
			if not images.is_empty():
				set_layer_files(layer, images if layer in UnitPreset.BODY_LAYERS else [images[0]])
			return
	say("Перетащите PNG прямо на строку слоя слева.", true)


## Ставит картинки слоя. Несколько файлов рисуются снизу вверх в этом порядке.
func set_layer_files(layer: String, paths: Array) -> void:
	var doll := view.doll
	if not paths.is_empty():
		last_dir = (paths[0] as String).get_base_dir()
		if game_root == "":
			game_root = find_game_root(paths[0])
			doll.game_root = game_root
		_save_settings()
	preset.layers[layer]["paths"] = paths.map(to_preset_path)
	doll.reload_layer(layer)
	var textures := doll.layer_textures(layer)
	say("Слой «%s»: загружено картинок %d." % [LAYER_NAMES[layer], textures.size()])
	if textures.size() < paths.size():
		say("Не удалось прочитать часть картинок слоя «%s»." % LAYER_NAMES[layer], true)
	if layer in UnitPreset.ITEM_LAYERS:
		item = layer
		if not textures.is_empty():
			_setup_item_sheet(paths[0], textures[0].get_size())
	elif not textures.is_empty():
		_check_body_sheet(layer, textures)
	_changed()


## У листа тела узнаём раскладку по размеру, остальные слои сверяем с телом.
func _check_body_sheet(layer: String, textures: Array) -> void:
	var size: Vector2i = textures[0].get_size()
	if layer == "body" and _apply_sheet_json(preset.layers["body"]["paths"][0]):
		_sheet_from_json = true
		layout_menu.select(SheetLayouts.LIST.size())
		_layout_changed()
		if size != preset.frame_size * Vector2i(preset.hframes, preset.vframes):
			say("Разметка в .json не подходит к листу %d x %d." % [size.x, size.y], true)
	elif layer == "body":
		var found := SheetLayouts.detect(size)
		if found >= 0 and (_sheet_from_json or size != Vector2i(preset.hframes, preset.vframes) * preset.frame_size):
			SheetLayouts.apply(found, preset)
		_sheet_from_json = false
		if found >= 0 and preset.hframes == SheetLayouts.LIST[found]["hframes"]:
			layout_menu.select(found)
		elif found < 0:
			layout_menu.select(SheetLayouts.LIST.size())
			say("Незнакомый размер листа %d x %d: задайте hframes, vframes и кадры анимаций ниже." % [size.x, size.y])
		_layout_changed()
	var body := view.doll.layer_textures("body")
	for tex: Texture2D in textures:
		if not body.is_empty() and tex.get_size() != body[0].get_size():
			say("Лист слоя «%s» другого размера, чем тело: %s и %s. Кадры не совпадут." % [
				LAYER_NAMES[layer], tex.get_size(), body[0].get_size()], true)


## Разметка кадров из .json рядом с листом тела (его пишет Weapon Forge).
func _apply_sheet_json(path: String) -> bool:
	var side := _full_path(path).get_basename() + ".json"
	if not FileAccess.file_exists(side):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(side))
	if not data is Dictionary or data.get("format") != "unit_preset":
		return false
	if not data.has_all(["frame_size", "anchor", "hframes", "vframes", "dir_order", "animations"]):
		say("В %s нет разметки кадров, раскладка взята по размеру листа." % side.get_file(), true)
		return false
	preset.apply_sheet(data)
	say("Лист тела загружен, раскладка кадров взята из %s." % side.get_file())
	return true


## Лист размером с тело: часть PVGames. Иначе 8 направлений в ряд с рукоятью
## в центре кадра; точные числа берём из .json, который пишет программа оружия.
func _setup_item_sheet(path: String, size: Vector2) -> void:
	var sheet: Dictionary = preset.layers[item]
	var body := view.doll.layer_textures("body")
	sheet["as_body"] = not body.is_empty() and body[0].get_size() == size
	if sheet["as_body"]:
		say("Лист размером с тело: рисуется как часть PVGames, точка хвата не нужна.")
		return
	sheet.merge({"hframes": 8, "vframes": 1, "pivot": [int(size.x / 16.0), int(size.y / 2.0)]}, true)
	var side := path.get_basename() + ".json"
	if FileAccess.file_exists(side):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(side))
		if data is Dictionary and data.get("format") == "weapon_sheet":
			sheet["hframes"] = int(data["hframes"])
			sheet["vframes"] = int(data["vframes"])
			sheet["pivot"] = [int(data["pivot"][0]), int(data["pivot"][1])]
			if data.get("directions", UnitPreset.DIRS) != Array(UnitPreset.DIRS):
				say("В листе другой порядок направлений, нужен S SW W NW N NE E SE.", true)
			return
	if not is_equal_approx(size.x, size.y * 8.0):
		say("Лист %d x %d не похож на 8 квадратных кадров в ряд. Проверьте hframes и рукоять справа." % [size.x, size.y], true)


## Ближайшая папка с project.godot над файлом, или пустая строка.
static func find_game_root(path: String) -> String:
	var dir := path.replace("\\", "/").get_base_dir()
	while dir != "" and dir != dir.get_base_dir():
		if FileAccess.file_exists(dir.path_join("project.godot")):
			return dir
		dir = dir.get_base_dir()
	return ""


## Путь внутри игры записываем как res://, чтобы пресет работал в ней сам.
func to_preset_path(path: String) -> String:
	path = path.replace("\\", "/")
	if game_root != "" and path.to_lower().begins_with(game_root.to_lower() + "/"):
		return "res://" + path.substr(game_root.length() + 1)
	return path


func _choose_game_root() -> void:
	var dialog := _dialog(FileDialog.FILE_MODE_OPEN_DIR, "Папка игры (где project.godot)", [], game_root)
	dialog.dir_selected.connect(func(path: String) -> void:
		path = path.replace("\\", "/")
		if FileAccess.file_exists(path.path_join("project.godot")):
			set_game_root(path)
		else:
			say("В этой папке нет project.godot: %s" % path, true))


func set_game_root(path: String) -> void:
	# Сначала возвращаем полные пути: res:// относится к прежней папке.
	for layer: String in preset.layers:
		preset.layers[layer]["paths"] = preset.layers[layer]["paths"].map(_full_path)
	game_root = path
	for layer: String in preset.layers:
		preset.layers[layer]["paths"] = preset.layers[layer]["paths"].map(to_preset_path)
	view.doll.game_root = path
	_save_settings()
	say("Папка игры: %s" % path)
	refresh()


func _full_path(path: String) -> String:
	return game_root.path_join(path.trim_prefix("res://")) if path.begins_with("res://") else path


# --- Конфиг ---------------------------------------------------------------------

func _choose_export(extension: String) -> void:
	if game_root == "":
		say("Сначала выберите папку игры: без неё в конфиге останутся пути этого компьютера.", true)
		return
	var folder := game_root.path_join("data/unit_presets")
	DirAccess.make_dir_recursive_absolute(folder)
	var dialog := _dialog(FileDialog.FILE_MODE_SAVE_FILE, "Экспорт конфига юнита", ["*.%s" % extension], folder)
	dialog.current_file = "%s.%s" % [preset.id, extension]
	dialog.file_selected.connect(func(path: String) -> void:
		export_to(path if path.get_extension().to_lower() == extension else "%s.%s" % [path, extension]))


func export_to(path: String) -> void:
	preset.fill_sockets()
	if copy_files.button_pressed and game_root != "":
		_copy_outside_images()
	var error := preset.save_to(path)
	if error != OK:
		say("Не удалось сохранить %s: %s" % [path, error_string(error)], true)
		return
	_dirty = false
	refresh()
	var outside := 0
	for layer: String in preset.layers:
		for file: String in preset.layers[layer]["paths"]:
			if not file.begins_with("res://"):
				outside += 1
	var text := "Сохранено: %s" % path
	for one in UnitPreset.ITEM_LAYERS:
		var sheet: Dictionary = preset.layers[one]
		if not sheet["paths"].is_empty() and not sheet["as_body"]:
			text += "\n%s: точек без разметки %d (взяты с соседних кадров)." % [LAYER_NAMES[one], _unset_count(one)]
	if outside > 0:
		text += "\nКартинок вне папки игры: %d. На другом компьютере они не найдутся." % outside
	say(text, outside > 0)


func _unset_count(one: String) -> int:
	var count := 0
	for a in UnitPreset.ANIMS:
		for d in UnitPreset.DIRS:
			for s: Dictionary in preset.sockets[one][a][d]:
				count += 0 if s["set"] else 1
	return count


## Картинки не из игры кладём в assets/unit_presets/<id>/ и меняем пути.
func _copy_outside_images() -> void:
	var folder := "assets/unit_presets/%s" % preset.id
	for layer: String in preset.layers:
		var paths: Array = preset.layers[layer]["paths"]
		for i in paths.size():
			if (paths[i] as String).begins_with("res://"):
				continue
			var inside := folder.path_join("%s_%d_%s" % [layer, i + 1, (paths[i] as String).get_file()])
			DirAccess.make_dir_recursive_absolute(game_root.path_join(folder))
			if DirAccess.copy_absolute(paths[i], game_root.path_join(inside)) == OK:
				paths[i] = "res://" + inside


func _choose_open() -> void:
	var folder := game_root.path_join("data/unit_presets") if game_root != "" else last_dir
	var dialog := _dialog(FileDialog.FILE_MODE_OPEN_FILE, "Открыть конфиг юнита", ["*.tres, *.json ; Конфиг юнита"], folder)
	dialog.file_selected.connect(open_preset)


func open_preset(path: String) -> void:
	var loaded := UnitPreset.load_from(path)
	if loaded == null:
		say("Не удалось открыть %s: это не конфиг юнита." % path, true)
		return
	var root := find_game_root(path)
	if root != "":
		game_root = root
		_save_settings()
	# Копия: иначе Godot держит файл в кэше и вернёт его же при повторном открытии.
	use_preset(loaded.duplicate(true))
	layout_menu.select(SheetLayouts.LIST.size())
	say("Открыт %s" % path)


func use_preset(new_preset: UnitPreset) -> void:
	preset = new_preset
	preset.fill_sockets()
	_undo.clear()
	_redo.clear()
	view.doll.game_root = game_root
	view.doll.setup(preset)
	view.doll.playing = false
	_dirty = false
	refresh()


# --- Окна и настройки -----------------------------------------------------------

func _dialog(mode: FileDialog.FileMode, title: String, filters: Array, folder: String) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = mode
	dialog.title = title
	dialog.filters = PackedStringArray(filters)
	dialog.use_native_dialog = true
	if folder != "":
		dialog.current_dir = folder
	if is_instance_valid(_open_dialog):
		_open_dialog.queue_free()
	_open_dialog = dialog
	add_child(dialog)
	dialog.popup_centered(Vector2i(900, 600))
	return dialog


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("paths", "game_root", game_root)
	config.set_value("paths", "last_dir", last_dir)
	config.save(SETTINGS)


func _on_close() -> void:
	if not _dirty:
		get_tree().quit()
		return
	var ask := ConfirmationDialog.new()
	ask.title = "Есть несохранённые изменения"
	ask.dialog_text = "Закрыть программу без экспорта?"
	ask.ok_button_text = "Закрыть"
	ask.cancel_button_text = "Остаться"
	ask.confirmed.connect(get_tree().quit)
	add_child(ask)
	ask.popup_centered()
