extends Node2D
## Слой 4, отображение. Отряд на карте мира: мечник из пака PVGames (тот же
## персонаж, что в бою) с кольцом в цвете игрока. Позицию каждый кадр берёт
## из состояния Squad. Без пака персонажей рисуется старый всадник со знаменем.

## Отряд показан своим первым бойцом. Если бойцов нет, это мечник.
const LEADER_DEF := preload("res://data/units/test_swordsman.tres")
## Запасная картинка, если пака персонажей нет (временная, см. AI_CONTENT.md).
const FALLBACK_TEX := preload("res://assets/dark_fantasy/squad.png")
const PLAYER_COLORS := [Color(0.35, 0.5, 0.8), Color(0.75, 0.2, 0.18),
	Color(0.8, 0.65, 0.25), Color(0.5, 0.32, 0.65)]

const FALLBACK_SCALE := 1.35
## Размер персонажа на карте относительно кадра пака (160 x 160).
const SPRITE_SCALE := 0.42
## Затемнение, как у бойцов на арене.
const SPRITE_TINT := Color(0.86, 0.85, 0.82)

## Сколько кадров ходьбы проходит за единицу пути на карте. Шаг привязан к
## пути, а не ко времени: в болоте и горах ноги идут медленнее, на ×2 и ×4
## быстрее, и отряд не скользит. На равнине при ×1 это 14 кадров в секунду,
## как в бою.
const WALK_FRAMES_PER_UNIT := 14.0 / 90.0
## Отряд стоит, если не сдвинулся за это время (в секундах): например, день
## кончился посреди маршрута.
const STAND_DELAY := 0.1

var squad: Squad

var _sheet: Texture2D = null
var _anim := "idle"
var _idle_time := 0.0
var _walk_frames := 0.0
var _still_time := STAND_DELAY
var _last_position := Vector2.INF
var _dir: int = CharacterSheet.Dir.SE


func _ready() -> void:
	_sheet = CharacterSheet.build(CharacterSheet.parts_for(_leader()))
	set_process(_sheet != null)


func _leader() -> Unit:
	var alive := squad.group.alive_units() if squad != null else []
	return alive[0] if not alive.is_empty() else Unit.new(LEADER_DEF)


func _process(delta: float) -> void:
	_idle_time += delta
	_still_time += delta
	animate()
	queue_redraw()


## Ходьба, пока отряд действительно двигается, иначе стойка.
func animate() -> void:
	if _last_position != Vector2.INF:
		var moved := squad.position.distance_to(_last_position)
		if moved > 0.0:
			_still_time = 0.0
			_walk_frames += moved * WALK_FRAMES_PER_UNIT
	_last_position = squad.position
	var anim := "walk" if _still_time < STAND_DELAY else "idle"
	if anim != _anim:
		_anim = anim
		_idle_time = 0.0
		if anim == "idle":
			_walk_frames = 0.0


func current_frame() -> int:
	if _anim == "walk":
		return int(_walk_frames) % CharacterSheet.frame_count("walk")
	return CharacterSheet.idle_frame(_idle_time)


func sync() -> void:
	position = Iso.to_screen(squad.position)
	queue_redraw()


func _draw() -> void:
	if squad == null:
		return
	# Тень и кольцо выбора.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.35))
	draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 32, PLAYER_COLORS[squad.owner % 4], 2.0, true)
	draw_set_transform(Vector2.ZERO)
	var screen_dir := Iso.to_screen(squad.facing)
	if _sheet != null:
		_draw_character(screen_dir)
	else:
		_draw_fallback(screen_dir)


func _draw_character(screen_dir: Vector2) -> void:
	if screen_dir.length_squared() > 0.0001:
		_dir = CharacterSheet.dir_from_vector(screen_dir)
	var size := Vector2.ONE * CharacterSheet.FRAME * SPRITE_SCALE
	var rect := Rect2(-CharacterSheet.ANCHOR * SPRITE_SCALE, size)
	draw_texture_rect_region(_sheet, rect, CharacterSheet.region(_anim, _dir, current_frame()), SPRITE_TINT)


func _draw_fallback(screen_dir: Vector2) -> void:
	var size := FALLBACK_TEX.get_size()
	var origin := Vector2(-size.x * 0.5, -size.y + 3.0)
	# Зеркалим фигурку, если отряд смотрит влево по экрану.
	var flip := -1.0 if screen_dir.x < 0.0 else 1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0) * FALLBACK_SCALE)
	draw_texture(FALLBACK_TEX, origin)
	# Флаг в цвете игрока поверх белого флага картинки.
	var flag := PackedVector2Array([Vector2(14, 5), Vector2(4, 7), Vector2(7, 11), Vector2(4, 15), Vector2(14, 14)])
	for i in flag.size():
		flag[i] += origin
	draw_colored_polygon(flag, PLAYER_COLORS[squad.owner % 4].darkened(0.1))
	draw_set_transform(Vector2.ZERO)
